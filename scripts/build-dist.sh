#!/bin/sh
# usage: scripts/build-dist.sh <tools dir> <output dir>
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <tools dir> <output dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(CDPATH= cd -- "$1" && pwd)
mkdir -p -- "$2"
out=$(CDPATH= cd -- "$2" && pwd)

sh "$root/scripts/check.sh" "$tools"

cd -- "$root"
mkdir -p -- "$out/layouts"
rm -f -- "$out/index.json" "$out"/layouts/*.json

"$tools/calcsmith-index" layouts >"$out/index.json.tmp"
mv -- "$out/index.json.tmp" "$out/index.json"

for f in layouts/*.json; do
    if [ -f "$f" ]; then
        cp -- "$f" "$out/layouts/"
    fi
done
