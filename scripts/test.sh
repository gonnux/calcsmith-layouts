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
cp -R -- "$root/layouts" "$root/scripts" "$repo/"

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

no_tmp_sibling() {
    for p in "$1".tmp.*; do
        if [ -e "$p" ] || [ -L "$p" ]; then return 1; fi
    done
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
printf '{"format":1,"name":"  ","grid":{"columns":1,"rows":1},"buttons":[]}\n' >"$repo/layouts/blank-name.json"
expect "blank-name.json" 1 'blank-name.json: name is empty' -- check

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
    && no_tmp_sibling "$work/dist"; then
    echo "PASS  build-dist.sh writes index.json and copies layouts"
else
    echo "FAIL  build-dist.sh"
    sed 's/^/      /' "$work/out"
    failures=$((failures + 1))
fi

# 도구는 두 번 다 성공하고 index.json 을 만든 뒤 layouts/ 복사가 실패하게 해서, 이전 결과가 그대로 남는지 본다.
reset_layouts
stub="$work/stub-tools"
mkdir -p "$stub"
ln -sf -- "$tools/calcsmith-check" "$stub/calcsmith-check"
cat >"$stub/calcsmith-index" <<STUB
#!/bin/sh
n=\$(cat "$stub/count" 2>/dev/null || echo 0)
echo \$((n + 1)) >"$stub/count"
"$tools/calcsmith-index" "\$@" || exit
if [ "\$n" -ge 1 ]; then chmod 000 "$repo/layouts/vat-korea.json"; fi
STUB
chmod +x "$stub/calcsmith-index"
keep="$work/keep"
mkdir -p "$keep/layouts"
printf 'old index\n' >"$keep/index.json"
printf 'old layout\n' >"$keep/layouts/old.json"
expect "build-dist.sh fails when copying fails after index.json was written" 1 'vat-korea.json' -- \
    sh "$repo/scripts/build-dist.sh" "$stub" "$keep"
chmod 644 "$repo/layouts/vat-korea.json"
if [ "$(cat "$stub/count")" -eq 2 ] \
    && [ "$(cat "$keep/index.json")" = "old index" ] \
    && [ "$(cat "$keep/layouts/old.json")" = "old layout" ] \
    && [ "$(ls "$keep/layouts" | wc -l)" -eq 1 ] \
    && [ "$(ls "$keep" | wc -l)" -eq 2 ] \
    && no_tmp_sibling "$keep"; then
    echo "PASS  failed copy step leaves the existing output folder as it was"
else
    echo "FAIL  failed copy step changed the output folder or left a temporary folder"
    ls -R "$work"
    failures=$((failures + 1))
fi

reset_layouts
mkdir -p "$work/cwd"
ln -sfn -- "$tools" "$work/stub-tools-real"
rm -rf -- "$work/cwd/rel-out"
if (cd "$work/cwd" && sh "$repo/scripts/build-dist.sh" ../stub-tools-real rel-out >"$work/out" 2>&1) \
    && grep -q '"vat-korea"' "$work/cwd/rel-out/index.json" \
    && cmp -s -- "$root/layouts/vat-korea.json" "$work/cwd/rel-out/layouts/vat-korea.json" \
    && [ ! -e "$repo/rel-out" ] && [ "$(ls "$work/cwd" | wc -l)" -eq 1 ]; then
    echo "PASS  build-dist.sh resolves relative arguments against the current directory"
else
    echo "FAIL  build-dist.sh with relative arguments"
    sed 's/^/      /' "$work/out"
    failures=$((failures + 1))
fi

# 레포 루트나 / 를 출력 폴더로 받으면 layouts/ 를 지워 버리므로 시작 전에 거절해야 한다.
reset_layouts
layouts_id=$(ls -di "$repo/layouts")
# 거절이 빠진 스크립트가 / 에 쓰지 못하게, 검사가 언제나 실패하는 도구를 준다.
mkdir -p -- "$work/failing-tools"
for name in calcsmith-check calcsmith-index; do
    printf '#!/bin/sh\nexit 1\n' >"$work/failing-tools/$name"
    chmod +x -- "$work/failing-tools/$name"
done
for case_out in "" / . scripts/..; do
    expect "build-dist.sh refuses output '$case_out'" 2 'usage' -- \
        sh -c 'cd "$1" && sh scripts/build-dist.sh "$2" "$3"' _ "$repo" "$work/failing-tools" "$case_out"
    if [ "$(ls -di "$repo/layouts")" != "$layouts_id" ] \
        || ! cmp -s -- "$root/layouts/vat-korea.json" "$repo/layouts/vat-korea.json" \
        || [ -e "$repo/index.json" ]; then
        echo "FAIL  build-dist.sh with output '$case_out' touched the real layouts/"
        failures=$((failures + 1))
    fi
done

printf '{' >"$repo/layouts/broken.json"
rm -rf -- "$work/dist-bad"
expect "build-dist.sh refuses a bad layout" 1 'broken.json' -- sh "$repo/scripts/build-dist.sh" "$tools" "$work/dist-bad"
if [ -e "$work/dist-bad" ]; then
    echo "FAIL  build-dist.sh created the output folder although the check failed"
    failures=$((failures + 1))
fi

# fetch-tools.sh 는 로컬에 만든 레포의 tools 브랜치를 상대로 돌려 본다.
tools_repo="$work/tools-repo"
make_tools_branch() {
    rm -rf -- "$tools_repo"
    git init -q -b tools -- "$tools_repo"
    for name in "$@"; do
        printf '#!/bin/sh\necho %s\n' "$name" >"$tools_repo/$name"
        chmod +x -- "$tools_repo/$name"
    done
    git -C "$tools_repo" add -A
    git -C "$tools_repo" -c user.name=test -c user.email=test@example.invalid commit -q -m tools
}
fetch() {
    CALCSMITH_TOOLS_REPO="file://$tools_repo" sh "$repo/scripts/fetch-tools.sh" "$@"
}

make_tools_branch calcsmith-check calcsmith-index
rm -rf -- "$work/fetched"
expect "fetch-tools.sh fetches both tools" 0 -- fetch "$work/fetched"
if [ "$("$work/fetched/calcsmith-check" 2>/dev/null)" != "calcsmith-check" ] \
    || [ "$("$work/fetched/calcsmith-index" 2>/dev/null)" != "calcsmith-index" ] \
    || [ "$(ls "$work/fetched" | wc -l)" -ne 2 ]; then
    echo "FAIL  fetch-tools.sh did not leave exactly the two runnable tools"
    failures=$((failures + 1))
fi

make_tools_branch calcsmith-check
rm -rf -- "$work/fetched"
expect "fetch-tools.sh refuses a tools branch without calcsmith-index" 1 'no usable calcsmith-index' -- fetch "$work/fetched"
if [ -e "$work/fetched" ]; then
    echo "FAIL  fetch-tools.sh created the folder although a tool was missing"
    failures=$((failures + 1))
fi

make_tools_branch calcsmith-check calcsmith-index
: >"$tools_repo/calcsmith-index"
git -C "$tools_repo" -c user.name=test -c user.email=test@example.invalid commit -q -a -m empty
expect "fetch-tools.sh refuses an empty tool" 1 'no usable calcsmith-index' -- fetch "$work/fetched"

rm -rf -- "$tools_repo"
git init -q -b main -- "$tools_repo"
git -C "$tools_repo" -c user.name=test -c user.email=test@example.invalid commit -q --allow-empty -m none
expect "fetch-tools.sh reports a missing tools branch" 1 'download failed' -- fetch "$work/fetched"
if [ -e "$work/fetched" ] || ls "${TMPDIR:-/tmp}"/calcsmith-tools.* >/dev/null 2>&1; then
    echo "FAIL  fetch-tools.sh left a folder behind after a failed download"
    failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
    echo "$failures failure(s)" >&2
    exit 1
fi
echo "all passed"
