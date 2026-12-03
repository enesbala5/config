# Expects systemctl_bin and tool_path from the Nix wrapper.
# Invoked as: gpu-lease -- command [args...]
# Re-execs itself with sudo when unprivileged. The payload runs as SUDO_USER.

unit="llama-cpp.service"
vram_limit=$((1024 * 1024 * 1024))
wait_secs="${GPU_LEASE_VRAM_WAIT:-15}"
lock_path="${GPU_LEASE_LOCK:-/run/gpu-lease.lock}"
sysfs="${GPU_LEASE_SYSFS:-/sys/class/drm}"

usage() {
  echo "usage: gpu-lease [--watch-process PID:STARTTIME] -- command [args...]" >&2
  exit 2
}

user_path=""
if [[ "${1:-}" == "--user-path" ]]; then
  if [[ $# -lt 2 ]]; then
    usage
  fi
  user_path="$2"
  shift 2
fi

watch_process=""
watch_args=()
if [[ "${1:-}" == "--watch-process" ]]; then
  watch_process=${2:-}
  [[ "$watch_process" =~ ^[1-9][0-9]*:[0-9]+$ ]] || usage
  watch_args=(--watch-process "$watch_process")
  shift 2
fi

if [[ "${1:-}" != "--" ]]; then
  usage
fi
shift
if [[ $# -lt 1 ]]; then
  usage
fi

if [[ "${GPU_LEASE_TEST:-}" != 1 && "$(id -u)" -ne 0 ]]; then
  # sudoers lists the store path. $0 is usually the /run/current-system symlink,
  # and sudo does not follow it when matching NOPASSWD.
  self=$0
  if [[ "$self" != /* ]]; then
    self=$(command -v -- "$self")
  fi
  self=$(readlink -f -- "$self")
  exec sudo -n -- "$self" --user-path "${PATH-}" "${watch_args[@]}" -- "$@"
fi

export PATH="${tool_path}:${PATH-}"

if [[ "${GPU_LEASE_TEST:-}" != 1 ]]; then
  if [[ -z "${SUDO_USER:-}" ]]; then
    echo "gpu-lease: refusing to run the command as root" >&2
    exit 1
  fi
  if [[ -z "$user_path" ]]; then
    echo "gpu-lease: missing user PATH; run gpu-lease from your user, not a root shell" >&2
    exit 1
  fi
fi

# The detached worker can be killed by its user; the sudo side cannot.
# Check its identity across the privileged startup phase, including zombies.
require_render_worker() {
  local identity=$1 pid stat state start
  [[ -n "$identity" ]] || return 0
  pid=${identity%%:*}
  if { IFS= read -r stat <"/proc/$pid/stat"; } 2>/dev/null; then
    # shellcheck disable=SC2034 # placeholders for fields before starttime
    read -r state _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ start _ <<<"${stat##*) }"
    if [[ "$state" != Z && "$state" != X && "$start" == "${identity#*:}" ]]; then
      return 0
    fi
  fi
  echo "gpu-lease: render worker ended; not starting the payload" >&2
  exit 143
}

require_render_worker "$watch_process"
mkdir -p "$(dirname "$lock_path")"
exec 9>"$lock_path"
if ! flock -n 9; then
  echo "gpu-lease: another lease is running" >&2
  exit 1
fi

stopped=0

restore() {
  status=$?
  if [[ "$stopped" -eq 1 ]]; then
    if ! "$systemctl_bin" start "$unit"; then
      echo "gpu-lease: failed to start ${unit}. Recover with: sudo systemctl start ${unit}" >&2
      if [[ "$status" -eq 0 ]]; then
        status=1
      fi
    fi
  fi
  exit "$status"
}

trap restore EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if "$systemctl_bin" is-active --quiet "$unit"; then
  require_render_worker "$watch_process"
  echo "gpu-lease: stopping ${unit} (in-flight /v1 requests will fail)" >&2
  stopped=1
  "$systemctl_bin" stop "$unit"
fi

wait_for_vram() {
  local deadline=$((SECONDS + wait_secs))
  local saw=0
  local max=0
  local n=0
  local reading
  while true; do
    require_render_worker "$watch_process"
    saw=0
    max=0
    for reading in "${sysfs}"/card*/device/mem_info_vram_used; do
      saw=1
      [[ -r "$reading" ]] || continue
      n="$(<"$reading")"
      [[ "$n" =~ ^[0-9]+$ ]] || continue
      if (( n > max )); then
        max=$n
      fi
    done
    if [[ "$saw" -eq 0 ]]; then
      echo "gpu-lease: no VRAM sysfs under ${sysfs}; continuing" >&2
      return 0
    fi
    if (( max < vram_limit )); then
      return 0
    fi
    if (( SECONDS >= deadline )); then
      echo "gpu-lease: VRAM still ${max} bytes after ${wait_secs}s (limit ${vram_limit})" >&2
      return 1
    fi
    sleep 0.2
  done
}

wait_for_vram
require_render_worker "$watch_process"

if [[ -n "$watch_process" ]]; then
  # Check again after runuser has switched back to the user. If cancel raced
  # with the handoff, either this check refuses launch or the launch process
  # is already user-owned and can receive the job's signals.
  set -- "$BASH" -c "$(declare -f require_render_worker)
require_render_worker \"\$1\"
shift
exec \"\$@\"" gpu-lease-launch "$watch_process" "$@"
fi

if [[ "${GPU_LEASE_TEST:-}" == 1 ]]; then
  "$@"
else
  runuser -u "$SUDO_USER" -- env "PATH=${user_path}" "$@"
fi
