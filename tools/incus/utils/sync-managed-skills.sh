#!/usr/bin/env bash
# Sync one or more host skill trees into a guest dir, then prune config-managed
# leftovers that were removed from those trees.
#
# Origin store: <dest>/.config-origin
#   One skill directory name per line. Names listed here were last pushed by
#   this helper. On the next sync, any listed name that is no longer present in
#   the host sources is deleted from the guest. Directories never listed
#   (created manually in the guest) are left alone.
#
# Optional keep list: <dest>/.config-origin-keep
#   Names that must never be pruned, even if they appear in .config-origin.
#
# First run (no .config-origin yet): every existing guest skill dir (has
# SKILL.md) is treated as previously managed, so orphaned copies from older
# additive pushes are removed. Put true guest-local skills outside this dest
# (Hermes profile / extra-skills) or add their names to .config-origin-keep.
#
# Usage:
#   VM_NAME=<instance> sync-managed-skills.sh <dest_inside_vm> <src_dir> [src_dir...]
#
# Only top-level directories that contain SKILL.md are managed. Loose files in
# the dest (e.g. OpenHands rule *.md) are never deleted.
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: VM_NAME=<instance> $0 <dest_inside_vm> <src_dir> [src_dir...]" >&2
  exit 2
fi

DEST_RAW="$1"
shift
SRCS=("$@")

VM_NAME="${VM_NAME:?VM_NAME must name the target Incus instance}"
DEST="/${DEST_RAW#/}"
ORIGIN_NAME=".config-origin"
KEEP_NAME=".config-origin-keep"
PUSH_FILES="${PUSH_FILES:-$(dirname "$0")/push-files.sh}"

list_skill_names_host() {
  local src name
  for src in "$@"; do
    [[ -d "$src" ]] || continue
    for path in "$src"/*/; do
      [[ -d "$path" ]] || continue
      [[ -f "${path}SKILL.md" ]] || continue
      name="$(basename "$path")"
      [[ "$name" == .* ]] && continue
      printf '%s\n' "$name"
    done
  done | LC_ALL=C sort -u
}

list_skill_names_guest() {
  # find -printf keeps this on one argv; avoid bash -lc profile noise.
  incus exec "$VM_NAME" -- find "$DEST" -mindepth 1 -maxdepth 1 -type d \
    -exec test -f {}/SKILL.md \; -printf '%f\n' | LC_ALL=C sort -u
}

read_guest_lines() {
  local file="$1"
  if ! incus exec "$VM_NAME" -- test -f "$DEST/$file"; then
    return 0
  fi
  incus exec "$VM_NAME" -- sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' \
    "$DEST/$file" | LC_ALL=C sort -u
}

write_guest_origin() {
  local names_file="$1"
  local tmp
  tmp="$(mktemp)"
  {
    echo "# Managed by config tools/incus/utils/sync-managed-skills.sh"
    echo "# Skill dirs listed here were pushed from the config repo. Removed"
    echo "# from sources → deleted on next sync. Guest-local dirs stay if"
    echo "# never listed (or listed in .config-origin-keep)."
    LC_ALL=C sort -u "$names_file"
  } >"$tmp"
  incus exec "$VM_NAME" -- mkdir -p "$DEST"
  incus file push "$tmp" "${VM_NAME}${DEST}/${ORIGIN_NAME}" \
    -p --mode 0644 --uid 0 --gid 0
  rm -f "$tmp"
}

expected_file="$(mktemp)"
prev_file="$(mktemp)"
keep_file="$(mktemp)"
remove_file="$(mktemp)"
trap 'rm -f "$expected_file" "$prev_file" "$keep_file" "$remove_file"' EXIT

list_skill_names_host "${SRCS[@]}" >"$expected_file"

incus exec "$VM_NAME" -- mkdir -p "$DEST"

for src in "${SRCS[@]}"; do
  VM_NAME="$VM_NAME" bash "$PUSH_FILES" "$src" "$DEST"
done

if incus exec "$VM_NAME" -- test -f "$DEST/$ORIGIN_NAME"; then
  read_guest_lines "$ORIGIN_NAME" >"$prev_file"
else
  echo "==> No ${ORIGIN_NAME} yet; treating existing guest skill dirs as managed"
  list_skill_names_guest >"$prev_file"
fi

read_guest_lines "$KEEP_NAME" >"$keep_file" || true

# Normalize before comm(1); locale/blank-line drift makes it abort the set.
for f in "$expected_file" "$prev_file" "$keep_file"; do
  grep -v '^$' "$f" 2>/dev/null | LC_ALL=C sort -u >"$f.norm" || true
  mv "$f.norm" "$f"
done

prev_count="$(grep -c . "$prev_file" || true)"
expected_count="$(grep -c . "$expected_file" || true)"
echo "==> Origin candidates: ${prev_count} managed, ${expected_count} expected from sources"

comm -23 "$prev_file" "$expected_file" >"$remove_file.tmp" || true
if [[ -s "$keep_file" ]]; then
  comm -23 "$remove_file.tmp" "$keep_file" >"$remove_file" || true
else
  mv "$remove_file.tmp" "$remove_file"
fi
rm -f "$remove_file.tmp"

removed=0
if [[ -s "$remove_file" ]]; then
  remove_count="$(grep -c . "$remove_file" || true)"
  echo "==> Pruning ${remove_count} config-managed skills removed from sources:"
  # Batch delete in one guest exec so a single failed test cannot abort the set.
  while IFS= read -r name || [[ -n "${name:-}" ]]; do
    [[ -n "$name" ]] || continue
    echo "    - $name"
  done <"$remove_file"
  incus file push "$remove_file" "${VM_NAME}/tmp/config-skills-prune.list" \
    -p --mode 0644 --uid 0 --gid 0
  removed="$(incus exec "$VM_NAME" -- bash -c "
    set -euo pipefail
    dest='$DEST'
    n=0
    while IFS= read -r name || [[ -n \"\${name:-}\" ]]; do
      [[ -n \"\$name\" ]] || continue
      d=\"\$dest/\$name\"
      if [[ -d \"\$d\" && -f \"\$d/SKILL.md\" ]]; then
        rm -rf \"\$d\"
        n=\$((n + 1))
      fi
    done < /tmp/config-skills-prune.list
    rm -f /tmp/config-skills-prune.list
    printf '%s' \"\$n\"
  ")"
fi

write_guest_origin "$expected_file"
echo "==> Managed skills origin updated (${expected_count} names; pruned ${removed})"
