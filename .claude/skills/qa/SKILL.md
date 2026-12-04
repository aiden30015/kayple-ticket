---
name: qa
description: 웹(web/) 또는 앱(app/) 변경을 실제로 실행해 검증할 때 쓴다. 웹은 Chrome에서, 앱은 Android 에뮬레이터에서 핵심 흐름을 눌러 보고, 확인한 것과 못 한 것을 구분해 보고한다.
---

# QA (실제 실행 검증)

## 0. 범위 정하기
- 바뀐 파일을 보고 영향을 받는 흐름만 고른다. 전체 회귀가 필요하면(공통 API·인증·라우트 변경) 아래 핵심 흐름 전체를 돈다.
- 실서버(`https://ticket.recruit.kayple.com`)는 IP당 초당 20건 제한이 있다. 요청을 아껴 쓴다.
- 테스트 계정: 아이디 `qa` + 웹/앱 구분 + 난수(예: `qaweb4821`), 비밀번호 `test1234a`, 연락처 `010` + 난수 8자리, 인증번호 `000000`.

## 1. 정적 검사 (먼저)
- 웹: `cd web && npm run build && npx oxlint`
- 앱: `cd app && flutter analyze` (필요하면 `flutter test`)

## 2. 핵심 흐름 체크리스트
1. 메인: 인기 티켓·전체 목록 표시, 카테고리 전환 시 목록 초기화, 더보기/스크롤로 다음 쪽, 포스터 없는 티켓 대체 이미지
2. 상세: KST 시각, 회차 선택, 매수 범위(1 ~ min(maxPerOrder, remaining)), 총액 = 회차 가격 × 매수
3. 상태: SOLD_OUT, COMING_SOON(오픈 시각 KST) 티켓에서 예약 버튼 비활성
4. **비로그인 예약 → 로그인 → 회원가입(인증) → 보던 상세로 복귀, 회차·매수 유지** → 예약
5. 예약 완료 화면 → 내 예약 목록에 표시
6. 로그아웃 후 헤더/앱바 상태 변경, 내 예약 접근 시 로그인 요구
7. 버튼 연타 시 요청 1건만 나가는지

## 3. 웹: Chrome
- `npx vite --port 5179`를 백그라운드로 띄운다.
- claude-in-chrome 도구를 한 번의 ToolSearch로 불러오고, **새 탭**에서 모바일 폭으로 진행한다. alert/confirm을 띄우는 동작은 피한다.
- 실패·지연 재현이 필요하면 `javascript_tool`로 `window.fetch`를 감싸 503/네트워크 오류를 주입한다(이 경우 "주입으로 확인"이라고 보고).
- 끝나면 dev 서버를 끄고 탭을 닫는다.

## 4. 앱: Android 에뮬레이터
- 에뮬레이터: `C:\Users\user\AppData\Local\Android\Sdk\emulator\emulator.exe -avd Pixel_10 -no-boot-anim` (백그라운드). `adb shell getprop sys.boot_completed`가 1이 될 때까지 짧게 확인한다.
- 설치: `flutter build apk --release` 후 `adb install -r app/build/app/outputs/flutter-apk/app-release.apk`, 패키지 `com.kayple.ticket_app`
- 조작: `adb shell uiautomator dump` + `adb pull`로 요소 좌표 확인 → `adb shell input tap/text`. 한글 입력은 불안정하므로 영문 값을 쓴다.
- 화면 확인: `adb exec-out screencap -p > <스크래치폴더>/appqa/NN_name.png` 후 Read로 본다.

## 5. 보고
work-report 형식으로, 검증 칸을 다음 셋으로 나눈다.
- **직접 실행해 확인**: 실제로 클릭/탭한 흐름과 결과(스크린샷 경로)
- **주입/모의로 확인**: fetch 주입, 모의 응답 등
- **코드로만 확인 / 못 함**: 이유
발견한 버그는 `파일:줄`, 원인(확인/추정 구분), 수정 여부를 적는다. 생성한 테스트 계정·예약도 적는다.
