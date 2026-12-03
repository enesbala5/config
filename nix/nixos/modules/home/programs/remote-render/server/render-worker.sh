# Server side of render-remote. Runs one command in the current directory
# (a job directory made by the client), keeps a machine-readable status.json,
# and lists the files produced by --pull globs in outputs.json.
#
# usage: render-worker [--progress GLOB:TOTAL] [--pull GLOB]... [--gpu]
#                      [--gpu-no-lease] -- CMD ARGS...
#        render-worker cancel|check|ensure|reset|adopt PID
#
# cancel stops the job's process group. check reports whether the recorded
# process is still the one we started. ensure/reset keep src, out and in
# inside this directory. adopt records a pid's start time and boot id.
#
# RENDER_WORKER_POLL (from the Nix wrapper) controls status update frequency.
# RENDER_WORKER_CANCEL_TIMEOUT (seconds) is how long cancel waits before SIGKILL.
# This runs on the render host, reached only through ssh by render-remote.

set -euo pipefail

usage() {
  cat <<'EOF'
usage: render-worker [--progress GLOB:TOTAL] [--pull GLOB]... [--gpu]
                     [--gpu-no-lease] -- CMD ARGS...
       render-worker cancel
       render-worker check
       render-worker ensure
       render-worker reset
       render-worker adopt PID

  Runs CMD in the current directory, reporting state in status.json and the
  paths matching --pull in outputs.json once CMD exits 0. A command that exits
  0 without reaching --progress or producing any --pull output is a failure.
  --gpu         wrap CMD in 'gpu-lease -- xvfb-run -a' (headless GPU rendering).
  --gpu-no-lease wrap CMD in 'xvfb-run -a' only, leaving llama-cpp.service up.
  cancel        SIGTERM the job process group (so gpu-lease can restore
                llama-cpp.service), then SIGKILL if it is still alive.
  check         print alive=0 or alive=1. A reused pid or a new boot id is
                not alive; a stale running status is marked failed.
  ensure        make src/, out/ and in/ real directories inside this job.
  reset         empty out/ and in/, refusing paths that resolve outside the job.
  adopt PID     record PID, its /proc start time, and the boot id.

Environment: RENDER_WORKER_POLL (status interval, seconds),
             RENDER_WORKER_CANCEL_TIMEOUT (seconds before SIGKILL, default 15).
EOF
}

die() {
  printf 'render-worker: %s\n' "$*" >&2
  exit 1
}

usage_error() {
  printf 'render-worker: %s\n' "$*" >&2
  exit 2
}

# --- process identity ------------------------------------------------------
# A pid alone is not enough: after a reboot or a crash the kernel can reuse it.
# starttime is field 22 of /proc/PID/stat (ticks since boot) and boot_id changes
# on every boot, so a mismatch means this is not the process we started.

read_boot_id() {
  local file=${RENDER_WORKER_BOOT_ID_FILE:-/proc/sys/kernel/random/boot_id}
  if [[ -r "$file" ]]; then
    tr -d '[:space:]' <"$file"
  else
    printf 'unknown\n'
  fi
}

# Print field 22 (starttime). comm is wrapped in parentheses and may contain
# spaces, so everything before the last ") " is discarded first.
proc_starttime() {
  local pid=$1 stat rest start
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [[ -r "/proc/$pid/stat" ]] || return 1
  stat=$(<"/proc/$pid/stat")
  rest=${stat#*) }
  # shellcheck disable=SC2034 # placeholders for the fields before starttime
  read -r _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ start _ <<<"$rest"
  [[ "${start:-}" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "$start"
}

process_alive() {
  local pid start boot current legacy
  if [[ -f process.json ]]; then
    pid=$(jq -r '.pid // empty' process.json)
    start=$(jq -r '.starttime // empty' process.json)
    boot=$(jq -r '.boot_id // empty' process.json)
    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    [[ "$(read_boot_id)" == "$boot" ]] || return 1
    current=$(proc_starttime "$pid") || return 1
    [[ "$current" == "$start" ]] || return 1
    kill -0 "$pid" 2>/dev/null
    return
  fi
  # Jobs started before process.json existed: pid liveness only.
  [[ -f pid ]] || return 1
  legacy=$(tr -d '[:space:]' <pid)
  [[ "$legacy" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$legacy" 2>/dev/null
}

# The recorded process is gone but status.json still says the job is in
# progress. Mark it failed so a later `run` of the same id is not refused.
reconcile_dead() {
  local state now
  [[ -f status.json ]] || return 0
  state=$(jq -r '.state // empty' status.json) || return 0
  case "$state" in
    running | queued) ;;
    *) return 0 ;;
  esac
  now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  jq --arg now "$now" --arg error "ended without finishing" '
    .state = "failed" | .updated_at = $now | .error = $error
  ' status.json >status.json.tmp
  mv status.json.tmp status.json
}

cmd_check() {
  (($# == 0)) || usage_error "check takes no arguments"
  if process_alive; then
    echo alive=1
  else
    reconcile_dead
    echo alive=0
  fi
}

cmd_adopt() {
  local pid=${1:-} start boot
  [[ "$pid" =~ ^[0-9]+$ ]] || die "adopt needs a pid"
  shift
  (($# == 0)) || usage_error "adopt takes one pid"
  kill -0 "$pid" 2>/dev/null || die "process $pid is not running"
  start=$(proc_starttime "$pid") || die "cannot read start time of $pid"
  boot=$(read_boot_id)
  jq -n --argjson pid "$pid" --argjson starttime "$start" --arg boot_id "$boot" \
    '{pid: $pid, starttime: $starttime, boot_id: $boot_id}' >process.json.tmp
  mv process.json.tmp process.json
  printf '%s\n' "$pid" >pid.tmp
  mv pid.tmp pid
}

# Direct children from the kernel, so cancel does not need procps.
child_pids() {
  local pid=$1 kids=() child
  [[ -r "/proc/$pid/task/$pid/children" ]] || return 0
  # The file has no trailing newline; read still fills the array.
  read -r -a kids <"/proc/$pid/task/$pid/children" || true
  for child in "${kids[@]+"${kids[@]}"}"; do
    [[ "$child" =~ ^[0-9]+$ ]] || continue
    printf '%s\n' "$child"
  done
}

collect_tree() {
  local pid=$1 child
  [[ "$pid" =~ ^[0-9]+$ ]] || return 0
  printf '%s\n' "$pid"
  while IFS= read -r child; do
    [[ -n "$child" ]] || continue
    collect_tree "$child"
  done < <(child_pids "$pid")
}

# True when the process group or any recorded member is still signalable.
# Group 1 would be every process, so a pid of 0 or 1 is never a job.
still_alive() {
  local group=$1 p
  shift
  [[ "$group" =~ ^[0-9]+$ ]] || return 1
  ((group > 1)) || return 1
  if kill -0 -- "-$group" 2>/dev/null; then
    return 0
  fi
  for p in "$@"; do
    [[ "$p" =~ ^[0-9]+$ ]] || continue
    if kill -0 "$p" 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

signal_job() {
  local sig=$1 group=$2 p
  shift 2
  [[ "$group" =~ ^[0-9]+$ ]] || return 0
  ((group > 1)) || return 0
  kill "-$sig" -- "-$group" 2>/dev/null || true
  for p in "$@"; do
    [[ "$p" =~ ^[0-9]+$ ]] || continue
    kill "-$sig" "$p" 2>/dev/null || true
  done
}

write_terminal_state() {
  local state=$1 error=$2 now
  now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  if [[ -f status.json ]]; then
    jq --arg state "$state" --arg now "$now" --arg error "$error" '
      .version = 1 | .state = $state | .updated_at = $now | .error = $error
    ' status.json >status.json.tmp
  else
    [[ -f started_at ]] || printf '%s\n' "$now" >started_at
    jq -n --arg state "$state" --arg now "$now" --arg error "$error" \
      --arg started "$(<started_at)" \
      '{version: 1, state: $state, started_at: $started, updated_at: $now, error: $error}' \
      >status.json.tmp
  fi
  mv status.json.tmp status.json
}

cmd_cancel() {
  (($# == 0)) || usage_error "cancel takes no arguments"
  local pid timeout deadline members=() state
  if ! process_alive; then
    if [[ -f status.json ]]; then
      state=$(jq -r '.state // empty' status.json)
    else
      state=""
    fi
    case "$state" in
      canceled)
        echo "already canceled"
        ;;
      done | failed)
        echo "job already finished (state=$state); not changed"
        ;;
      running | queued)
        reconcile_dead
        echo "job already ended; marked failed"
        ;;
      *)
        echo "job is not running"
        ;;
    esac
    return 0
  fi

  if [[ -f process.json ]]; then
    pid=$(jq -r '.pid' process.json)
  else
    pid=$(tr -d '[:space:]' <pid)
  fi
  [[ "$pid" =~ ^[0-9]+$ ]] || die "job pid is not a number"
  ((pid > 1)) || die "refusing to signal pid $pid"

  mapfile -t members < <(collect_tree "$pid")
  # SIGTERM first. gpu-lease traps TERM and restarts llama-cpp.service from
  # its EXIT trap, but bash does not run that trap until the foreground child
  # returns. The leader was started with setsid, so its pid is the process
  # group of children that did not setsid themselves.
  signal_job TERM "$pid" "${members[@]+"${members[@]}"}"

  timeout=${RENDER_WORKER_CANCEL_TIMEOUT:-15}
  [[ "$timeout" =~ ^[0-9]+$ ]] || timeout=15
  deadline=$((SECONDS + timeout))
  while still_alive "$pid" "${members[@]+"${members[@]}"}"; do
    if ((SECONDS >= deadline)); then
      break
    fi
    sleep 0.1
  done

  if still_alive "$pid" "${members[@]+"${members[@]}"}"; then
    local more=() survivor branch p cmd killed=0 grace
    mapfile -t more < <(collect_tree "$pid")
    for survivor in "${members[@]+"${members[@]}"}" "${more[@]+"${more[@]}"}"; do
      [[ "$survivor" =~ ^[0-9]+$ && -d "/proc/$survivor" ]] || continue
      while IFS= read -r branch; do
        [[ -n "$branch" ]] && more+=("$branch")
      done < <(collect_tree "$survivor")
    done
    # Drop payloads that ignored TERM, and leave gpu-lease so its deferred
    # trap can still restore llama-cpp. A group-wide SIGKILL would skip it.
    for p in "${more[@]+"${more[@]}"}"; do
      [[ "$p" =~ ^[0-9]+$ ]] || continue
      ((p > 1)) || continue
      [[ -d "/proc/$p" ]] || continue
      cmd=""
      if [[ -r "/proc/$p/cmdline" ]]; then
        cmd=$(tr '\0' ' ' 2>/dev/null <"/proc/$p/cmdline") || true
      fi
      if [[ "$cmd" == *gpu-lease* ]]; then
        continue
      fi
      kill -KILL "$p" 2>/dev/null || true
      killed=1
    done
    grace=$((SECONDS + 2))
    while still_alive "$pid" "${more[@]+"${more[@]}"}"; do
      if ((SECONDS >= grace)); then
        break
      fi
      sleep 0.1
    done
    if still_alive "$pid" "${more[@]+"${more[@]}"}"; then
      signal_job KILL "$pid" "${more[@]+"${more[@]}"}"
      killed=1
      sleep 0.2
    fi
    if ((killed)); then
      printf 'render-worker: cancel escalated to SIGKILL; llama-cpp.service may need a manual restart: sudo systemctl start llama-cpp.service\n' >&2
      write_terminal_state canceled "canceled with SIGKILL; llama-cpp.service may need a manual restart"
    else
      write_terminal_state canceled "canceled"
    fi
  else
    write_terminal_state canceled "canceled"
  fi
  echo canceled
  return 0
}

# out/ and in/ must stay inside this job. A symlink is removed (the link only)
# and replaced with a real directory so rsync --delete cannot follow it.
ensure_real_dir() {
  local job=$1 name=$2 path real
  [[ "$name" =~ ^[a-z]+$ ]] || die "refusing to touch $name"
  path="$job/$name"
  [[ "$path" == "$job/$name" ]] || die "unsafe path: $path"
  if [[ -L "$path" ]]; then
    rm -- "$path"
  elif [[ -d "$path" ]]; then
    real=$(cd -- "$path" && pwd -P)
    [[ "$real" == "$job/$name" ]] || die "refusing to use $real (outside $job)"
    return 0
  elif [[ -e "$path" ]]; then
    rm -f -- "$path"
  fi
  mkdir -p -- "$path"
}

safe_clear_dir() {
  local job=$1 name=$2 path real
  path="$job/$name"
  if [[ -L "$path" ]]; then
    rm -- "$path"
  elif [[ -d "$path" ]]; then
    real=$(cd -- "$path" && pwd -P)
    [[ "$real" == "$job/$name" ]] || die "refusing to delete $real (outside $job)"
    rm -rf -- "$path"
  elif [[ -e "$path" ]]; then
    rm -f -- "$path"
  fi
  mkdir -p -- "$path"
}

job_root() {
  local job
  job=$(pwd -P)
  [[ -n "$job" && "$job" != / ]] || die "refusing to edit $job"
  printf '%s\n' "$job"
}

cmd_ensure() {
  (($# == 0)) || usage_error "ensure takes no arguments"
  local job
  job=$(job_root)
  ensure_real_dir "$job" src
  ensure_real_dir "$job" out
  ensure_real_dir "$job" in
}

cmd_reset() {
  (($# == 0)) || usage_error "reset takes no arguments"
  local job
  job=$(job_root)
  safe_clear_dir "$job" out
  safe_clear_dir "$job" in
}

case "${1:-}" in
  --protocol-version) echo 1; exit ;;
  cancel) shift; cmd_cancel "$@"; exit ;;
  check) shift; cmd_check "$@"; exit ;;
  ensure) shift; cmd_ensure "$@"; exit ;;
  reset) shift; cmd_reset "$@"; exit ;;
  adopt) shift; cmd_adopt "$@"; exit ;;
esac

POLL=${RENDER_WORKER_POLL:-3}
progress_glob="" progress_total=0
pulls=()
gpu=0 no_lease=0

while (($#)); do
  case "$1" in
    --progress)
      spec=${2:?--progress needs GLOB:TOTAL}
      shift 2
      [[ "$spec" == *:* ]] || usage_error "--progress must be GLOB:TOTAL: $spec"
      progress_glob=${spec%:*}
      progress_total=${spec##*:}
      [[ "$progress_total" =~ ^[0-9]+$ ]] || usage_error "--progress total must be an integer: $progress_total"
      ;;
    --pull) pulls+=("${2:?--pull needs a glob}"); shift 2 ;;
    --gpu) gpu=1; shift ;;
    --gpu-no-lease) gpu=1; no_lease=1; shift ;;
    -h | --help) usage; exit 0 ;;
    --) shift; break ;;
    *) usage_error "unknown option: $1" ;;
  esac
done
(($#)) || usage_error "no command after --"
cmd=("$@")

[[ -n "$progress_glob" || "$progress_total" -eq 0 ]] || usage_error "--progress needs both a glob and a total"

if ((gpu)); then
  command -v xvfb-run >/dev/null 2>&1 || die "xvfb-run is not on PATH"
  if ((no_lease == 0)); then
    command -v gpu-lease >/dev/null 2>&1 || die "gpu-lease is not on PATH"
  fi
fi

STATUS=status.json
OUTPUTS=outputs.json
LOG=run.log

# Terminal-only status fields. They are empty while queued/running.
exit_code=""
pulled=""
pull_total=${#pulls[@]}

# Globs are restricted to a fixed directory with a wildcard in the last
# component, e.g. out/frames/*.png. Nix's bash has no compgen, so find does the
# expansion. A pattern with no matches yields zero, never a literal path.
glob_matches() {
  local glob=$1 dir pattern
  dir=${glob%/*}
  pattern=${glob##*/}
  [[ "$dir" != "$glob" ]] || dir=.
  [[ -n "$pattern" ]] || pattern='*'
  [[ -d "$dir" ]] || return 0
  find "$dir" -maxdepth 1 -type f -name "$pattern" -print | sed 's#^\./##'
}

count_progress() {
  [[ -n "$progress_glob" ]] || { echo 0; return; }
  glob_matches "$progress_glob" | wc -l | tr -d ' '
}

write_status() {
  local state=$1 progress_done=$2 error=$3
  [[ -f started_at ]] || date -u +%Y-%m-%dT%H:%M:%SZ >started_at
  local started
  started=$(<started_at)
  jq -n \
    --arg state "$state" \
    --arg started "$started" \
    --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --argjson progress_done "$progress_done" \
    --argjson total "$progress_total" \
    --argjson code "${exit_code:-null}" \
    --argjson pulled "${pulled:-null}" \
    --argjson pull_total "$pull_total" \
    --arg error "$error" \
    --argjson has_progress "$([[ -n "$progress_glob" ]] && echo true || echo false)" \
    '{
      version: 1,
      state: $state,
      started_at: $started,
      updated_at: $now
    }
    + (if $has_progress then {progress_done: $progress_done, progress_total: $total} else {} end)
    + (if $code != null then {exit_code: $code} else {} end)
    + (if $pulled != null then {pulled: $pulled} else {} end)
    + (if $pull_total > 0 then {pull_total: $pull_total} else {} end)
    + (if $error != "" then {error: $error} else {} end)' \
    >"$STATUS.tmp"
  mv "$STATUS.tmp" "$STATUS"
}

write_outputs() {
  local out=() glob match
  for glob in "${pulls[@]}"; do
    while IFS= read -r match; do
      [[ -n "$match" ]] && out+=("$match")
    done < <(glob_matches "$glob")
  done
  printf '%s\n' "${out[@]}" | jq -R 'select(length > 0)' | jq -s . >"$OUTPUTS.tmp"
  mv "$OUTPUTS.tmp" "$OUTPUTS"
}

watch_progress() {
  local pid=$1
  while kill -0 "$pid" 2>/dev/null; do
    write_status running "$(count_progress)" ""
    sleep "$POLL"
  done
}

# A squashed tail misses errors printed early in a long log (e.g. Blender's
# OSError before it exits 0). Keep the real exit code and the matching error
# lines from the whole log, then the tail for context.
error_report() {
  local reason=$1
  {
    printf 'command exit code: %s\n' "$cmd_code"
    printf '%s\n' "$reason"
    printf '%s\n' '--- error lines in run.log ---'
    sed -n '/Traceback (most recent call last):/,/^$/p' "$LOG" 2>/dev/null | head -n 40 || true
    grep -nEi 'traceback|error|exception|fatal|segfault|signal|abort|failed|could not be opened|no such file|cannot open|unhandled' "$LOG" 2>/dev/null | head -n 20 || true
    printf '%s\n' '--- last 15 lines of run.log ---'
    tail -n 15 "$LOG" 2>/dev/null || true
  } | head -c 4000
}

rm -f "$STATUS" "$OUTPUTS" exitcode started_at
write_status queued 0 ""

if ((gpu)); then
  if ((no_lease)); then
    wrapped=(xvfb-run -a "${cmd[@]}")
  else
    worker_start=$(proc_starttime "$$") || die "cannot read worker start time"
    wrapped=(gpu-lease --watch-process "$$:$worker_start" -- xvfb-run -a "${cmd[@]}")
  fi
else
  wrapped=("${cmd[@]}")
fi

"${wrapped[@]}" &
pid=$!
watch_progress "$pid" &
watch_pid=$!

set +e
wait "$pid"
code=$?
set -e
cmd_code=$code

kill "$watch_pid" 2>/dev/null || true
wait "$watch_pid" 2>/dev/null || true

# Write outputs on either path so partial results can still be pulled.
write_outputs
done_count=$(count_progress)
pulled=$(jq -r 'length' "$OUTPUTS")

reasons=()
if [[ -n "$progress_glob" ]] && ((done_count < progress_total)); then
  reasons+=("progress only $done_count/$progress_total")
fi
if ((pull_total > 0 && pulled == 0)); then
  reasons+=("no files matched --pull ${pulls[*]}")
fi
if ((code == 0 && ${#reasons[@]} > 0)); then
  code=1
fi

echo "$code" >exitcode
exit_code=$cmd_code
if ((code == 0)); then
  write_status "done" "$done_count" ""
else
  if ((${#reasons[@]} == 0)); then
    reasons+=("command failed")
  fi
  reason=$(IFS='; '; printf '%s' "${reasons[*]}")
  write_status failed "$done_count" "$(error_report "$reason")"
fi

exit "$code"