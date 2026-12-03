#!/usr/bin/env bash

# A rebuild script that commits on a successful build
set -e
set -o pipefail

# Parse command line arguments
SKIP_CHECK=false
SHOW_TRACE=false
NO_COMMIT=true
HOSTNAME=""

show_help() {
    echo "Usage: $0 [OPTIONS] <hostname>"
    echo ""
    echo "A rebuild script that commits on a successful build."
    echo ""
    echo "Arguments:"
    echo "  hostname          The name of your NixOS hostname (required)"
    echo "                    Examples: 'framework-13', 'home-server'"
    echo ""
    echo "Options:"
    echo "  -h, --help        Show this help message and exit"
    echo "  -f, --force       Skip checking for changes before rebuilding"
    echo "                    Also required when git or nixfmt are not installed"
    echo "  --show-trace      Show detailed error traces during rebuild"
    echo "  --commit          Commit changes after a successful rebuild"
    echo ""
    echo "Examples:"
    echo "  $0 framework-13"
    echo "  $0 --force framework-13"
    echo "  $0 -f home-server"
    echo "  $0 --show-trace framework-13"
    echo "  $0--commit framework-13"
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            exit 0
            ;;
        -f|--force)
            SKIP_CHECK=true
            shift
            ;;
        --show-trace)
            SHOW_TRACE=true
            shift
            ;;
       --commit)
            NO_COMMIT=false
            shift
            ;;
        -*)
            echo "Error: Unknown option $1"
            echo ""
            show_help
            exit 1
            ;;
        *)
            if [ -z "$HOSTNAME" ]; then
                HOSTNAME="$1"
            else
                echo "Error: Multiple hostnames provided. Only one hostname is expected."
                echo ""
                show_help
                exit 1
            fi
            shift
            ;;
    esac
done

# Check if hostname parameter is provided
if [ -z "$HOSTNAME" ]; then
    echo "Error: Hostname parameter is required."
    echo ""
    show_help
    exit 1
fi

# Check tool availability
HAS_GIT=false
HAS_NIXFMT=false

if command -v git >/dev/null 2>&1; then
    HAS_GIT=true
fi

if command -v nixfmt >/dev/null 2>&1; then
    HAS_NIXFMT=true
fi

# Validate --force requirement for missing tools
if [ "$HAS_GIT" = false ]; then
    if [ "$SKIP_CHECK" = false ]; then
        echo "Error: Git is not installed on this system."
        echo "Please use --force or -f to rebuild without git tracking."
        echo ""
        show_help
        exit 1
    fi
fi

if [ "$HAS_NIXFMT" = false ]; then
    if [ "$SKIP_CHECK" = false ]; then
        echo "Error: nixfmt is not installed on this system."
        echo "Please use --force or -f to rebuild without formatting and commit tracking."
        echo ""
        show_help
        exit 1
    fi
fi

# Materialize pinned submodules (including the published Herdr gallery repo)
# so a rebuild always uses the code this config revision records. Advancing a
# submodule to the newest published revision is a separate, deliberate step:
#   git -C ~/config submodule update --remote tools/herdr/herdr-t3-worktrees
#   git -C ~/config add tools/herdr/herdr-t3-worktrees
if [ "$HAS_GIT" = true ]; then
    echo "--------------------------------------"
    echo "Updating submodules..."
    (cd "$HOME/config" && git submodule update --init --recursive) ||
        echo "Submodule update failed; rebuilding with the current checkout."
fi

# Change to your NixOS configuration directory
pushd ~/config/nix/nixos/

# Early return if no changes were detected (unless --force flag is used)
if [ "$HAS_GIT" = true ] && [ "$SKIP_CHECK" = false ]; then
    if git diff --quiet '*.nix'; then
        echo "No changes detected, exiting."
        echo "Use --force or -f to skip this check and rebuild anyway."
        popd
        exit 0
    fi
fi

# Format Nix files using nixfmt (nixfmt-rfc-style)
if [ "$HAS_NIXFMT" = true ]; then
    echo "--------------------------------------"
    echo "Formatting Nix files..."
    nixfmt *.nix || (echo "Formatting failed!" && exit 1)

    # Show changes after formatting
    if [ "$HAS_GIT" = true ]; then
        git diff -U0 '*.nix'
    fi
fi

echo "--------------------------------------"
echo "NixOS Rebuilding..."
echo "--------------------------------------"

# Get sudo authentication early
sudo echo "--------------------------------------" && echo "Starting rebuild..."

# Rebuild NixOS, stream output in real-time while also saving to log file
# On error, show highlighted errors from the log
REBUILD_ARGS=("nixos-rebuild" "switch" "--impure" "--flake" "${HOME}/config/nix/nixos/#${HOSTNAME}")
if [ "$SHOW_TRACE" = true ]; then
    REBUILD_ARGS+=("--show-trace")
fi

export NIXPKGS_ALLOW_INSECURE=1

show_rebuild_errors() {
    echo ""
    echo "--------------------------------------"
    echo "Build failed! Errors:"
    echo "--------------------------------------"
    grep -iE '(^|\s)(error:|failed|NOPERMISSION|Errno|traceback|returned non-zero|units failed)' nixos-switch.log |
        grep -viE 'evaluation warning|xcbutilerrors' |
        grep --color=always -iE '(error:|failed|NOPERMISSION|Errno|traceback|returned non-zero|units failed)' ||
        tail -n 40 nixos-switch.log || true
}

# Over SSH (esp. Cloudflare tunnel): activation restarts sshd / may bounce docker
# (cloudflared). That kills this SSH session. If nixos-rebuild dies with it,
# switch-to-configuration aborts before docker.socket is started — leaving
# Docker dead until a manual fix.
#
# Run the rebuild as a systemd transient unit with journal stdio (no --pty/--pipe)
# so the unit keeps going after the SSH client dies. Follow logs while connected;
# if you get dropped: journalctl -fu nixos-rebuild-switch
if [ -n "${SSH_CONNECTION:-}" ]; then
    echo "SSH session detected — detaching rebuild so sshd/tunnel drop cannot abort activation"
    echo "(if connection drops: journalctl -fu nixos-rebuild-switch)"
    echo "--------------------------------------"

    # Bootstrap only: before /etc/gitconfig from programs.git.safe.directory
    # exists, root still needs this for git+file:// flake eval (HOME=/root).
    if ! sudo git config --file /root/.gitconfig --get-all safe.directory 2>/dev/null |
        grep -Fxq "${HOME}/config"
    then
        sudo git config --file /root/.gitconfig --add safe.directory "${HOME}/config"
    fi

    journalctl -u nixos-rebuild-switch -f -n 0 --no-pager -o cat |
        tee nixos-switch.log &
    log_pid=$!

    rebuild_status=0
    sudo systemd-run \
        --unit=nixos-rebuild-switch \
        --collect \
        --wait \
        --setenv=HOME=/root \
        --setenv=NIXPKGS_ALLOW_INSECURE=1 \
        --setenv=PATH="/run/current-system/sw/bin:/run/wrappers/bin" \
        --property=StandardOutput=journal \
        --property=StandardError=journal \
        "${REBUILD_ARGS[@]}" || rebuild_status=$?

    sleep 0.5
    kill "$log_pid" 2>/dev/null || true
    wait "$log_pid" 2>/dev/null || true

    if [ "$rebuild_status" -ne 0 ]; then
        show_rebuild_errors
        exit 1
    fi
else
    sudo --preserve-env=NIXPKGS_ALLOW_INSECURE "${REBUILD_ARGS[@]}" 2>&1 | tee nixos-switch.log || {
        show_rebuild_errors
        exit 1
    }
fi

# Get current generation metadata and commit changes (only if both git and nixfmt are available)
if [ "$HAS_GIT" = true ] && [ "$HAS_NIXFMT" = true ] && [ "$NO_COMMIT" = false ]; then
    current=$(nixos-rebuild list-generations | grep -i current)
    echo "--------------------------------------"
    echo "Commiting Changes..."
    echo "--------------------------------------"
    # Commit all changes with the generation metadata
    # Use || true to prevent script exit when there's nothing to commit
    git commit -am "$current" || true
fi

# Sync the shared MCP server list into Cursor, pi and Zed. opencode reads it
# directly through nix/nixos/modules/home/programs/opencode/mcp.nix.
if [ -x "$HOME/config/scripts/utilities/mcp-sync.mjs" ]; then
    echo "--------------------------------------"
    echo "Syncing MCP configuration..."
    echo "--------------------------------------"
    "$HOME/config/scripts/utilities/mcp-sync.mjs" || echo "MCP sync failed (shared/mcp-sync.mjs)"
fi

# Return to the original directory
popd || true

message="NixOS Rebuilt OK!"

echo "--------------------------------------"
echo "$message"
echo "--------------------------------------"
# Notify that the rebuild was successful
notify-send "NixOS Rebuild" "$message" --icon=software-update-available || true
