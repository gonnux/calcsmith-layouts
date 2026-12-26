#!/bin/sh
# usage: scripts/check.sh <tools dir>
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 <tools dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(CDPATH= cd -- "$1" && pwd)
cd -- "$root"

status=0

"$tools/calcsmith-index" layouts >/dev/null || status=1

# 각 파일 경로가 layouts/ 로 시작하므로 이름이 -x.json 이어도 옵션으로 읽히지 않는다.
set --
for f in layouts/*.json; do
    if [ -e "$f" ] || [ -L "$f" ]; then
        set -- "$@" "$f"
    fi
done
if [ "$#" -gt 0 ]; then
    "$tools/calcsmith-check" "$@" || status=1
fi

exit "$status"
