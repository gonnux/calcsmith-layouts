#!/bin/sh
# usage: scripts/fetch-tools.sh <tools dir>
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 <tools dir>" >&2
    exit 2
fi
# CALCSMITH_TOOLS_REPO 는 scripts/test.sh 가 로컬 레포로 바꿔 넣을 때만 쓴다.
repo=${CALCSMITH_TOOLS_REPO:-https://github.com/gonnux/calcsmith-layouts.git}

case "$1" in
    /*) dir=$1 ;;
    *) dir=$PWD/$1 ;;
esac
tmp=$(mktemp -d "${TMPDIR:-/tmp}/calcsmith-tools.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

if ! git clone --quiet --depth 1 --single-branch --branch tools -- "$repo" "$tmp/clone"; then
    echo "download failed: branch tools of $repo" >&2
    exit 1
fi
for name in calcsmith-check calcsmith-index; do
    if [ ! -f "$tmp/clone/$name" ] || [ -L "$tmp/clone/$name" ] || [ ! -s "$tmp/clone/$name" ]; then
        echo "branch tools of $repo has no usable $name" >&2
        exit 1
    fi
done

mkdir -p -- "$dir"
for name in calcsmith-check calcsmith-index; do
    cp -- "$tmp/clone/$name" "$dir/$name.part"
    chmod +x -- "$dir/$name.part"
done
for name in calcsmith-check calcsmith-index; do
    mv -- "$dir/$name.part" "$dir/$name"
done
