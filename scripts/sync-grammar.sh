#!/bin/sh
# Copy the grammar and the queries from a checkout of soomtong/cyber.
# Usage: scripts/sync-grammar.sh ~/path/to/cyber
set -eu

src="${1:?usage: sync-grammar.sh <path to the cyber checkout>}/exts/tree-sitter"
dst="$(cd "$(dirname "$0")/.." && pwd)"

if [ -n "$(git -C "$src" status --porcelain -- .)" ]; then
  echo "exts/tree-sitter has uncommitted changes, grammar/SOURCE would name the wrong commit" >&2
  exit 1
fi

cp "$src/grammar.js" "$src/tree-sitter.json" "$src/LICENSE" "$dst/grammar/"
cp "$src/src/scanner.c" "$dst/grammar/src/"
for q in highlights indents locals; do
  cp "$src/queries/$q.scm" "$dst/queries/cyber/"
done

commit="$(git -C "$src" log -1 --format=%H -- .)"
version="$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$src/tree-sitter.json")"
printf 'repository https://github.com/soomtong/cyber\npath exts/tree-sitter\ncommit %s\nversion %s\n' \
  "$commit" "$version" > "$dst/grammar/SOURCE"
cat "$dst/grammar/SOURCE"
