# Contributing a layout

## Steps

1. In the Calcsmith app, open the ⋮ menu → Layouts, open the menu of your layout and choose Share.
   The app saves a `.json` file and opens this page in the browser.
2. Rename the file to `<id>.json`, for example `vat-korea.json`.
3. Add it to the `layouts/` folder of this repository and open a pull request.
   Changing a layout that is already here is welcome too.

The id is the file name without `.json`. It must match `^[a-z0-9]+(-[a-z0-9]+)*$` and be at most 64 characters:
lowercase letters and digits, with single hyphens between them. `Bad_Name.json` and `-x.json` are rejected.

## Rules

- A file is at most 1 MiB (1,048,576 bytes).
- `layouts/` holds only `<id>.json` files. No sub-folders, no other file types.
- A pull request only touches files under `layouts/`.
  Do not edit `index.json` or the `dist` branch: a workflow generates them after your pull request is merged.
- By opening the pull request you agree that your file is published under the MIT license of this repository.

## What the automatic check looks at

The check runs `calcsmith-index` and `calcsmith-check`, which are built from the same parsing code the app uses.
It fails when:

- the folder has anything that is not a regular file named `<id>.json`, or a file over the size limit
- a file is not valid JSON, or does not follow the layout format (`format`, `name`, `grid`, `buttons` and the fields of each button)
- the name is empty or only spaces
- the grid has more than 30 columns or more than 30 rows
- two buttons overlap, or a button does not fit in the grid
- a Lua script has a syntax error

The check does not run your scripts.
To run it yourself: `sh scripts/fetch-tools.sh tools && sh scripts/check.sh tools`.
The tools that `fetch-tools.sh` downloads are x86_64 Linux binaries, so this does not work on macOS or Windows.
There you can rely on the check that runs on your pull request.

## Scripts and safety

Scripts run in a sandbox inside the app: no file access, no network access, and limits on time and memory.
Even so, a maintainer reads every script before merging. A pull request with a script that is hard to read, or that does something other than what the layout says, will not be merged.

## Before you open the pull request

Try the layout in the app and fill in the checklist in the pull request template.

---

## 한국어 요약

1. 앱에서 ⋮ 메뉴 → 설정 목록으로 가서 공유할 설정의 메뉴를 열고 공유를 누릅니다. 앱이 `.json` 파일을 저장하고 이 문서를 브라우저에서 엽니다.
2. 파일 이름을 `<id>.json` 으로 바꿉니다. 예: `vat-korea.json`.
3. 이 레포의 `layouts/` 폴더에 넣고 풀 리퀘스트를 올립니다. 이미 있는 파일을 고치는 풀 리퀘스트도 받습니다.

규칙은 다음과 같습니다.

- id 는 소문자와 숫자로 이루어지고, 단어 사이에 하이픈이 하나씩 들어갈 수 있습니다. 64글자 이하여야 합니다. 정규식은 `^[a-z0-9]+(-[a-z0-9]+)*$` 입니다.
- 파일 하나는 1MiB(1,048,576바이트) 이하여야 합니다.
- `layouts/` 에는 `<id>.json` 파일만 둡니다. 하위 폴더나 다른 종류의 파일은 안 됩니다.
- 풀 리퀘스트는 `layouts/` 아래 파일만 건드립니다. `index.json` 과 `dist` 브랜치는 머지된 뒤 워크플로가 만들기 때문에 직접 고치지 않습니다.
- 풀 리퀘스트를 올리면 파일에 이 레포의 MIT 라이선스가 적용되는 것에 동의한 것으로 봅니다.

자동 검사는 다음을 봅니다. 스크립트를 실행하지는 않습니다.

- JSON 형식과 설정 형식
- 이름이 비어 있거나 공백뿐인지
- 격자가 가로 30칸, 세로 30칸을 넘는지
- 버튼이 서로 겹치거나 격자 밖으로 나가는지
- Lua 스크립트 문법 오류

직접 돌려 보려면 `sh scripts/fetch-tools.sh tools && sh scripts/check.sh tools` 를 실행합니다. `fetch-tools.sh` 가 받는 도구는 x86_64 리눅스용이라 macOS 나 Windows 에서는 실행되지 않습니다. 이때는 풀 리퀘스트를 올리면 실행되는 자동 검사 결과를 보면 됩니다.

스크립트는 앱 안에서 파일과 네트워크를 쓸 수 없고 시간과 메모리 제한이 있는 환경에서 실행됩니다. 그래도 관리자가 모든 스크립트를 읽어 본 뒤에 머지합니다.
