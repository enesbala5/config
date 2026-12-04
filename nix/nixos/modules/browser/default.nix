# Shared automation browser: one process, one profile, one CDP port for
# agents, Playwright, and Karakeep. Not the interactive desk browser.
# The package is an implementation detail; clients only use the CDP URL.
#
# Units are installed when enabled and stay idle unless autoStart is set
# (Sunshine pattern). Start them with manage-browser.
#
# Chromium only binds DevTools to loopback now (--remote-debugging-address is
# ignored). Non-loopback clients get a socat proxy on cdp.listenAddress:cdp.port
# that forwards to the loopback backend port.
{
  config,
  lib,
  pkgs,
  inputs,
  system,
  data,
  ...
}:
let
  cfg = config.modules.browser;
  stateDir = "/var/lib/browser";
  user = data.username;

  # Proxy when the configured listen address is not loopback. Wildcard binds
  # cannot share the browser's loopback port, so the browser moves to port+1.
  cdpProxyNeeded =
    cfg.cdp.listenAddress != "127.0.0.1" && cfg.cdp.listenAddress != "::1";
  cdpBackendPort = if cdpProxyNeeded then cfg.cdp.port + 1 else cfg.cdp.port;

  cdpScript = pkgs.writeShellScript "browser-cdp" ''
    set -euo pipefail
    install -d -m 0755 ${lib.escapeShellArg cfg.cdp.profileDir}

    descendant() {
      local pid="$1" target="$2" guard=0
      while [[ "$pid" =~ ^[0-9]+$ && "$pid" -gt 1 && "$guard" -lt 20 ]]; do
        [[ "$pid" == "$target" ]] && return 0
        pid="$(${pkgs.procps}/bin/ps -o ppid= -p "$pid" | tr -d ' ')"
        guard=$((guard + 1))
      done
      return 1
    }

    park() {
      local pid="$1" deadline client_pid addr
      deadline=$((SECONDS + 15))
      while (( SECONDS < deadline )); do
        while IFS=$'\t' read -r client_pid addr; do
          [[ -n "$addr" && "$addr" != null ]] || continue
          if [[ "$client_pid" == "$pid" ]] || descendant "$client_pid" "$pid"; then
            # Hyprland 0.56+ expects Lua dispatchers (legacy movetoworkspacesilent fails).
            ${lib.getExe' pkgs.hyprland "hyprctl"} dispatch \
              "hl.dsp.window.move({ workspace = ${toString cfg.cdp.workspace}, silent = true, window = 'address:$addr' })"
            return 0
          fi
        done < <(${lib.getExe' pkgs.hyprland "hyprctl"} clients -j \
          | ${lib.getExe pkgs.jq} -r '.[] | [.pid, .address] | @tsv')
        sleep 0.25
      done
      echo "warning: automation browser window was not parked on workspace ${toString cfg.cdp.workspace}" >&2
      return 1
    }

    browser=${lib.escapeShellArg (lib.getExe cfg.package)}
    # Chromium ignores --remote-debugging-address and always uses loopback.
    args=(
      --remote-debugging-port=${toString cdpBackendPort}
      --remote-debugging-address=127.0.0.1
      --remote-allow-origins=*
      --user-data-dir=${lib.escapeShellArg cfg.cdp.profileDir}
      --no-first-run
      --no-default-browser-check
      about:blank
    )

    if [[ "''${BROWSER_HEADLESS}" == 1 ]]; then
      exec "$browser" --headless --no-sandbox "''${args[@]}"
    fi

    if [[ -z "''${WAYLAND_DISPLAY:-}" || -z "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
      echo "headed automation browser needs a Hyprland session; run manage-browser on inside it" >&2
      exit 1
    fi

    # Helium's wrapper defaults to --ozone-platform-hint=auto. With DISPLAY set
    # that picks X11 and dies without a working X server in the user unit.
    # Force Wayland; do not pass DISPLAY into this service.
    "$browser" --ozone-platform=wayland "''${args[@]}" &
    pid=$!
    park "$pid" || true
    wait "$pid"
  '';

  # Chromium rejects DevTools HTTP when Host is a hostname (e.g.
  # host.docker.internal). Rewrite Host to the loopback backend so Docker
  # clients can use host.docker.internal; Playwright/Karakeep then rewrite
  # the WebSocket URL back to the client-facing host.
  cdpProxyJs = pkgs.writeText "browser-cdp-proxy.mjs" ''
    import net from "node:net";

    const listenHost = ${builtins.toJSON cfg.cdp.listenAddress};
    const listenPort = ${toString cfg.cdp.port};
    const backendHost = "127.0.0.1";
    const backendPort = ${toString cdpBackendPort};
    const hostRe = /^Host:[^\r\n]*\r\n/im;

    const server = net.createServer((client) => {
      const backend = net.connect(backendPort, backendHost, () => {
        let buf = Buffer.alloc(0);
        let headed = false;

        const flushHeaders = () => {
          if (headed) return;
          const idx = buf.indexOf("\r\n\r\n");
          if (idx === -1) {
            if (buf.length > 65536) {
              backend.write(buf);
              headed = true;
              buf = Buffer.alloc(0);
            }
            return;
          }
          let head = buf.subarray(0, idx).toString("binary");
          if (!head.endsWith("\r\n")) head += "\r\n";
          const replacement = `Host: ''${backendHost}:''${backendPort}\r\n`;
          if (hostRe.test(head)) head = head.replace(hostRe, replacement);
          else {
            const nl = head.indexOf("\r\n");
            head = head.slice(0, nl + 2) + replacement + head.slice(nl + 2);
          }
          const rest = buf.subarray(idx + 4);
          backend.write(Buffer.from(head + "\r\n", "binary"));
          if (rest.length) backend.write(rest);
          headed = true;
          buf = Buffer.alloc(0);
        };

        client.on("data", (chunk) => {
          if (!headed) {
            buf = Buffer.concat([buf, chunk]);
            flushHeaders();
          } else {
            backend.write(chunk);
          }
        });
        backend.on("data", (chunk) => client.write(chunk));
        const closeBoth = () => {
          client.destroy();
          backend.destroy();
        };
        client.on("error", closeBoth);
        backend.on("error", closeBoth);
        client.on("close", () => backend.destroy());
        backend.on("close", () => client.destroy());
      });
      backend.on("error", () => client.destroy());
    });

    server.listen(listenPort, listenHost, () => {
      console.log(
        `CDP proxy listening on ''${listenHost}:''${listenPort} -> ''${backendHost}:''${backendPort}`,
      );
    });
  '';

  cdpProxyScript = pkgs.writeShellScript "browser-cdp-proxy" ''
    set -euo pipefail
    exec ${lib.getExe' pkgs.nodejs "node"} ${cdpProxyJs}
  '';

  mcpScript = pkgs.writeShellScript "browser-mcp" ''
    set -euo pipefail
    install -d -m 0755 \
      ${lib.escapeShellArg cfg.mcp.recordingsPath} \
      ${stateDir}/npm \
      ${stateDir}/config \
      ${stateDir}/cache \
      ${stateDir}/data

    listen=${lib.escapeShellArg cfg.mcp.listenAddress}
    if [[ "$listen" != 127.0.0.1 && "$listen" != 0.0.0.0 ]]; then
      deadline=$((SECONDS + 90))
      while (( SECONDS < deadline )); do
        if ${lib.getExe' pkgs.iproute2 "ip"} -4 addr show \
          | ${lib.getExe pkgs.gnugrep} -q "inet ''${listen}/"; then
          break
        fi
        sleep 1
      done
      if ! ${lib.getExe' pkgs.iproute2 "ip"} -4 addr show \
        | ${lib.getExe pkgs.gnugrep} -q "inet ''${listen}/"; then
        echo "address ''${listen} is not assigned; refusing to bind MCP" >&2
        exit 1
      fi
    fi

    # Client of the CDP unit only. Do not pass a browser binary, profile, or
    # headless/sandbox flags — those belong to browser-cdp.service.
    # Attach to the loopback backend port (not the optional docker-facing proxy).
    exec ${lib.getExe' pkgs.nodejs "npx"} -y @playwright/mcp@${cfg.mcp.playwrightMcpVersion} \
      --cdp-endpoint=http://127.0.0.1:${toString cdpBackendPort} \
      --host "$listen" \
      --port ${toString cfg.mcp.port} \
      --allowed-hosts ${lib.concatMapStringsSep " " lib.escapeShellArg cfg.mcp.allowedHosts} \
      --caps=${cfg.mcp.caps} \
      --output-dir ${lib.escapeShellArg cfg.mcp.recordingsPath} \
      --save-session \
      --viewport-size=${toString cfg.mcp.video.width}x${toString cfg.mcp.video.height}
  '';

  shareScript = pkgs.writeShellScript "browser-recordings-share" ''
    set -euo pipefail
    install -d -m 0755 -o ${user} -g users ${lib.escapeShellArg cfg.mcp.recordingsPath}
    attach=${data.configDirectory}/tools/incus/attach-helium-recordings.sh
    if [[ ! -x "$attach" && ! -f "$attach" ]]; then
      echo "missing $attach" >&2
      exit 0
    fi
    ${lib.concatMapStringsSep "\n" (name: ''
      HELIUM_RECORDINGS=${lib.escapeShellArg cfg.mcp.recordingsPath} "$attach" ${lib.escapeShellArg name} || \
        echo "warning: could not attach recordings to ${name}" >&2
    '') cfg.mcp.shareWith}
  '';

  runtimeEnv = {
    HOME = stateDir;
    XDG_CONFIG_HOME = "${stateDir}/config";
    XDG_CACHE_HOME = "${stateDir}/cache";
    XDG_DATA_HOME = "${stateDir}/data";
    NPM_CONFIG_CACHE = "${stateDir}/npm";
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "1";
    BROWSER_HEADLESS = if cfg.cdp.headless then "1" else "0";
  };
in
{
  options.modules.browser = {
    enable = lib.mkEnableOption ''
      shared automation browser (one process, one profile, one CDP port) for agents, Playwright, and Karakeep. Not the desk browser
    '';

    package = lib.mkOption {
      type = lib.types.package;
      default = inputs.helium-browser.packages.${system}.default;
      description = "Browser package. Clients attach over CDP; replace this to swap the binary.";
    };

    cdp = {
      port = lib.mkOption {
        type = lib.types.port;
        default = 9222;
        description = "Client-facing remote debugging port. Karakeep and Playwright use this.";
      };

      listenAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = ''
          Address the client-facing debugging port binds. Chromium itself only
          listens on loopback; a non-loopback value enables a socat proxy on this
          address (browser moves to port+1 on 127.0.0.1). Use 0.0.0.0 on the host
          that serves containers (they reach it via host.docker.internal). Do not
          add the port to allowedTCPPorts; the firewall keeps LAN clients out.
        '';
      };

      headless = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run without a window. Headed mode needs a Hyprland session and manage-browser on.";
      };

      autoStart = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Start the CDP unit at boot. Otherwise it waits for manage-browser on.";
      };

      profileDir = lib.mkOption {
        type = lib.types.str;
        default = "${stateDir}/profile";
        description = "Dedicated profile. Not the desk browser profile.";
      };

      workspace = lib.mkOption {
        type = lib.types.ints.positive;
        default = 11;
        description = "Hyprland workspace for the headed window. Ignored when headless.";
      };
    };

    mcp = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Install the Playwright MCP unit. It attaches to CDP and never launches a browser.";
      };

      autoStart = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Start the MCP unit at boot. Requires mcp.enable; systemd also starts CDP.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8931;
      };

      listenAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "MCP bind address. Guest VMs use the incusbr0 address, not a public NIC.";
      };

      allowedHosts = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "*" ];
        description = "Host header values Playwright MCP accepts. The bind address is still the socket.";
      };

      playwrightMcpVersion = lib.mkOption {
        type = lib.types.str;
        default = "latest";
      };

      caps = lib.mkOption {
        type = lib.types.str;
        default = "testing,devtools,storage";
      };

      recordingsPath = lib.mkOption {
        type = lib.types.str;
        default = "${stateDir}/recordings";
        description = "Traces, webm, and screenshots. Shared into guests when shareWith is set.";
      };

      video = {
        width = lib.mkOption {
          type = lib.types.int;
          default = 1280;
        };
        height = lib.mkOption {
          type = lib.types.int;
          default = 720;
        };
      };

      shareWith = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Incus guests that should see recordingsPath at the same path.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.mcp.autoStart -> cfg.mcp.enable;
        message = "modules.browser.mcp.autoStart requires modules.browser.mcp.enable";
      }
    ];

    environment.etc."browser/manage.conf".text = ''
      NEEDS_SESSION=${if cfg.cdp.headless then "0" else "1"}
      CDP_PORT=${toString cfg.cdp.port}
      CDP_BACKEND_PORT=${toString cdpBackendPort}
      MCP_PACKAGE=@playwright/mcp@${cfg.mcp.playwrightMcpVersion}
      MCP_CAPS=${cfg.mcp.caps}
      MCP_OUTPUT_DIR=${cfg.mcp.recordingsPath}
      MCP_VIEWPORT=${toString cfg.mcp.video.width}x${toString cfg.mcp.video.height}
    '';

    # Previous automation-browser state dir, moved once.
    system.activationScripts.browserState.text = ''
      if [[ -d /var/lib/helium-browser && ! -e /var/lib/browser ]]; then
        mv /var/lib/helium-browser /var/lib/browser
      fi
    '';

    systemd.tmpfiles.rules = [
      "d ${stateDir} 0755 ${user} users -"
      "d ${cfg.cdp.profileDir} 0755 ${user} users -"
      "d ${cfg.mcp.recordingsPath} 0755 ${user} users -"
      "d ${stateDir}/npm 0755 ${user} users -"
      "d ${stateDir}/config 0755 ${user} users -"
      "d ${stateDir}/cache 0755 ${user} users -"
      "d ${stateDir}/data 0755 ${user} users -"
    ];

    users.users.${user}.linger = lib.mkIf (cfg.cdp.autoStart || cfg.mcp.autoStart) true;

    systemd.user.services.browser-cdp = {
      description = "Shared automation browser (CDP)";
      wantedBy = lib.optionals cfg.cdp.autoStart [ "default.target" ];
      wants = lib.optionals cdpProxyNeeded [ "browser-cdp-proxy.service" ];
      environment = runtimeEnv;
      serviceConfig = {
        ExecStart = cdpScript;
        Restart = "on-failure";
        RestartSec = "5s";
        WorkingDirectory = stateDir;
        # DISPLAY deliberately omitted: it makes Helium choose X11 and crash.
        PassEnvironment = lib.optionals (!cfg.cdp.headless) [
          "WAYLAND_DISPLAY"
          "HYPRLAND_INSTANCE_SIGNATURE"
          "XDG_SESSION_TYPE"
          "XDG_CURRENT_DESKTOP"
          "DBUS_SESSION_BUS_ADDRESS"
        ];
      };
    };

    systemd.user.services.browser-cdp-proxy = lib.mkIf cdpProxyNeeded {
      description = "Forward non-loopback CDP clients to the loopback DevTools port";
      wantedBy = lib.optionals cfg.cdp.autoStart [ "default.target" ];
      after = [ "browser-cdp.service" ];
      bindsTo = [ "browser-cdp.service" ];
      serviceConfig = {
        ExecStart = cdpProxyScript;
        Restart = "on-failure";
        RestartSec = "2s";
      };
    };

    systemd.user.services.browser-mcp = lib.mkIf cfg.mcp.enable {
      description = "Playwright MCP attached to the shared automation browser";
      wantedBy = lib.optionals cfg.mcp.autoStart [ "default.target" ];
      after = [ "browser-cdp.service" ];
      requires = [ "browser-cdp.service" ];
      environment = runtimeEnv;
      # npx resolves `sh` on PATH; without bash the unit crash-loops.
      path = [
        pkgs.nodejs
        pkgs.bash
        pkgs.iproute2
        pkgs.gnugrep
        pkgs.coreutils
        pkgs.gnused
      ];
      serviceConfig = {
        ExecStart = mcpScript;
        Restart = "on-failure";
        RestartSec = "5s";
        WorkingDirectory = stateDir;
      };
    };

    systemd.services.browser-recordings-share = lib.mkIf (cfg.mcp.enable && cfg.mcp.shareWith != [ ]) {
      description = "Mount automation-browser recordings into guests";
      after = [ "incus.service" ];
      wants = [ "incus.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = shareScript;
      };
    };
  };
}
