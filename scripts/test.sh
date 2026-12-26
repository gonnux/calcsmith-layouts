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
trap 'rm -rf -- "$work"' EXIT HUP INT TERM
repo="$work/repo"
mkdir -p "$repo"
cp -R -- "$root/layouts" "$root/scripts" "$root/tools.version" "$repo/"

failures=0

reset_layouts() {
    rm -rf -- "$repo/layouts"
    mkdir -p "$repo/layouts"
    cp -- "$root/layouts/vat-korea.json" "$repo/layouts/"
}

# expect <description> <expected exit code> -- <command...>
expect() {
    desc=$1
    want=$2
    shift 3
    got=0
    "$@" >"$work/out" 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then
        echo "PASS  $desc (exit $got)"
    else
        echo "FAIL  $desc: expected exit $want, got $got"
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

reset_layouts
expect "nothing added" 0 -- check

rm -f -- "$repo"/layouts/*.json
expect "empty layouts directory" 0 -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/another-one.json"
expect "second valid layout" 0 -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/Bad_Name.json"
expect "Bad_Name.json" 1 -- check

reset_layouts
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/-x.json"
expect "-x.json" 1 -- check

reset_layouts
printf '{' >"$repo/layouts/broken.json"
expect "broken.json" 1 -- check

reset_layouts
layout '' "$(btn 0 0 a),$(btn 0 0 b)" >"$repo/layouts/overlap.json"
expect "overlap.json" 1 -- check

reset_layouts
layout '"script":"function (",' "$(btn 0 0 a)" >"$repo/layouts/lua-syntax.json"
expect "lua-syntax.json" 1 -- check

reset_layouts
mkdir "$repo/layouts/sub"
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/sub/a.json"
expect "sub/a.json" 1 -- check

reset_layouts
expect "no argument" 2 -- sh "$repo/scripts/check.sh"

reset_layouts
printf '{' >"$repo/layouts/broken.json"
expect "broken.json is reported together with a bad name" 1 -- check
cp -- "$root/layouts/vat-korea.json" "$repo/layouts/Bad_Name.json"
sh "$repo/scripts/check.sh" "$tools" >"$work/out" 2>&1 || true
if grep -q 'broken.json' "$work/out" && grep -q 'Bad_Name' "$work/out"; then
    echo "PASS  check.sh runs both tools even if the first fails"
else
    echo "FAIL  check.sh stopped after the first failing tool"
    sed 's/^/      /' "$work/out"
    failures=$((failures + 1))
fi

reset_layouts
rm -rf -- "$work/dist"
if sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist" >"$work/out" 2>&1 \
    && grep -q '"vat-korea"' "$work/dist/index.json" \
    && cmp -s -- "$root/layouts/vat-korea.json" "$work/dist/layouts/vat-korea.json"; then
    echo "PASS  build-dist.sh writes index.json and copies layouts"
else
    echo "FAIL  build-dist.sh"
    sed 's/^/      /' "$work/out"
    failures=$((failures + 1))
fi

printf '{' >"$repo/layouts/broken.json"
rm -rf -- "$work/dist-bad"
expect "build-dist.sh refuses a bad layout" 1 -- sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist-bad"
if [ -e "$work/dist-bad/index.json" ]; then
    echo "FAIL  build-dist.sh left index.json behind after a failed check"
    failures=$((failures + 1))
fi

for bad in "" "tools-" "tools-1x" "v1" "tools-1
tools-2"; do
    printf '%s\n' "$bad" >"$repo/tools.version"
    expect "fetch-tools.sh rejects tools.version '$bad'" 1 -- sh "$repo/scripts/fetch-tools.sh" "$work/fetched"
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
