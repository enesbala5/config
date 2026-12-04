#!/usr/bin/env bash
# Sync one or more host skill trees into a guest directory, then prune
# config-managed skill dirs that were removed from those trees.
#
# Origin store: <dest>/.config-origin
#   One skill directory name per line. Names listed here were last pushed by
#   this helper. On the next sync, a listed name that is no longer in the host
#   sources is deleted. Directories never listed are left alone.
#
# Keep list: <dest>/.config-origin-keep
#   Names that must not be pruned, even when they appear in .config-origin.
#
# First run (no .config-origin yet): every existing guest skill dir (a
# directory that contains SKILL.md) is treated as previously managed, so copies
# left by older additive pushes are removed. Profile skills live outside this
# dest and are not scanned. A guest-local skill that shares this dest survives
# only if its name is in .config-origin-keep before that first run.
#
# Loose files in the dest (OpenHands rule *.md files) are never deleted.
#
# Usage:
#   VM_NAME=<instance> sync-managed-skills.sh <dest_inside_vm> <src_dir> [src_dir...]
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
NAME_RE='^[A-Za-z0-9._+-]+$'

list_skill_names_host() {
  local src path name
  for src in "$@"; do
    [[ -d "$src" ]] || continue
    for path in "$src"/*/; do
      [[ -d "$path" ]] || continue
      [[ -f "${path}SKILL.md" ]] || continue
      name="$(basename "$path")"
      [[ "$name" =~ $NAME_RE ]] || continue
      printf '%s\n' "$name"
    done
  done | LC_ALL=C sort -u
}

list_skill_names_guest() {
  local raw dir name
  raw="$(incus exec "$VM_NAME" -- find "$DEST" -mindepth 2 -maxdepth 2 -name SKILL.md -printf '%h\n')"
  [[ -n "$raw" ]] || return 0
  while IFS= read -r dir; do
    [[ -n "$dir" ]] || continue
    name="$(basename "$dir")"
    [[ "$name" =~ $NAME_RE ]] || continue
    printf '%s\n' "$name"
  done <<<"$raw" | LC_ALL=C sort -u
}

read_guest_lines() {
  local file="$1"
  if ! incus exec "$VM_NAME" -- test -f "$DEST/$file"; then
    return 0
  fi
  # Filter on the host. A guest sed address would be easy to get wrong, and
  # the origin files are short name lists.
  incus exec "$VM_NAME" -- cat "$DEST/$file" \
    | sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' \
    | LC_ALL=C sort -u
}

write_guest_origin() {
  local names_file="$1"
  local tmp
  tmp="$(mktemp)"
  {
    echo "# Managed by config tools/incus/utils/sync-managed-skills.sh"
    echo "# Skill dirs listed here were pushed from the config repo."
    echo "# Removed from sources → deleted on the next sync."
    echo "# Never-listed dirs stay. Names in .config-origin-keep stay."
    if [[ -s "$names_file" ]]; then
      LC_ALL=C sort -u "$names_file"
    fi
  } >"$tmp"
  incus file push "$tmp" "${VM_NAME}${DEST}/${ORIGIN_NAME}" \
    -p --mode 0644 --uid 0 --gid 0
  rm -f "$tmp"
}

require_safe_name() {
  local name="$1"
  if [[ ! "$name" =~ $NAME_RE ]]; then
    echo "Error: refusing to prune unsafe skill name: ${name}" >&2
    exit 1
  fi
}

found=0
for src in "${SRCS[@]}"; do
  if [[ -d "$src" ]]; then
    found=1
  fi
done
if [[ "$found" -eq 0 ]]; then
  echo "Error: none of the skill source directories exist; not pruning the guest." >&2
  printf '  %s\n' "${SRCS[@]}" >&2
  exit 1
fi

expected_file="$(mktemp)"
prev_file="$(mktemp)"
keep_file="$(mktemp)"
remove_file="$(mktemp)"
trap 'rm -f "$expected_file" "$prev_file" "$keep_file" "$remove_file"' EXIT

list_skill_names_host "${SRCS[@]}" >"$expected_file"
incus exec "$VM_NAME" -- mkdir -p "$DEST"

# Read the origin before push-files. A source tree must not be able to
# overwrite the guest store before this sync decides what is managed.
if incus exec "$VM_NAME" -- test -f "$DEST/$ORIGIN_NAME"; then
  read_guest_lines "$ORIGIN_NAME" >"$prev_file"
else
  echo "==> No ${DEST}/${ORIGIN_NAME} yet."
  echo "    Existing guest skill dirs in this folder are treated as config-managed."
  echo "    Put guest-local names in ${DEST}/${KEEP_NAME} to keep them."
  list_skill_names_guest >"$prev_file"
fi
  read_guest_lines "$KEEP_NAME" >"$keep_file"

for src in "${SRCS[@]}"; do
  VM_NAME="$VM_NAME" bash "$PUSH_FILES" "$src" "$DEST"
done

for f in "$expected_file" "$prev_file" "$keep_file"; do
  grep -v '^$' "$f" 2>/dev/null | LC_ALL=C sort -u >"$f.norm" || true
  mv "$f.norm" "$f"
done

prev_count="$(grep -c . "$prev_file" || true)"
expected_count="$(grep -c . "$expected_file" || true)"
echo "==> Skill origin: ${prev_count} previously managed, ${expected_count} in sources"

comm -23 "$prev_file" "$expected_file" >"$remove_file.raw" || true
if [[ -s "$keep_file" ]]; then
  comm -23 "$remove_file.raw" "$keep_file" >"$remove_file" || true
else
  mv "$remove_file.raw" "$remove_file"
fi
rm -f "$remove_file.raw"

removed=0
if [[ -s "$remove_file" ]]; then
  echo "==> Pruning config-managed skills removed from sources:"
  while IFS= read -r name || [[ -n "${name:-}" ]]; do
    [[ -n "$name" ]] || continue
    require_safe_name "$name"
    echo "    - $name"
    if incus exec "$VM_NAME" -- test -f "$DEST/$name/SKILL.md"; then
      incus exec "$VM_NAME" -- rm -rf -- "$DEST/$name"
      removed=$((removed + 1))
    fi
  done <"$remove_file"
fi

write_guest_origin "$expected_file"
echo "==> Skill origin updated (${expected_count} names; pruned ${removed})"
