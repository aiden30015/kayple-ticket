---
name: pr
description: Pull Request를 만들 때 쓴다. 변경 크기와 목적을 보고 너무 무거우면 여러 PR로 나누고, 정해진 본문 템플릿으로 gh CLI로 생성한다.
---

# PR 만들기

## 1. 크기 판단 (나눌지 결정)
`git diff --stat main...HEAD`로 확인한다. lock 파일, 생성 파일(`pubspec.lock`, `package-lock.json`, `*.g.dart`)은 줄 수에서 뺀다.

다음 중 하나라도 해당하면 **나눈다**:
- 변경 400줄 초과
- 목적이 둘 이상 (예: 기능 추가 + 리팩터링)
- 웹과 앱이 함께 바뀜
- 리뷰어가 한 번에 이해하기 어려운 흐름 (공통 로직 + 화면)

나누는 방법: 의존 순서대로 쌓는다(stacked).
```
PR 1: feat(web): API 클라이언트·인증         base: main
PR 2: feat(web): 화면 (PR 1 위에)            base: PR 1 브랜치
```
분할 계획(PR별 제목, 포함 커밋, base)을 보여 주고 **승인받은 뒤** 브랜치를 나눈다.

## 2. 제목
`<type>(<scope>): <한국어 요약>` — 커밋 규칙과 같다.

## 3. 본문 템플릿
```
## 목적
<왜 필요한지, 관련 이슈: closes #N>

## 변경 내용
- ...

## 확인 방법
- [ ] 웹: npm run build / 눌러 본 흐름
- [ ] 앱: flutter analyze / 기기에서 눌러 본 흐름

## 리뷰 포인트
<특히 봐 줬으면 하는 부분, 결정이 필요한 부분>
```
AI 도구 서명을 넣지 않는다.

## 4. 절차
1. 커밋이 정리돼 있는지 확인한다(안 돼 있으면 `commit` 스킬).
2. 제목·본문 초안과 (필요하면) 분할 계획을 보여 주고 승인받는다.
3. 승인 후 `git push -u origin <브랜치>` → `gh pr create --title ... --body-file <임시파일> --base <base>`
4. PR URL을 보고한다. 머지는 하지 않는다.
