#!/bin/sh
# usage: scripts/test.sh <tools dir>
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 <tools dir>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(CDPATH= cd -- "$1" && pwd)

work=$(mktemp -d)
cleanup() {
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
repo="$work/repo"
mkdir -p "$repo"
cp -R -- "$root/layouts" "$root/scripts" "$root/tools.version" "$repo/"

failures=0

reset_layouts() {
    rm -rf -- "$repo/layouts"
    mkdir -p "$repo/layouts"
    cp -- "$root/layouts/vat-korea.json" "$repo/layouts/"
}

# expect <description> <exit code> [message...] -- <command...>
# 출력에 각 message 가 모두 들어 있어야 통과한다.
expect() {
    desc=$1
    want=$2
    shift 2
    msgs=$work/msgs
    : >"$msgs"
    while [ "$1" != "--" ]; do
        printf '%s\n' "$1" >>"$msgs"
        shift
    done
    shift
    got=0
    "$@" >"$work/out" 2>&1 || got=$?
    missing=
    while IFS= read -r m; do
        grep -qF -- "$m" "$work/out" || missing="$missing '$m'"
    done <"$msgs"
    if [ "$got" -eq "$want" ] && [ -z "$missing" ]; then
        echo "PASS  $desc (exit $got)"
    else
        echo "FAIL  $desc: expected exit $want, got $got${missing:+, missing$missing}"
        sed 's/^/      /' "$work/out"
        failures=$((failures + 1))
    fi
}

check() {
    sh "$repo/scripts/check.sh" "$tools"
}

layout() {
    printf '{"format":1,"name":"t","grid":{"columns":2,"rows":2},%s"buttons":[%s]}\n' "$1" "$2"
}

btn() {
    printf '{"row":%s,"column":%s,"width":1,"height":1,"label":"%s","type":"insert","text":"%s"}' "$1" "$2" "$3" "$3"
}

NAME_RULE='file name is not a valid <id>.json'

reset_layouts
expect "nothing added" 0 -- check

rm -f -- "$repo"/layouts/*.json
expect "empty layouts directory" 0 -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/another-one.json"
expect "second valid layout" 0 'another-one.json: ok' -- check

reset_layouts
layout '' "$(btn 0 0 a),$(btn 0 1 b)" >"$repo/layouts/synthetic.json"
expect "synthetic layout from the helper is valid" 0 'synthetic.json: ok' -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/Bad_Name.json"
expect "Bad_Name.json" 1 'Bad_Name.json' "$NAME_RULE" -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/-x.json"
expect "-x.json" 1 '-x.json' "$NAME_RULE" -- check

reset_layouts
printf '{' >"$repo/layouts/broken.json"
expect "broken.json" 1 'broken.json' 'not a valid layout' -- check

reset_layouts
layout '' "$(btn 0 0 a),$(btn 0 0 b)" >"$repo/layouts/overlap.json"
expect "overlap.json" 1 'overlap.json: buttons[1]: overlaps buttons[0]' -- check

reset_layouts
layout '"script":"function (",' "$(btn 0 0 a)" >"$repo/layouts/lua-syntax.json"
expect "lua-syntax.json" 1 'lua-syntax.json: script: script:1:' -- check

reset_layouts
mkdir "$repo/layouts/sub"
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/sub/a.json"
expect "sub/a.json" 1 'sub: ' "$NAME_RULE" -- check

reset_layouts
expect "no argument" 2 'usage' -- sh "$repo/scripts/check.sh"

reset_layouts
layout '"script":"function (",' "$(btn 0 0 a)" >"$repo/layouts/lua-syntax.json"
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/Bad_Name.json"
expect "check.sh runs calcsmith-check even if calcsmith-index fails" 1 \
    'lua-syntax.json: script: script:1:' 'Bad_Name.json' "$NAME_RULE" -- check

reset_layouts
rm -rf -- "$work/dist"
if sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist" >"$work/out" 2>&1 \
    && grep -q '"vat-korea"' "$work/dist/index.json" \
    && cmp -s -- "$root/layouts/vat-korea.json" "$work/dist/layouts/vat-korea.json" \
    && [ ! -e "$work/dist/index.json.tmp" ]; then
    echo "PASS  build-dist.sh writes index.json and copies layouts"
else
    echo "FAIL  build-dist.sh"
    sed 's/^/      /' "$work/out"
    failures=$((failures + 1))
fi

printf '{' >"$repo/layouts/broken.json"
rm -rf -- "$work/dist-bad"
expect "build-dist.sh refuses a bad layout" 1 'broken.json' -- sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist-bad"
if [ -e "$work/dist-bad" ]; then
    echo "FAIL  build-dist.sh created the output folder although the check failed"
    failures=$((failures + 1))
fi

# 이전에 만든 결과가 있으면 검사가 실패해도 그대로 남아야 한다.
rm -f -- "$repo/layouts/broken.json"
sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist-keep" >/dev/null 2>&1
cp -- "$work/dist-keep/index.json" "$work/index.before"
printf '{' >"$repo/layouts/broken.json"
sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist-keep" >/dev/null 2>&1 || true
if cmp -s -- "$work/index.before" "$work/dist-keep/index.json" && [ ! -e "$work/dist-keep/index.json.tmp" ]; then
    echo "PASS  failed build-dist.sh keeps the previous index.json"
else
    echo "FAIL  failed build-dist.sh changed the previous output"
    failures=$((failures + 1))
fi

VERSION_MSG='tools.version must look like tools-1'
for bad in "" "tools-" "tools-1x" "v1" "tools-1
tools-2"; do
    printf '%s\n' "$bad" >"$repo/tools.version"
    expect "fetch-tools.sh rejects tools.version '$bad'" 1 "$VERSION_MSG" -- sh "$repo/scripts/fetch-tools.sh" "$work/fetched"
done
if [ -e "$work/fetched" ]; then
    echo "FAIL  fetch-tools.sh created the folder before validating tools.version"
    failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
    echo "$failures failure(s)" >&2
    exit 1
fi
echo "all passed"
