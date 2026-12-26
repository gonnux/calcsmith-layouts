#!/bin/sh
# usage: scripts/build-dist.sh <tools dir> <output dir>
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <tools dir> <output dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(CDPATH= cd -- "$1" && pwd)

sh "$root/scripts/check.sh" "$tools"

cd -- "$root"
mkdir -p -- "$2"
out=$(CDPATH= cd -- "$2" && pwd)
tmp="$out/index.json.tmp"
trap 'rm -f -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

"$tools/calcsmith-index" layouts >"$tmp"
mkdir -p -- "$out/layouts"
rm -f -- "$out"/layouts/*.json
for f in layouts/*.json; do
    if [ -f "$f" ]; then
        cp -- "$f" "$out/layouts/"
    fi
done
mv -- "$tmp" "$out/index.json"
