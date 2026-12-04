---
name: branch
description: 새 작업을 위한 git 브랜치를 만들 때 쓴다. 브랜치 이름 규칙을 적용하고 main에서 최신 상태로 분기한다.
---

# 브랜치 만들기

## 이름 규칙
`<type>/<짧은-설명>` — 영문 소문자, 단어는 `-`로 연결, 4단어 이내.
- type: `feat` `fix` `refactor` `style` `docs` `test` `chore`
- 웹/앱 한쪽만 다루면 설명 앞에 붙인다: `feat/web-signup-timer`, `fix/app-login-return`
- 이슈가 있으면 끝에 번호: `fix/web-double-submit-12`

## 절차
1. `git status`로 커밋 안 된 변경이 있는지 본다. 있으면 그 변경을 어떻게 할지(커밋/stash/그대로 가져가기) 사용자에게 묻는다.
2. 기본 브랜치 최신화: `git switch main && git pull --ff-only` (원격이 없으면 pull 생략)
3. `git switch -c <브랜치명>`
4. 만든 브랜치 이름을 보고한다.

브랜치 삭제, 강제 리셋은 사용자 승인 없이 하지 않는다.
