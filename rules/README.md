# VisionCraft iPad (RivoPadApp) — Rules / Knowledge Base

이 폴더는 VisionCraft iPadOS 앱(Xcode 프로젝트 `shortcuts_example`)의 **메타 정보와 외부 의존성** 을 정리한 곳. 새 대화 세션에서 코드베이스를 읽지 않고도 빠르게 파악할 수 있는 정보 (서버 URL, 모델명, SDK 버전, UUID, UserDefaults 키 등) 위주. 안드로이드 쌍둥이 앱의 [VisionCraft/rules](../../../AndroidProject/VisionCraft/rules/README.md) 와 같은 구조·같은 작성 원칙을 따른다.

## ⚠️ 이 문서를 사용하는 LLM 에게

**문서 내용에 오류를 발견하거나 코드 변경으로 내용이 달라졌다면 반드시 해당 규칙 파일을 즉시 수정할 것.** 사용자가 따로 시키지 않아도 알아서 동기화. 이 문서는 다음 세션의 자신을 위한 인계자료이므로 stale 한 정보는 적극적으로 정정.

- 오류 발견 → 해당 파일 즉시 수정 + 변경 사유 commit 메시지에 명시
- 코드 변경 작업 후 → 영향받는 규칙 파일도 같은 커밋에서 업데이트
- 새로 알게 된 비자명한 도메인 지식 → 적절한 파일에 추가하거나 신규 파일 작성
- 더 이상 유효하지 않은 항목 → 삭제 (deprecated 표시만 하지 말고 깨끗하게 제거)

## 문서 색인

| 파일 | 내용 |
|---|---|
| [app_metadata.md](app_metadata.md) | 번들 ID, App Group, 타깃/익스텐션(share·action·widget), 버전, 배포 타깃, 서명, entitlements, Info.plist 키, App Shortcuts/Intents |
| [server_endpoints.md](server_endpoints.md) | 외부 호스트 (rivo.me 글꼴 매니페스트, Firebase AI Logic/Gemini, VisionLink 시그널링 서버, Hugging Face), 인증 방식, 일일 토큰 한도 |
| [firebase_services.md](firebase_services.md) | Firebase Pod(AI Logic/App Check/Core), GoogleService-Info 키 이름, App Check provider, 개발 빌드 경고, 손패치한 Pod 파일 |
| [gemini_ai.md](gemini_ai.md) | Gemini 모델명/온도/토큰 한도, 시스템 프롬프트, 웹 검색 라우팅, grounding, 로컬(MLX) vs 클라우드 분담, 음성 인텐트 분류, 토큰 회계 |
| [ble_protocol.md](ble_protocol.md) | Rivo 리모컨 BLE: Nordic UART UUID, 기기 식별, 패킷 조립/파싱, 키 → 액션 매핑, 빠른 메뉴/명령 모드/화면별 모드 |
| [dependencies.md](dependencies.md) | CocoaPods + SwiftPM 패키지 버전, 시스템 프레임워크, 번들 ONNX 모델/글꼴, 손패치 Pod, 시뮬레이터 제약 |
| [persistence.md](persistence.md) | UserDefaults 키(standard/App Group), 파일 저장 경로(Application Support/Caches/App Group), Keychain, 에셋 |
| [scanner_pipeline.md](scanner_pipeline.md) | 자체 문서 스캐너: LCNet 모서리 검출, 자동 셔터 게이트, PaperEdgeRefiner, 원근/색상 보정, UVDoc 평탄화, ML Kit OCR + Gemini 교정 |
| [visionlink.md](visionlink.md) | VisionLink 수신기: 페어링 REST/WebSocket, WebRTC 영상·데이터 채널, 원격 기능(이미지 분석·AI 채팅·실시간 읽기), Keychain 자격 증명 |
| [shopping_products.md](shopping_products.md) | Debug 판매처 직접 검색·후기 정렬·가격/배송/혜택 조건·검증 한계 |
| [shopping_source_research.md](shopping_source_research.md) | 다나와·에누리 공개 요청·공급 규격·원판매처 추적·비공개 경계 조사 |
| [visionlink_compatibility.md](visionlink_compatibility.md) | VisionLink 규격 1, 기능 ID·앱 버전·공통 지원 협상, 기능 추가 절차 |

## 점검 기록

점검 = 문서 내용을 지금 코드와 대조해 확인한 것. 고친 게 없어도 확인했으면 점검이다.

| 문서 | 점검일 | 기준 코드 |
|---|---|---|
| `shopping_products.md` | 2026-11-04 | `fa08e353`+작업 트리 (판매처 직접 검색과 결과 화면) |
| `shopping_source_research.md` | 2026-11-04 | `fa08e353`+작업 트리 (판매처와 공식 연동 경로 조사) |
| `app_metadata.md` | 2026-11-23 | `b4aa7cf7`+작업 트리 (App Attest entitlement 범위) · 이전 2026-10-23 `c5865248`+작업 트리 (런처 웹 내부 탐색 URL 범위)  · 런처 유틸리티 `514e00f5`+작업 트리(2026-10-22) · 현재 위치 날씨 `f56b06f0`+작업 트리(2026-10-22) · 브라우저 즐겨찾기 `f56b06f0`+작업 트리(2026-10-22) · 뉴스 2시간 백그라운드 캐시 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 런처 릴리즈·미디어 탐색 대조: 2026-10-23 `329441fb`+작업 트리 · 라디오 193개 목록·재생 주소 `a4f028e3`+작업 트리  · AI 마이크 권한 `a4f028e3`+작업 트리 |
| `server_endpoints.md` | 2026-12-01 | `c4496c90`+작업 트리 (직접 입력 RSS 조회 및 재사용) · `c25bf291` (이번 기능 변경 범위)  · 런처 유틸리티 `514e00f5`+작업 트리(2026-10-22) · 현재 위치 날씨 `f56b06f0`+작업 트리(2026-10-22) · 날씨 30분 갱신·큰 글자·원형 새로고침 대조: 2026-10-23 `f56b06f0`+작업 트리 · 전체 페이지 뉴스 위젯 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 다중 언론사 뉴스 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 출처·표본 확대 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 74개 매체 목록 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 2시간 백그라운드 캐시 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 선택 분야 수신·HTML 정리 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 표시 순서·상단 `c2f1d72d`+작업 트리 · 쇼핑 상품 연동 범위 `b4aa7cf7`+작업 트리 · 듣기 범위 `a4f028e3`+작업 트리 · 라디오 수집 경로 `a4f028e3`+작업 트리 · 라디오 193개 목록·재생 주소 `a4f028e3`+작업 트리 · 전용 재생 화면·편성 `a4f028e3`+작업 트리 · 라디오 주파수 검색 `a4f028e3`+작업 트리 · 네이버 메일 직접 연결 `a4f028e3`+작업 트리 · 팟캐스트 인기 목록 대조: 2026-11-20 `a4f028e3`+작업 트리 · 듣기 이미지·직접 조작 대조: 2026-11-20 `a4f028e3`+작업 트리 · 팟캐스트 탐색·RSS 재생 점검: 2026-11-24 `a4f028e3`+작업 트리 |
| `firebase_services.md` | 2026-11-04 | `b4aa7cf7`+작업 트리 (AI Logic App Check 강제 적용과 실기 환경 범위) · 이전 2026-09-29 `babc3875` |
| `gemini_ai.md` | 2026-12-02 | `38687ea6`+작업 트리 (한글 ChatGPT 편집 시험·네이티브 채팅 요청 및 수정안 검토) · `c4496c90`+작업 트리 (음성·검색 분류, 텍스트·이미지·문서 AI 호출 경로) |
| ble_protocol.md | 2026-10-22 | `f56b06f0`+작업 트리 (런처 홈 명령 분기) |
| `dependencies.md` | 2026-11-20 | `a0e8981d`+작업 트리 (이지 유튜브·접근성 웹 실기기 검증 범위) · 뉴스 2시간 백그라운드 캐시 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 런처 릴리즈·미디어 탐색 대조: 2026-10-23 `329441fb`+작업 트리  · 뉴스 본문 추출기 `b4aa7cf7`+작업 트리(2026-10-30) · 네이버 메일 직접 연결 `a4f028e3`+작업 트리 · 듣기 이미지·직접 조작 대조: 2026-11-20 `a4f028e3`+작업 트리 |
| `persistence.md` | 2026-12-03 | `d3205313`+작업 트리 (AI 최근 대화 메모리·새 대화의 마지막 플랫폼) · `c4496c90`+작업 트리 (도서 사본·메일 목록 캐시) · `c4496c90`+작업 트리 (유튜브 목록과 스크롤·활동 시각 분리) · `c0add063`+작업 트리 (듣기 재진입 시 마지막 재생과 진행 복원) · `7f44b5bf`+작업 트리 (메일 이전 항목 추가 조회) · `7f44b5bf`+작업 트리 (메일 계정 관리와 로그아웃) · `7f44b5bf`+작업 트리 (뉴스 캐시 복원·회차 진행 저장) · `7f44b5bf`+작업 트리 (AI 플랫폼 선택·로그인 유지) · `a4f028e3`+작업 트리 (카테고리형 런처 앱 링크·위젯 저장) · `a4f028e3`+작업 트리 (메일 첫 진입·계정 유무) · `a4f028e3`+작업 트리 (메일 계정창·Google 로그인 상태 갱신 범위) · `a4f028e3`+작업 트리 (카테고리 즐겨찾기 7개·고정 전체 앱/편집 분리) · `a4f028e3`+작업 트리 (Gmail 통합 목록·빈 임시 계정 제외) · `a4f028e3`+작업 트리 (계정 팝업 Google 연결 자동 확인·빈 계정 추가 생략) · `a4f028e3`+작업 트리 (Gmail·유튜브 Google 로그인 공유) · `a4f028e3`+작업 트리 (카테고리형 즐겨찾기 앱 전용·기존 기능 제외) · 이전 `a4f028e3`+작업 트리 (데이지 미디어 분류·카테고리형 위젯 종류) · `a4f028e3`+작업 트리 (카테고리형 즐겨찾기 8개 상한·편집 칸 상시 표시·위젯 순서·즐겨찾기 정렬·교체·삭제) · 이전 대조 `a4f028e3`+작업 트리 (카테고리형 즐겨찾기와 미디어 위젯) · 이전 대조 2026-11-17 · `a4f028e3`+작업 트리 (기능 그림 에셋) · 이전 대조 2026-11-17 · `a4f028e3`+작업 트리 (즐겨찾기 별 선택·리보 앱 추가) · 이전 대조 2026-11-16 · `a4f028e3`+작업 트리 (카테고리형 런처 저장) · 이전 대조 2026-11-13 · `a4f028e3`+작업 트리 (통합 받은편지함과 계정 저장) · `a4f028e3`+작업 트리 (네이버 공식 폼 재제출) · `a4f028e3`+작업 트리 (네이버 공식 폼 전경 제출) · `a4f028e3`+작업 트리 (네이버 공식 웹메일 로그인) · `a4f028e3`+작업 트리 (리보 이메일 지원 서비스 세션 복원) · `a4f028e3`+작업 트리 (리보 이메일 웹 로그인·세션 복원) · `c5865248`+작업 트리 (이지 유튜브 재생 의도·기존 저장소 범위)  · 런처 유틸리티 `514e00f5`+작업 트리(2026-10-22) · 현재 위치 날씨 `f56b06f0`+작업 트리(2026-10-22) · 타이머 시각 설정 `f56b06f0`+작업 트리(2026-10-22) · 브라우저 즐겨찾기 `f56b06f0`+작업 트리(2026-10-22) · 데이지 본문 유지·자원 수명 대조: 2026-10-22 `f56b06f0`+작업 트리 · 즐겨찾기 아이콘 2026-10-22 `f56b06f0`+작업 트리 · 유튜브 탭 목록 캐시 2026-10-22 `f56b06f0`+작업 트리 · 현재 페이지 빈자리 우선 추가 대조: 2026-10-23 `f56b06f0`+작업 트리 · 광고 차단 설정 2026-10-23 `f56b06f0`+작업 트리 · 날씨 30분 갱신·큰 글자·원형 새로고침 대조: 2026-10-23 `f56b06f0`+작업 트리 · 전체 페이지 뉴스 위젯 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 다중 언론사 뉴스 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 출처·표본 확대 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 74개 매체 목록 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 2시간 백그라운드 캐시 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 뉴스 선택 분야 수신·HTML 정리 대조: 2026-10-23 `2d5aae7e`+작업 트리 · 런처 릴리즈·미디어 탐색 대조: 2026-10-23 `329441fb`+작업 트리 · 뉴스 표시 순서·상단 `c2f1d72d`+작업 트리 · 문서스캔 실측보정 대조: 2026-10-30 `b4aa7cf7`+작업 트리 · 쇼핑 상품 연동 범위 `b4aa7cf7`+작업 트리 · 위젯 실행 대상 교체 `b4aa7cf7`+작업 트리 · 2026-11-04 `b4aa7cf7`+작업 트리 (사용 설명서 번들 스키마) · 뉴스 즐겨찾기 순서·전체 수신 대조: 2026-11-05 `197368df`+작업 트리 · 99권 서재·도서 검색 `a4f028e3`+작업 트리 · 로그인 영속 저장소·미완료 인증 만료 대조: 2026-11-09 `a4f028e3`+작업 트리 · 이메일 전용 저장소 `a4f028e3`+작업 트리 · 네이티브 메일 인증 `a4f028e3`+작업 트리 · 듣기 범위 `a4f028e3`+작업 트리 · 듣기 위젯 `a4f028e3`+작업 트리 · 카테고리 타일 2×4 `a4f028e3`+작업 트리 · 라디오 193개 목록·재생 주소 `a4f028e3`+작업 트리 · 전용 재생 화면·편성 `a4f028e3`+작업 트리 · 라디오 주파수 검색 `a4f028e3`+작업 트리 · 로그인 유지 `a4f028e3`+작업 트리 · 네이버 메일 직접 연결 `a4f028e3`+작업 트리 · 듣기 이미지·직접 조작 대조: 2026-11-20 `a4f028e3`+작업 트리 · AI 별도 진입 `a4f028e3`+작업 트리 · 듣기 초기 목록 지연·표지 로딩 비율 대조: 2026-11-23 `a4f028e3`+작업 트리 · 유튜브 공통 새로고침 행·갱신 시각 대조: 2026-11-23 `a4f028e3`+작업 트리 · AI 전용 화면 `a4f028e3`+작업 트리 |
| `scanner_pipeline.md` | 2026-11-04 | `0138337d` + 작업 트리 (Debug 실측 기록과 계측 경로) |
| visionlink.md | 2026-10-13 | `cf9d0863` + 작업 트리 |
| visionlink_compatibility.md | 2026-10-13 | `cf9d0863` + 작업 트리 |

문서를 코드와 대조해 확인할 때마다 **무조건**:

1. 그 문서 맨 위 `점검일 · 기준 코드` 줄과 이 표의 같은 줄을 그날 날짜로 고친다. 처음 점검하는 문서면 제목 바로 아래에 그 줄을 넣고 표에 행을 추가한다.
2. 기준 코드는 대조한 코드의 커밋(`git log -1 --format=%h -- shortcuts_example/`).
3. 고친 내용 없이 맞는 것만 확인했어도 갱신한다.
4. 코드를 바꾸면서 문서 일부만 맞춘 것은 점검이 아니므로 점검일은 그대로 둔다.

## 코어 개념 한 줄 요약

- **VisionCraft iPad** = 시각장애인용 iPadOS 보조앱. 번들 ID `net.rivo.visioncraft`, App Group `group.net.rivo.visioncraft`, 표시 이름 `VisionCraft`. Xcode 타깃/폴더 이름은 역사적 이유로 `shortcuts_example`
- **로컬 우선** — 텍스트 AI 채팅·번역·음성 명령은 MLX(`mlx-swift-lm`) 로컬 모델(Qwen3.5 4B/9B 4bit, 홈에서 "M4 로컬 AI" 로 부름)로 기기 안에서 처리. Apple FoundationModels 는 사용하지 않는다
- **클라우드 AI 1개** — Firebase AI Logic → Gemini `gemini-2.5-flash-lite` (이미지 설명, Google Search grounding, OCR 교정, Excel/Word AI). App Check(App Attest)로 보호, 일일 1,000,000 토큰 예산 (`CloudAITokenBudgetStore`)
- **주요 기능** — 자체 문서 스캐너(LCNet + UVDoc + ML Kit Korean OCR), 카메라 돋보기/실시간 글자 읽기, HWP/HWPX/XLSX/DOCX/PDF 문서 뷰어·편집, EPUB/DAISY 리더, AI 채팅, 웹 검색, VisionLink(폰 카메라 수신)
- **BLE Rivo 리모컨** — Rivo Three / Rivo Mini. Nordic UART 계열 UUID, 키 문자 → `RivoButton` → 빠른 메뉴/명령 모드/화면별 액션 매핑 (`RivoRemote/`)
- **외부 호스트** — `rivo.me` (글꼴 매니페스트), `rivo-oracle.duckdns.org` (VisionLink 시그널링), Firebase/Google AI, `huggingface.co` (로컬 모델 다운로드)
- **익스텐션 3개** — 공유(share), 액션(action), 위젯(widget). App Intents / App Shortcuts 는 본 앱 타깃 안에 있고 별도 intent 익스텐션 타깃은 없다
- **시뮬레이터 불가** — ML Kit Pod 이 arm64 시뮬레이터를 제외하므로 실기 iPad 에서만 빌드/테스트 ([dependencies.md](dependencies.md))

## 작성 원칙

- **코드 출처는 파일·클래스·함수 이름까지** — 모든 주장은 코드 출처와 함께 (`ChatWebSearchRouter.swift` · `ChatWebSearchRouter.requiresCurrentInformation` 형식). 줄 번호는 코드를 조금만 고쳐도 틀어지므로 적지 않는다
- **상수/UUID/URL 그대로 인용** — 줄임 금지
- **"왜" 가 비자명할 때만 설명** — 코드만 봐서는 알 수 없는 도메인 지식, 과거 사고, 펌웨어 제약, Android 와의 차이 등
- **변경 시 동기화** — 코드 변경하면 해당 규칙도 업데이트 (위 ⚠️ 섹션 참조)
- **오류 발견 시 즉시 정정** — 자신이 작성한 문서더라도 잘못된 내용 보면 바로 고침
- **비밀값 금지** — `GoogleService-Info.plist` 등의 키 값은 적지 않고 키 이름만 적는다

## 라디오 수집 조사 자료

[`docs/radio_sources_research.json`](../docs/radio_sources_research.json): 공식 재생 주소 발급 경로, 누락 방송의 HTTPS 후보, 기존 목록의 만료 주소 응답, 지역별 방송국 후보와 검증 범위. 조사 시점의 표본 검증 기록이며 실제 반영 목록은 각 플랫폼의 `radio_stations.json`이다.
