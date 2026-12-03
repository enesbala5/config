#!/usr/bin/env bash
# render-remote and render-worker against a fake server. `ssh` runs the remote
# command locally in a scratch "render host home"; rsync is real and uses that
# ssh. Only make, blender, ffmpeg, gpu-lease and xvfb-run are stand-ins; the
# real render-worker script is exercised. Needs bash, coreutils, sed, jq,
# rsync, util-linux.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
client="$here/../render-remote.sh"
worker="$here/../../server/render-worker.sh"
macbook=${RENDER_MACBOOK_SCRIPT:-"$here/../../../../../../../../scripts/utilities/render-macbook"}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

export FAKE_REMOTE_HOME="$work/remote-home"
export HOME="$work/laptop-home"
export XDG_STATE_HOME="$work/state"
export RENDER_REMOTE_HOST=fakehost
export RENDER_REMOTE_ROOT=render-jobs
export RENDER_REMOTE_POLL=0.1
export RENDER_REMOTE_MAX_UNREACHABLE=3
mkdir -p "$FAKE_REMOTE_HOME" "$HOME" "$work/bin" "$work/comp/blender" "$work/input" "$work/other"
printf '{"engine":"EEVEE","duration":1,"fps":4}\n' >"$work/comp/scene.json"
printf 'entry\n' >"$work/comp/blender/main.py"
mkdir -p "$work/comp/out"
printf 'stale\n' >"$work/comp/out/old-frame.png"
printf 'take\n' >"$work/input/take.mp4"
printf 'other\n' >"$work/other/take.mp4"
: >"$work/calls"

# --- fakes -------------------------------------------------------------------

cat >"$work/bin/ssh" <<'EOF'
#!/usr/bin/env bash
# ssh [-o X]... HOST COMMAND...: run COMMAND locally inside the fake remote home.
if [[ -n "${FAKE_SSH_DOWN:-}" ]]; then echo "ssh: unreachable" >&2; exit 255; fi
while [[ "${1:-}" == -* ]]; do
  if [[ "$1" == -o ]]; then shift 2; else shift; fi
done
shift # host
cd "$FAKE_REMOTE_HOME"
if [[ "${1:-}" == bash && "${2:-}" == -s ]]; then
  shift 2
  exec bash -s "$@"
else
  exec bash -c "$*"
fi
EOF

cat >"$work/bin/gpu-lease" <<'EOF'
#!/usr/bin/env bash
# Not exec'd: a TERM trap has to survive so cancel can prove llama-cpp returns.
echo lease >>"$FAKE_CALLS"
restore() {
  [[ -n "${FAKE_LLAMA_STATE:-}" ]] || return 0
  printf 'running\n' >"$FAKE_LLAMA_STATE"
}
trap restore EXIT
trap 'exit 143' TERM
[[ "${1:-}" == --watch-process && "${2:-}" =~ ^[0-9]+:[0-9]+$ && "${3:-}" == -- ]] || exit 64
shift 3
if [[ -n "${FAKE_LLAMA_STATE:-}" ]]; then
  printf 'stopped\n' >"$FAKE_LLAMA_STATE"
fi
"$@"
EOF

cat >"$work/bin/xvfb-run" <<'EOF'
#!/usr/bin/env bash
echo xvfb >>"$FAKE_CALLS"
shift # -a
exec "$@"
EOF

cat >"$work/bin/blender" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat >"$work/bin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF

cat >"$work/bin/make" <<'EOF'
#!/usr/bin/env bash
# Just enough of make -C to produce the files the render contract expects.
target="" out="" first=1 last=${FAKE_FRAMES:-4}
while (($#)); do
  case "$1" in
    -C) shift; cd "$1" ;;
    look | render | frames) target=$1 ;;
    OUT=*) out=${1#OUT=} ;;
    START=*) first=${1#START=} ;;
    END=*) last=${1#END=} ;;
  esac
  shift
done
[[ -n "$out" ]] || exit 64
[[ -z "${FAKE_NO_OUTPUT:-}" ]] || exit 0
if [[ -n "${FAKE_EARLY_ERROR:-}" ]]; then
  echo "OSError: Python file blender/main.py could not be opened" >&2
  for ((i = 1; i <= 30; i++)); do echo "noise line $i"; done
  exit 0
fi
mkdir -p "$out/frames"
if [[ "$target" == look ]]; then
  printf 'still\n' >"$out/still.png"
  exit 0
fi
for ((i = first; i <= last; i++)); do
  [[ "${FAKE_SKIP_FRAME:-}" != "$i" ]] || continue
  printf 'frame\n' >"$out/frames/$(printf '%04d' "$i").png"
  if [[ -n "${FAKE_FAIL:-}" && "$i" -ge "$FAKE_FAIL" ]]; then
    echo "fake make exploded at frame $i" >&2
    exit 7
  fi
  sleep "${FAKE_FRAME_SLEEP:-0}"
done
if [[ "$target" != frames ]]; then
  printf 'mp4\n' >"$out/macbook.mp4"
fi
EOF

{
  echo '#!/usr/bin/env bash'
  echo 'set -euo pipefail'
  cat "$client"
} >"$work/bin/render-remote"

# The real worker, with a short poll and the fake tools on PATH.
{
  printf '#!%s\n' "$(command -v bash)"
  printf 'export PATH="%s:$PATH"\n' "$work/bin"
  cat <<'EOF'
export RENDER_WORKER_POLL=0.1
if [[ "${FAKE_OLD_WORKER:-}" == 1 ]]; then exit 2; fi
EOF
  cat "$worker"
} >"$work/bin/render-worker"
# The Nix sandbox has no /usr/bin/env.
sed -i "1s|.*|#!$(command -v bash)|" "$work/bin/"*
chmod +x "$work/bin"/*
export FAKE_CALLS="$work/calls"
export PATH="$work/bin:$PATH"

# --- harness -----------------------------------------------------------------

fails=0
run() { # run <name> <expected exit> <args...>; output in $work/out.txt
  local name=$1 want=$2 got=0
  shift 2
  bash -euo pipefail "$client" "$@" >"$work/out.txt" 2>&1 || got=$?
  if [[ "$got" != "$want" ]]; then
    echo "FAIL $name: exit $got, wanted $want"
    sed 's/^/    /' "$work/out.txt"
    fails=$((fails + 1))
    return 1
  fi
}
expect() { # expect <name> <grep pattern>; pattern must appear in the last output
  if ! grep -q -- "$2" "$work/out.txt"; then
    echo "FAIL $1: output lacks '$2'"
    sed 's/^/    /' "$work/out.txt"
    fails=$((fails + 1))
  fi
}
check() { # check <name> <test args...>
  local name=$1
  shift
  if ! "$@"; then
    echo "FAIL $name"
    fails=$((fails + 1))
  fi
}
jq_ok() { jq -e "$1" "$2" >/dev/null; }

comp="$work/comp"
rec="$work/input/take.mp4"
out="$work/out"

base=(run --job happy --out "$out" --progress 'out/frames/*.png:4'
  --pull 'out/macbook.mp4' --upload "$rec" --gpu "$comp"
  -- make -C src render OUT=../out RECORDING=../in/take.mp4)

# 1. happy path: sync, run under gpu-lease + xvfb, watch progress, pull output
if run happy 0 "${base[@]}"; then
  expect happy "all done"
  expect happy "4/4 (100%)"
  expect happy "pulled macbook.mp4"
  check happy-result test "$(cat "$out/macbook.mp4")" = mp4
  check happy-src test -f "$FAKE_REMOTE_HOME/render-jobs/happy/src/scene.json"
  check happy-no-out test ! -e "$FAKE_REMOTE_HOME/render-jobs/happy/src/out/old-frame.png"
  check happy-upload test -f "$FAKE_REMOTE_HOME/render-jobs/happy/in/take.mp4"
  check happy-lease grep -q lease "$work/calls"
  check happy-xvfb grep -q xvfb "$work/calls"
fi

# 2. rerun: the finished output is already local
if run rerun 0 "${base[@]}"; then
  expect rerun "nothing to do"
fi

# 3. failure: stopped at frame 2, error reported, no output pulled
: >"$work/calls"
export FAKE_FAIL=2
if run failure 1 run --job flaky --out "$work/out-f" --progress 'out/frames/*.png:4' \
  --pull 'out/macbook.mp4' --upload "$rec" "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect failure "job failed"
  expect failure "fake make exploded"
  check failure-no-pull test ! -e "$work/out-f/macbook.mp4"
fi
unset FAKE_FAIL

# 4. --look has no progress and does not use the GPU path
: >"$work/calls"
if run look 0 run --job look --out "$work/out-l" --pull 'out/still.png' \
  --upload "$rec" "$comp" \
  -- make -C src look OUT=../out RECORDING=../in/take.mp4; then
  expect look "all done"
  check look-result test "$(cat "$work/out-l/still.png")" = still
  check look-no-lease bash -c 'test ! -s "$FAKE_CALLS"'
fi

# 5. detach, observe, re-attach
export FAKE_FRAMES=6 FAKE_FRAME_SLEEP=0.15
if run detach 0 run --job slow --no-wait --out "$work/out-s" \
  --progress 'out/frames/*.png:6' --pull 'out/macbook.mp4' --upload "$rec" "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect detach "re-attach any time: render-remote watch slow"
  run status-running 3 status slow || true
  expect status-running "running\|no status yet"
  run watch 0 watch slow || true
  expect watch "all done"
  check watch-result test -s "$work/out-s/macbook.mp4"
  run status-done 0 status slow || true
  expect status-done "done"
fi
unset FAKE_FRAMES FAKE_FRAME_SLEEP

# 6. a flaky network does not abandon the job; pull still works
run pull-missing 0 pull happy --out "$work/out-p" || true
check pull-copies test -s "$work/out-p/macbook.mp4"
export FAKE_SSH_DOWN=1
run unreachable 1 watch happy --out "$work/out-u" || true
expect unreachable "the job continues there"
unset FAKE_SSH_DOWN

# 7. exit 0 with no outputs is a failure, not a done job
export FAKE_NO_OUTPUT=1
if run no-output 1 run --job no-output --out "$work/out-no" \
  --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect no-output "job failed"
  expect no-output "no files matched --pull"
  check no-output-status jq_ok '.state == "failed" and .exit_code == 0 and .pulled == 0' \
    "$FAKE_REMOTE_HOME/render-jobs/no-output/status.json"
fi
unset FAKE_NO_OUTPUT

# 7b. an early error in a long log still reaches status.json
export FAKE_EARLY_ERROR=1
if run early-error 1 run --job early-error --out "$work/out-early" \
  --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect early-error "OSError: Python file blender/main.py could not be opened"
fi
unset FAKE_EARLY_ERROR

# 8. exit 0 with unmet --progress is a failure too
export FAKE_FRAMES=2
if run short-progress 1 run --job short --out "$work/out-short" \
  --progress 'out/frames/*.png:4' --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect short-progress "job failed"
  expect short-progress "progress only 2/4"
fi
unset FAKE_FRAMES

# 9. status and logs expose the real cause, not just a squashed tail
run status-failed 1 status flaky || true
expect status-failed "command exit code: 7"
expect status-failed "fake make exploded"
run logs-failed 0 logs flaky
expect logs-failed "fake make exploded"

# 10. --gpu-no-lease keeps the LLM service up
: >"$work/calls"
if run no-lease 0 run --job nolease --out "$work/out-nl" \
  --pull 'out/macbook.mp4' --gpu-no-lease "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  check no-lease-xvfb grep -q xvfb "$work/calls"
  check no-lease-no-lease bash -c '! grep -q lease "$FAKE_CALLS"'
fi

# 11. --no-sync reuses staged assets, but refuses an unstaged job
run unstaged 1 run --job staged --no-sync --out "$work/out-staged" \
  --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
expect unstaged "already staged"
if run staged 0 run --job staged --out "$work/out-staged" \
  --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  check staged-result test -s "$work/out-staged/macbook.mp4"
fi
if run nosync 0 run --job staged --no-sync --out "$work/out-nosync" \
  --pull 'out/macbook.mp4' "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4; then
  expect nosync "reusing staged"
  check nosync-result test -s "$work/out-nosync/macbook.mp4"
fi

# 12. the documented paths match the actual job layout
run help 0 --help
expect help "src/blender/main.py"
expect help "llama-cpp.service"
expect help "--keep-out"
expect help "cancel"

# 13. argument errors
run no-args 2 || true
run bad-job 2 status "Not_Kebab" || true
run no-dir 2 run --job x || true
run no-cmd 2 run "$comp" || true
run bad-progress 2 run --progress nocolon "$comp" -- true || true
run duplicate-upload 1 run --job dup --upload "$rec" --upload "$work/other/take.mp4" "$comp" -- true || true
run cancel-usage 2 cancel || true

# 14. cancel stops the process group and lets gpu-lease restore llama-cpp
export FAKE_LLAMA_STATE="$work/llama-state"
printf 'running\n' >"$FAKE_LLAMA_STATE"
if run cancel-start 0 run --job cancel-me --no-wait --gpu --out "$work/out-c" \
  "$comp" -- bash -c 'sleep 300 & echo $! > child.pid; wait'; then
  for _ in $(seq 1 50); do
    [[ -s "$FAKE_REMOTE_HOME/render-jobs/cancel-me/child.pid" ]] && break
    sleep 0.05
  done
  check cancel-stopped test "$(cat "$FAKE_LLAMA_STATE")" = stopped
  run cancel-once 0 cancel cancel-me || true
  expect cancel-once "^canceled$"
  check cancel-llama test "$(cat "$FAKE_LLAMA_STATE")" = running
  if grep -q SIGKILL "$work/out.txt"; then
    echo "FAIL cancel-no-kill: graceful cancel escalated"
    sed 's/^/    /' "$work/out.txt"
    fails=$((fails + 1))
  fi
  child=$(cat "$FAKE_REMOTE_HOME/render-jobs/cancel-me/child.pid")
  if kill -0 "$child" 2>/dev/null; then
    echo "FAIL cancel-child: $child still alive"
    fails=$((fails + 1))
  fi
  run cancel-twice 0 cancel cancel-me || true
  expect cancel-twice "already canceled"
  run cancel-status 1 status cancel-me || true
  expect cancel-status "canceled"
  run cancel-watch 1 watch cancel-me --out "$work/out-c" || true
  expect cancel-watch "job canceled"
fi
unset FAKE_LLAMA_STATE

# 15. a child that ignores SIGTERM is SIGKILL'd, with a warning
export FAKE_LLAMA_STATE="$work/llama-kill"
export RENDER_WORKER_CANCEL_TIMEOUT=1
printf 'running\n' >"$FAKE_LLAMA_STATE"
run cancel-kill-start 0 run --job cancel-kill --no-wait --gpu --out "$work/out-k" \
  "$comp" -- bash -c 'trap "" TERM; sleep 300 & echo $! > child.pid; wait' || true
for _ in $(seq 1 50); do
  [[ -s "$FAKE_REMOTE_HOME/render-jobs/cancel-kill/child.pid" ]] && break
  sleep 0.05
done
run cancel-kill 0 cancel --job cancel-kill || true
expect cancel-kill "SIGKILL"
expect cancel-kill "llama-cpp.service"
check cancel-kill-llama test "$(cat "$FAKE_LLAMA_STATE")" = running
child=$(cat "$FAKE_REMOTE_HOME/render-jobs/cancel-kill/child.pid")
if kill -0 "$child" 2>/dev/null; then
  echo "FAIL cancel-kill-child: $child still alive"
  fails=$((fails + 1))
fi
unset FAKE_LLAMA_STATE RENDER_WORKER_CANCEL_TIMEOUT

# 16. cancel of a finished job is a no-op; an unknown id is an error
run cancel-done 0 cancel happy || true
expect cancel-done "already finished"
check cancel-done-state jq_ok '.state == "done"' \
  "$FAKE_REMOTE_HOME/render-jobs/happy/status.json"
run cancel-missing 1 cancel missing-job || true
expect cancel-missing "no job"

# 17. a reused pid (start time mismatch) is not "running", and the id can be rerun
sleep 180 &
stale_pid=$!
stale_job="$FAKE_REMOTE_HOME/render-jobs/stale"
mkdir -p "$stale_job"
(
  cd "$stale_job"
  "$work/bin/render-worker" adopt "$stale_pid"
  jq '.starttime = 1' process.json >process.json.tmp
  mv process.json.tmp process.json
  printf '%s\n' '{"version":1,"state":"running","started_at":"x","updated_at":"x"}' >status.json
)
run stale-status 1 status stale || true
expect stale-status "ended without finishing"
check stale-state jq_ok '.state == "failed" and .error == "ended without finishing"' \
  "$stale_job/status.json"
run stale-rerun 0 run --job stale --out "$work/out-stale" --pull 'out/macbook.mp4' \
  "$comp" -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
expect stale-rerun "all done"
kill "$stale_pid" 2>/dev/null || true

# 18. a boot-id change (reboot) is the same kind of stale job
sleep 180 &
boot_pid=$!
boot_job="$FAKE_REMOTE_HOME/render-jobs/bootid"
mkdir -p "$boot_job"
(
  cd "$boot_job"
  "$work/bin/render-worker" adopt "$boot_pid"
  printf '%s\n' '{"version":1,"state":"running","started_at":"x","updated_at":"x"}' >status.json
)
printf 'not-this-boot\n' >"$work/other-boot"
RENDER_WORKER_BOOT_ID_FILE="$work/other-boot" run boot-status 1 status bootid || true
expect boot-status "ended without finishing"
check boot-state jq_ok '.state == "failed"' "$boot_job/status.json"
kill "$boot_pid" 2>/dev/null || true

# 19. reusing a job id deletes stale src/ files and leftover outputs
echo precious >"$FAKE_REMOTE_HOME/precious"
mkdir -p "$FAKE_REMOTE_HOME/render-jobs/tidy"
echo neighbor >"$FAKE_REMOTE_HOME/render-jobs/tidy/neighbor.txt"
echo outside >"$FAKE_REMOTE_HOME/render-jobs/unrelated.txt"
echo extra >"$comp/extra.txt"
echo note >"$work/other/note.txt"
run tidy1 0 run --job tidy --out "$work/out-tidy" --pull 'out/macbook.mp4' \
  --upload "$rec" --upload "$work/other/note.txt" "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
tidy="$FAKE_REMOTE_HOME/render-jobs/tidy"
echo stale >"$tidy/src/removed.txt"
mkdir -p "$tidy/out/frames"
echo leftover >"$tidy/out/frames/9999.png"
echo oldcfg >"$tidy/in/old.json"
rm -f "$comp/extra.txt" "$work/out-tidy/macbook.mp4"
run tidy2 0 run --job tidy --out "$work/out-tidy" --pull 'out/macbook.mp4' \
  --upload "$rec" "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
check tidy-extra test ! -e "$tidy/src/extra.txt"
check tidy-removed test ! -e "$tidy/src/removed.txt"
check tidy-frame test ! -e "$tidy/out/frames/9999.png"
check tidy-old-in test ! -e "$tidy/in/old.json"
check tidy-note test ! -e "$tidy/in/note.txt"
check tidy-take test -f "$tidy/in/take.mp4"
check tidy-neighbor test -f "$tidy/neighbor.txt"
check tidy-precious test -f "$FAKE_REMOTE_HOME/precious"
check tidy-unrelated test -f "$FAKE_REMOTE_HOME/render-jobs/unrelated.txt"
check tidy-scene test -f "$tidy/src/scene.json"

# 20. --keep-out keeps partial outputs; src/ is still limited to the job
echo stale2 >"$tidy/src/removed-again.txt"
mkdir -p "$tidy/out/frames"
echo leftover >"$tidy/out/frames/9999.png"
echo oldcfg >"$tidy/in/old.json"
rm -f "$work/out-tidy/macbook.mp4"
run tidy3 0 run --job tidy --keep-out --out "$work/out-tidy" --pull 'out/macbook.mp4' \
  --upload "$rec" "$comp" \
  -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
check tidy-keep-frame test -f "$tidy/out/frames/9999.png"
check tidy-keep-in test -f "$tidy/in/old.json"
check tidy-keep-src test ! -e "$tidy/src/removed-again.txt"
check tidy-keep-neighbor test -f "$tidy/neighbor.txt"

# 21. a src/ symlink is replaced, never used as an rsync --delete target
secret="$work/secret-tree"
mkdir -p "$secret"
echo topsecret >"$secret/file"
linkjob="$FAKE_REMOTE_HOME/render-jobs/linked"
mkdir -p "$linkjob"
ln -s "$secret" "$linkjob/src"
run linked 0 run --job linked --out "$work/out-link" --pull 'out/macbook.mp4' \
  "$comp" -- make -C src render OUT=../out RECORDING=../in/take.mp4 || true
check link-secret test -f "$secret/file"
check link-real test ! -L "$linkjob/src"
check link-scene test -f "$linkjob/src/scene.json"
outsecret="$work/out-secret"
mkdir -p "$outsecret"
echo hidden >"$outsecret/file"
outjob="$FAKE_REMOTE_HOME/render-jobs/outlink"
mkdir -p "$outjob/in"
ln -s "$outsecret" "$outjob/out"
if ! (cd "$outjob" && "$work/bin/render-worker" reset) >"$work/reset.txt" 2>&1; then
  echo "FAIL reset-symlink"
  sed 's/^/    /' "$work/reset.txt"
  fails=$((fails + 1))
fi
check reset-secret test -f "$outsecret/file"
check reset-not-link test ! -L "$outjob/out"
check reset-dir test -d "$outjob/out"

# 22. Older workers must not be diagnosed as SSH failures.
export FAKE_OLD_WORKER=1
for action in status watch cancel pull; do
  run "$action-old-worker" 1 "$action" happy || true
  expect "$action-old-worker" "missing or outdated"
done
run run-old-worker 1 run --job old-worker "$comp" -- true || true
expect run-old-worker "nothing was uploaded"
check no-old-job test ! -e "$FAKE_REMOTE_HOME/render-jobs/old-worker"
unset FAKE_OLD_WORKER

# 23. Range bakes don't count or pull preserved frames, even in the range.
export MACBOOK_DIR="$comp"
range_job="$FAKE_REMOTE_HOME/render-jobs/range-check"
mkdir -p "$range_job/out/frames" "$range_job/out/rebake/old/frames"
for frame in 0001 0002 0003 0004; do
  echo stale >"$range_job/out/frames/$frame.png"
  echo stale >"$range_job/out/rebake/old/frames/$frame.png"
done
range_args=(--job range-check --start 2 --end 3)
range_code=0
FAKE_SKIP_FRAME=3 bash "$macbook" "${range_args[@]}" --out "$work/range-short" "$rec" \
  >"$work/out.txt" 2>&1 || range_code=$?
check range-short-exit test "$range_code" = 1
expect range-short "progress only 1/2"
check range-short-no-stale test ! -e "$work/range-short/0003.png"
range_code=0
bash "$macbook" "${range_args[@]}" --out "$work/range-full" "$rec" \
  >"$work/out.txt" 2>&1 || range_code=$?
check range-full-exit test "$range_code" = 0
expect range-full "2/2 (100%)"
check range-preserved test "$(cat "$range_job/out/frames/0001.png")" = stale
check range-merged test "$(cat "$range_job/out/frames/0003.png")" = frame
check range-pulled test -f "$work/range-full/0003.png"
check range-no-unrelated test ! -e "$work/range-full/0001.png"

if ((fails)); then
  echo "$fails failure(s)"
  exit 1
fi
echo "render-remote: all tests passed"
