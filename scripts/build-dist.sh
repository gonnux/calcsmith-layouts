#!/bin/sh
# usage: scripts/build-dist.sh <tools dir> <output dir>
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <tools dir> <output dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(CDPATH= cd -- "$1" && pwd)
out=$2
while [ "$out" != "/" ] && [ "${out%/}" != "$out" ]; do
    out=${out%/}
done
case "$out" in
    /*) ;;
    *) out="$PWD/$out" ;;
esac

sh "$root/scripts/check.sh" "$tools"

cd -- "$root"
mkdir -p -- "$(dirname -- "$out")"
tmp=$(mktemp -d "$out.tmp.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

mkdir -- "$tmp/layouts"
"$tools/calcsmith-index" layouts >"$tmp/index.json"
for f in layouts/*.json; do
    if [ -f "$f" ]; then
        cp -- "$f" "$tmp/layouts/"
    fi
done

mkdir -p -- "$out"
rm -rf -- "$out/layouts"
mv -- "$tmp/layouts" "$out/layouts"
mv -- "$tmp/index.json" "$out/index.json"
