---
name: commit
description: 변경 사항을 git 커밋할 때 쓴다. 변경을 논리적 작업 단위로 나눠 여러 커밋으로 만들고, 커밋 전 빌드·분석을 확인한다.
---

# 커밋 (논리적 작업 단위)

## 원칙
- **커밋 하나 = 되돌려도 의미가 통하는 작업 하나.** 예: "API 클라이언트 재시도", "상세 화면 회차 선택", "README 실행 방법".
- 웹(`web/`)과 앱(`app/`) 변경은 다른 커밋으로 둔다.
- 기능 변경과 포맷팅/리네임을 섞지 않는다.
- 각 커밋 시점에 빌드가 깨지지 않게 순서를 정한다(타입·API → 화면 순).

## 메시지 형식
```
<type>(<scope>): <한국어 요약, 50자 이내>

<필요하면 본문: 왜 바꿨는지, 무엇이 달라지는지>
```
- type: `feat` `fix` `refactor` `style` `docs` `test` `chore` / scope: `web` `app` `docs` `repo`
- AI 도구 서명(`Co-Authored-By`, "Generated with ...")을 넣지 않는다.

## 절차
1. `git status`, `git diff --stat`으로 전체 변경을 본다.
2. 변경을 논리 단위로 묶은 **커밋 계획**을 보여 준다:
   ```
   1. feat(web): API 클라이언트와 인증 상태 — web/src/api/*, web/src/auth/*
   2. feat(web): 메인·상세 화면 — web/src/pages/MainPage.tsx, ...
   ```
   커밋이 3개 이상이거나 묶는 방식이 애매하면 승인받는다.
3. 커밋 전 검사 (해당 폴더를 건드린 경우만):
   - 웹: `cd web && npm run build && npx oxlint`
   - 앱: `cd app && flutter analyze`
   실패하면 커밋하지 않고 보고한다.
4. 단위별로 `git add <경로>`(필요하면 파일 단위) → `git commit`. `git add -A`로 한 번에 넣지 않는다.
5. 비밀값(.env, 키, 토큰), 빌드 산출물(`dist/`, `build/`, APK)이 스테이징되지 않았는지 확인한다.
6. 만든 커밋 목록(해시 + 메시지)을 보고한다. push는 하지 않는다(별도 승인).
