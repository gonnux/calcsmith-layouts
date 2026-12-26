#!/bin/sh
# usage: scripts/build-dist.sh <tools dir> <output dir>
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <tools dir> <output dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
tools=$(CDPATH= cd -- "$1" && pwd)

# 있는 폴더는 심볼릭 링크를 풀고, 아직 없는 폴더는 mkdir -p 로 만들어질 그대로 이어 붙인다.
# 그래야 x/.. 나 링크/.. 처럼 써도 나중에 지울 폴더와 같은 경로가 나온다.
resolve() {
    case "$1" in
        /*) cur= ;;
        *) cur=$(pwd -P) ;;
    esac
    rest=$1
    while [ -n "$rest" ]; do
        part=${rest%%/*}
        if [ "$part" = "$rest" ]; then rest=; else rest=${rest#*/}; fi
        case "$part" in
            '' | .) continue ;;
            ..)
                if [ -d "$cur/.." ]; then
                    cur=$(CDPATH= cd -- "$cur/.." && pwd -P)
                else
                    cur=${cur%/*}
                fi
                ;;
            *)
                cur="$cur/$part"
                if [ -d "$cur" ]; then
                    cur=$(CDPATH= cd -- "$cur" && pwd -P)
                fi
                ;;
        esac
        if [ "$cur" = / ]; then cur=; fi
    done
    printf '%s\n' "${cur:-/}"
}

out=$(resolve "$2")
if [ -z "$2" ] || [ "$out" = / ] || [ "$out" = "$root" ]; then
    echo "usage: $0 <tools dir> <output dir>" >&2
    echo "the output dir must not be empty, / or the repository root" >&2
    exit 2
fi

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
