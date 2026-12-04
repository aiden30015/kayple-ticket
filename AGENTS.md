# AGENTS.md - 케이플 티켓 예약 과제

공연/전시 티켓 예약 서비스. **같은 기능을 Flutter 앱(`app/`)과 React 웹(`web/`)으로** 만든다. 백엔드는 주어진 API만 쓴다.
- 제한 시간 1시간. 다 못 해도 한 데까지 제출 (무엇부터 했는지도 평가)
- 원문: https://recruit.kayple.com/lje-dhvepqzhai/

## 1. 구현 범위

### 필수 화면 / 기능
| # | 화면 | 내용 |
| --- | --- | --- |
| 1 | 메인 | 인기 티켓(6개, 순위) + 전체 티켓 목록(커서 페이지네이션) |
| 2 | 티켓 상세 | 포스터, 정보, 설명/유의사항. **회차 선택 + 매수 선택 → 총 결제 금액 표시**, 예약하기 |
| 3 | 로그인 | 아이디/비밀번호. 로그아웃 가능 |
| 4 | 회원가입 | 이름, 연락처, 아이디, 비밀번호만. 연락처는 문자 인증(인증번호 항상 `000000`) |
| 5 | 예약 완료 | 예약 결과 표시 |
| 6 | 내 예약 | 예약 목록 |

### 핵심 흐름 (평가 포인트)
- 비로그인 상태에서 예약하기 → 로그인 화면 → **로그인/회원가입 완료 후 보던 티켓 상세로 복귀, 고른 회차/매수 유지한 채 예약 이어서**
- 실제 서비스처럼: API가 가끔 느리거나 실패함 → 로딩/에러/재시도 UI 필요, 티켓 상태별 처리 필요

### 안 해도 되는 것
- 예약 취소, PC 화면(웹도 휴대폰 폭 모바일 화면만), 백엔드

### 기술 조건
- 앱: Flutter (Android에서 동작하면 됨)
- 웹: React (Vite/Next 자유), 모바일 폭

## 2. API 핵심 (`https://ticket.recruit.kayple.com`)

공통: JSON, 본문에 `Content-Type: application/json`, CORS 허용, 시각은 UTC → **화면엔 KST**, 금액은 원(0이면 무료).

| 메서드 | 경로 | 용도 | 인증 |
| --- | --- | --- | --- |
| GET | `/v1/tickets?category=&limit=&cursor=` | 목록 (`items`, `nextCursor`(끝이면 null), `total`) | |
| GET | `/v1/tickets/popular` | 인기 6개 (`rank` 포함) | |
| GET | `/v1/tickets/{id}` | 상세 + `shows[]` (회차별 `price`, `remaining`) | |
| POST | `/v1/auth/phone/request` | `{phone}` 인증번호 요청 → `expiresIn:180`, `resendAfter:30` | |
| POST | `/v1/auth/phone/verify` | `{phone, code}` → `verificationToken` (10분, 1회용) | |
| GET | `/v1/auth/check-username?username=` | `{available}` | |
| POST | `/v1/auth/signup` | `{name, phone, username, password, verificationToken}` → 201 + 로그인 상태 | |
| POST | `/v1/auth/login` | `{username, password}` → 로그인 상태 | |
| POST | `/v1/auth/refresh` | `{refreshToken}` → 새 access + 새 refresh | |
| POST | `/v1/auth/logout` | `{refreshToken}` → 204 | |
| GET | `/v1/me` | 내 정보 | O |
| POST | `/v1/reservations` | `{ticketId, showId, quantity}` → 201 예약 | O |
| GET | `/v1/me/reservations` | 내 예약 (최신순 50건) | O |

- 로그인 상태 응답: `{ user, accessToken(10분), refreshToken(14일), ... }`
- 인증 헤더: `Authorization: Bearer <accessToken>`
- 예약 응답: `id, status(CONFIRMED|CANCELLED), quantity, unitPrice, totalPrice, createdAt, ticket{id,title,category,venue,posterUrl}, show{id,startsAt}`

### 데이터 필드 주의
- `status`: `ON_SALE` / `SOLD_OUT` / `COMING_SOON` (오픈 예정이면 `saleOpensAt` 있음)
- `posterUrl`: null일 수 있음 → 대체 이미지
- `maxPerOrder`: 티켓별 최대 매수 / 회차별 `remaining`보다 많이 고를 수 없게
- `description`, `notice`: `\n` 줄바꿈 포함

### 입력 규칙 (클라이언트 검증)
- name 2~20자 / phone 숫자 11자리, 010 시작 / username 영문 소문자로 시작 4~20자(소문자+숫자) / password 영문+숫자 포함 8~64자

## 3. 반드시 처리할 예외

오류 형식: `{ "error": "CODE", "message": "사용자에게 보여줄 한국어", "fields": {...} }` → `message`를 그대로 보여주고, `fields`는 입력칸 아래 표시.

| 상황 | 처리 |
| --- | --- |
| `503 TEMPORARILY_UNAVAILABLE`, `504 GATEWAY_TIMEOUT` | 처리 안 된 요청 → 재시도 버튼(또는 자동 재시도) |
| `429 RATE_LIMITED` (IP당 초당 20건) | `Retry-After`초 뒤 재시도 |
| `401 TOKEN_EXPIRED` | refresh 후 원 요청 재시도. **refresh 동시 호출 방지**(refresh 토큰이 교체되므로) |
| refresh 실패 (`INVALID_REFRESH_TOKEN`, `REFRESH_TOKEN_EXPIRED`) | 로그아웃 처리 → 로그인 화면 |
| 예약 `409 SOLD_OUT` / `NOT_ENOUGH_SEATS`(`remaining`) / `NOT_ON_SALE_YET` | 메시지 + 상세 새로고침 |
| 예약 `404 SHOW_NOT_FOUND` | 이미 시작한 회차 → 상세 새로고침 |
| 예약 재시도 | **`Idempotency-Key` 헤더**로 중복 예약 방지 (같은 시도엔 같은 키, 200 응답도 성공 처리. `409 IN_PROGRESS`는 잠시 후 재시도) |
| 인증 `429 RESEND_TOO_SOON` | `retryAfter` 카운트다운 후 재전송 |
| 인증 `CODE_MISMATCH`(`remainingAttempts`) / `CODE_EXPIRED` / `TOO_MANY_ATTEMPTS` | 메시지, 다시 요청 유도 |
| 가입 `409 USERNAME_TAKEN` | `fields.username` 표시 (같은 verificationToken으로 재시도 가능) |
| 로그인 `401 INVALID_CREDENTIALS` / `429 TOO_MANY_ATTEMPTS` | 메시지 |
| 느린 응답 | 로딩 표시, 버튼 중복 클릭 방지 |

## 4. 에이전트 작업 규칙

### 작업 전: 난이도·중요도 판단 (`task-gate` 스킬)
모든 작업은 시작 전에 아래 표로 등급을 매기고, 등급과 근거를 한 줄로 먼저 말한다.

| 등급 | 기준 (하나라도 해당하면 그 등급) | 진행 방식 |
| --- | --- | --- |
| **낮음** | 오타, 문구, 스타일, 한 파일 안의 기계적 수정 | 바로 진행 → 끝나고 보고 |
| **중간** | 여러 파일 수정, 새 화면/컴포넌트, 기존 동작 변경 | 구현 계획(무엇을, 어떻게, 어떤 파일) 제시 → **승인 후** 진행 |
| **높음** | 인증/토큰, 예약(결제성) 흐름, API 클라이언트 공통 로직, 데이터 구조·라우트 변경, 의존성 추가, 되돌리기 어려운 작업(push, 배포, 공개 전환, 삭제) | 계획 + 대안 비교 + 위험 제시, 결정할 점을 **질문** → 승인 후 진행 |

- 요구사항이 애매하거나 불확실한 부분(스펙에 없는 동작, 서버 응답을 확인 못 한 부분)은 등급과 관계없이 **추측으로 구현하지 말고** 가정과 선택지를 말한 뒤 확인받는다.
- 확인된 사실과 추측을 구분해서 말한다.

### 작업 후: 보고 (`work-report` 스킬)
작업이 끝나면 반드시 보고한다: 변경 내용, 선택 이유와 대안, 동작 흐름, 검증한 것/못 한 것, 남은 일.

### Git 규칙 (`branch`, `issue`, `commit`, `pr` 스킬)
- 브랜치: `<type>/<짧은-설명>` (예: `feat/web-ticket-detail`). `main`에 직접 커밋하지 않는다.
- 커밋: **논리적 작업 단위 하나 = 커밋 하나**. 형식 `<type>(<scope>): <한국어 요약>`
  - type: `feat` `fix` `refactor` `style` `docs` `test` `chore`
  - scope: `web` `app` `docs` `repo`
  - 웹과 앱 변경은 섞지 않는다. 관계없는 변경을 한 커밋에 넣지 않는다.
- PR: 한 PR은 한 목적. **변경 400줄 초과(lock·생성 파일 제외) 또는 목적이 둘 이상이면 나눈다.**
- 커밋 메시지·PR 본문에 AI 도구 서명(`Co-Authored-By`, "Generated with ..." 등)을 넣지 않는다.
- push, PR 생성, 저장소 공개 전환, 배포는 사용자 승인 후에만 한다.
- 훅으로 강제됨(`.claude/hooks/`): main 직접 커밋·AI 서명 커밋 차단, force push·main push는 확인, 빌드 산출물(`dist/`, `build/`, APK)·`.env`·키 파일·비밀값이 든 커밋 차단.

### 검증 (`qa` 스킬)
웹은 Chrome, 앱은 에뮬레이터에서 실제로 눌러 보고, "직접 확인 / 주입·모의로 확인 / 코드로만 확인"을 구분해 보고한다.

## 5. 제출 (종료 시각까지)
- 공개 GitHub 저장소 1개 (`app/`, `web/`)
- 배포한 웹 https 주소 (Vercel 등)
- APK: `flutter build apk --release`
- `README.md`: 실행/빌드 방법, 한 것/못 한 것, **AI 코드에서 직접 판단해 고친 부분**, 직접 확인한 것(기기/브라우저, 눌러 본 것)
- AI 대화 내용 (제출 양식에 텍스트로)
- 계정/예약은 14일 뒤 삭제. 평소 쓰는 비밀번호 쓰지 말 것
