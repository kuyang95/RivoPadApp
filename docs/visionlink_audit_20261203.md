# VisionLink 실기기·코드 점검 — 2026-12-03

로그와 재실행 스크립트는 로컬 `output/diagnostics/visionlink-20261203/`에 보관한다. 이 경로는 Git 제외 대상이며 아래 측정 결과를 요약한 이 보고서만 저장소에 포함한다.

## 범위와 기준

- 사용자 지정 기기: iPhone 16e `00008140-0012686926A2801C`, iPad Pro 11 M4 `00008132-001A61443421801C`. M5와 다른 폰·태블릿은 조작하지 않았다.
- 송신 소스 `d6ba988` + 기존 작업 트리(버전 1.0.0+3). 기존 `pubspec.yaml`, `ios/ExportOptions-Export.plist` 변경은 보존했다.
- 리보패드 VisionLink 소스·문서 대조 기준 `d3205313` + 작업 트리. 설치된 앱 1.0(1)과 실제 연결했다. 리보패드의 다른 작업 변경은 빌드·설치하지 않았다.
- 리보탭 대응 수신 코드 기준 `08368bd` + 작업 트리. 파일 형식·호환 처리를 대조했으며 Android 수신 기기는 이번 대상이 아니다.
- M4의 기존 A26 등록을 해제하고 16e로 페어링했다. 최종 상태는 16e↔M4 등록 유지, 일반 송신앱 설치, 카메라 공유 중지다.

## 재현·수정한 결함

### P1 — 중지 처리의 예외가 로컬 카메라 정리를 건너뜀

`client/lib/src/camera_session.dart` · `CameraSession._stopCameraCapture`.

기존에는 `live-reading-stop`/`camera-share-state` 송신 또는 `RTCRtpSender.replaceTrack(null)`이 예외를 던지면 미리보기 해제, 트랙 중지, 스트림 해제와 연결 상태 복귀에 도달하지 않았다. 네트워크 오류 때문에 카메라 중지까지 실패할 수 있는 경로다. 정상 연결에서 자연 발생한 오류는 아니며, 실제 메서드가 포함된 현재 소스 복사본에 가짜 채널·sender를 넣어 두 예외를 각각 주입해 재현했다.

- 수정 전 두 경우 모두 `trackStopped=false`, `streamDisposed=false`, `streamRetained=true`, `state=sharingCamera`.
- 수정 후 두 경우 모두 `trackStopped=true`, `streamDisposed=true`, `streamRetained=false`, `state=connected`.
- 각 정리 단계를 기존 `_disposeStep`으로 독립 실행한다. 중지 통지·sender 분리·미리보기 해제·트랙 중지·스트림 해제의 오류는 로그로 남기고 다음 정리를 계속한다.
- 미리보기의 비동기 `srcObject` setter 대신 `await renderer.setSrcObject(stream: null)`을 사용해 네이티브 해제가 끝난 뒤 트랙을 정리한다.
- Dart 공통 송신 코드 수정이므로 Android/iOS 송신앱 모두 적용된다. 수신 프로토콜·기능 ID·영상 상한은 변경하지 않았다. 수신 앱 코드 수정은 필요하지 않았다.
- 이 수정은 예외 처리 보강이다. 네이티브 호출 자체가 반환하지 않는 경우에 대한 시간 제한을 새로 추가한 것은 아니다.

수정 전 재현 로그 (`fault-probe.log`), 수정 후 검사 로그 (`fault-probe-fixed.log`). 재실행 스크립트 (`create-fault-probe.py`)는 현재 송신 코드를 복사해 private 상태 주입용 테스트 어댑터를 일시 생성하고 검사 후 제거한다. 프로덕션 코드에 테스트 전용 접근자는 추가하지 않았다.

## 실기기 결과

| 검사 | 결과와 해석 |
|---|---|
| 첫 페어링·규격 협상 | protocol 1, 공통 기능 8개, 상한 1080p/30 협상 확인 |
| 정상 영상 기준 측정 | 수정 전 일반 Release 앱의 114개 측정 표본. 모두 1920×1080, fps 중앙값 30, 전송률 중앙값 4.9Mbps, ICE RTT 중앙값 6ms·최대 49ms |
| 저fps·손실 | 24fps 미만 표본은 복구 직후 20fps 1개. 원격 보고 손실률 최대 5.47% 표본이 있었으나 이 구간에서 지속 해상도 저하나 정지는 관찰하지 않음 |
| 확대 | 16e 핀치와 M4 핀치가 실제 송신 카메라 배율에 반영되고 양쪽 HUD에 동기화됨. 재시작 시 1x로 복귀 |
| 16e 홈 전환·복귀 | 영상 복구와 1x 재시작 확인. 앱 전환 동안의 촬영 중단을 네트워크 성능 저하로 집계하지 않음 |
| M4 홈 전환·복귀 | 최종 일반 앱에서 첫 화면 준비 구간을 거쳐 1080p 영상 자동 복구 확인 |
| 텍스트 UI 전송 | 한글·영문·특수문자 포함 101바이트 테스트 문장에 `clipboard-complete` 수신 |
| 수정 후 텍스트 직접 경로 | 실제 페어링으로 `CameraSession.sendClipboardText` 완료 17ms |
| 수정 후 파일 전송 | 0바이트 53ms, 1,024바이트 38ms, 8,388,608바이트 566ms. 각 수신 완료의 크기·SHA-256 일치 확인. 로컬 Wi-Fi 단일 회차 수치이며 인터넷 보장 속도가 아님 |
| 수정 후 카메라 3회 반복 | 시작 API 완료 744/717/718ms, 중지 완료 6/3/6ms. 시작 값은 원격 첫 프레임 도착 지연이 아님 |
| 바로 읽기 | 실제 영상으로 20초 실행·결과 메시지 1건·중지·세션 정리 확인. 글씨 정답지가 없어 OCR 정확도는 평가하지 않음 |
| 최종 일반 앱 | 임시 진입점을 제거하고 일반 `lib/main.dart` Release 앱 재설치. 연결·영상 시작·M4 복귀·공유 중지 재확인 |

영상 통계 (`video-samples.json`), 일반 앱 이벤트 (`normal-device-events.log`), 수정 후 기기 검사 결과 (`device-probe-results.log`).

파일·반복 시작/중지 검사는 임시 진입점에서 실제 `CameraSession`·네이티브 카메라·WebRTC·M4 수신기를 사용했다. 파일 선택 UI 전체 자동화 통과를 뜻하지 않는다. 파일 선택 화면 진입·취소는 별도로 확인했고 개인 파일은 전송하지 않았다. 수신한 테스트 파일 9개는 파일 앱에서 삭제하고 `Documents/VisionLink`에 해당 파일이 남지 않은 것을 다시 확인했다. 테스트 클립보드는 비웠다.

## 남은 문제·최적화 후보

### 기본 iOS 빌드 설정

현재 호스트 SDK에서 기본 `flutter build ios --release`는 Runner/Pods의 iOS 9~13 배포 대상에 대한 Target Integrity 오류로 실패했다. 검증 빌드는 `IPHONEOS_DEPLOYMENT_TARGET=15.0`을 **명령행에서만** 적용해 성공했다. 저장소의 제품 지원 하한을 임의로 올리지는 않았다. 지원할 iOS 하한을 정한 뒤 Runner·Podfile의 설정을 함께 정리해야 기본 명령도 재현 가능해진다.

### 권한 안내의 언어

16e에서 실제로 표시된 로컬 네트워크·카메라 권한 설명이 영어였다. `client/ios/Runner/Info.plist`의 사용 목적 문구를 한국어·일본어 등 앱 지원 언어별 `InfoPlist.strings`로 제공하면 첫 사용의 이해가 쉬워진다. 이번에는 문구를 변경하지 않았다.

### OCR 프레임 변환의 객체 재생성

리보패드 `VisionLinkVideoFrameSampler.makeCGImage`는 요청된 OCR 프레임마다 `RTCVideoFrameConverter`와 `CIContext`를 새로 만든다. 같은 직렬 변환 큐에서 재사용하는 방식은 측정할 만한 후보다. 일반 영상 수신의 매 프레임 경로가 아니라 **OCR 요청 프레임** 경로이며, 이번에 이것이 성능 병목이라는 근거는 얻지 못했다. 최적화 전후 변환 시간·메모리를 재서 판단해야 한다.

## 빌드·자동 검사와 한계

- Flutter 기존 테스트 70개 통과, 별도 중지 오류 주입 2개 통과, `flutter analyze --no-pub` 문제 없음.
- iOS 일반 Release 서명 빌드 성공·16e 설치 성공. 위 배포 대상 명령행 재정의가 필요했다.
- Android 송신 `:app:assembleRelease` 성공. Android Studio 내장 JDK, Gradle worker 2개·heap 2GB로 제한했다. Android 실기기 설치·검사는 하지 않았다.
- 리보패드·리보탭 수신 앱 코드는 수정하지 않았으므로 수신 앱 재빌드는 수행하지 않았다. 리보패드는 실제 설치본으로 실연결 검사했고 리보탭은 대응 코드 확인 범위다.
- Instruments는 이름/PID 연결 실패, 전체 프로세스 수집은 기기 연결 해제로 조기 종료됐다. CPU·RSS·발열·배터리 수치를 검증했다고 주장하지 않는다. WebRTC의 인코딩 시간 기반 지표를 프로세스 CPU 사용률로 해석하지 않는다.
- 이동통신·TURN 강제 경로, 장시간 발열, 1GB 전송, 네트워크 손실 강제 주입은 미검증이다. 가로 방향 명령은 기기의 물리 세로 자세로 되돌아와 가로 레이아웃의 지속 실검증으로 집계하지 않았다.
- 기존 다른 작업의 변경을 보존했으며 커밋·푸쉬는 하지 않았다.
