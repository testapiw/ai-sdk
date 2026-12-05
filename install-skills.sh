#!/bin/sh
# Copies the Claude skills of every ai-sdk module the current Go module requires
# into .claude/skills/ (run from the project's Go module root).
set -eu
dest="${1:-.claude/skills}"
mkdir -p "$dest"
n=0
for m in $(go list -m -f '{{.Path}}' all | grep '^github.com/testapiw/ai-sdk-'); do
  dir=$(go list -m -f '{{.Dir}}' "$m")
  [ -n "$dir" ] || { go mod download "$m"; dir=$(go list -m -f '{{.Dir}}' "$m"); }
  [ -d "$dir/skills" ] || continue
  for s in "$dir"/skills/*/; do
    rm -rf "$dest/$(basename "$s")"
    cp -r "$s" "$dest/"
    chmod -R u+w "$dest/$(basename "$s")"
    echo "skill $(basename "$s") ← $m"
    n=$((n + 1))
  done
done
[ "$n" -gt 0 ] || echo "no ai-sdk modules in go.mod: go get github.com/testapiw/ai-sdk-<name> first" >&2
