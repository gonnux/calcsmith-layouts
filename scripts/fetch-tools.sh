#!/bin/sh
# usage: scripts/fetch-tools.sh <tools dir>
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 <tools dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

version=$(cat -- "$root/tools.version") || {
    echo "cannot read tools.version" >&2
    exit 1
}
case "$version" in
    tools-[0-9]*) ;;
    *)
        echo "tools.version must look like tools-1, got: '$version'" >&2
        exit 1
        ;;
esac
case "${version#tools-}" in
    *[!0-9]*)
        echo "tools.version must look like tools-1, got: '$version'" >&2
        exit 1
        ;;
esac

mkdir -p -- "$1"
dir=$(CDPATH= cd -- "$1" && pwd)
base="https://github.com/gonnux/calcsmith-layouts/releases/download/$version"
trap 'rm -f -- "$dir/calcsmith-check.part" "$dir/calcsmith-index.part"' EXIT
trap 'exit 1' HUP INT TERM

for name in calcsmith-check calcsmith-index; do
    if ! curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' \
        --output "$dir/$name.part" "$base/$name"; then
        echo "download failed: $base/$name" >&2
        exit 1
    fi
    if [ ! -s "$dir/$name.part" ]; then
        echo "downloaded file is empty: $base/$name" >&2
        exit 1
    fi
    chmod +x -- "$dir/$name.part"
done
for name in calcsmith-check calcsmith-index; do
    mv -- "$dir/$name.part" "$dir/$name"
done
