#!/usr/bin/env bash
# A small shell script, enough of the language to colour.
set -euo pipefail

readonly LIMIT=3
target="${1:-build}"

log() {
  printf '%s: %s\n' "$(date +%H:%M:%S)" "$1" >&2
}

if [[ ! -d "$target" ]]; then
  log "no $target directory"
  exit 1
fi

for file in "$target"/*.txt; do
  [[ -e "$file" ]] || continue
  log "counting words in $(basename "$file")"
done | tail -n "$LIMIT"
