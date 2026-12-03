# Sprache 개발 현황과 남은 작업 — 2026-12-03

## 판정 기준

- 분석 기준 커밋: `a0f843b1f12af8c580a1d4754919a9b18d188f8f` (원격 기본 브랜치 `origin/main`). 이 문서 작성 직전 작업 HEAD는 `56d2a09b0df4252d5b40ef8e82de2710e3c017ae`이며, 기준 이후 48개 커밋이다.
- 작업 코드는 원격 `sprache-elementary-pack-20261203` 브랜치에 있다. 로컬 브랜치 이름은 `main`이지만 원격 기본 브랜치에 병합되지 않았다. 앱의 초등팩 다운로드 URL도 이 작업 브랜치를 가리킨다.
- 앱 버전은 `1.40.4+85`, Android 패키지명은 `com.youkdonghun.sprache`다. 아래의 “구현”은 코드·자동 검사·에뮬레이터 증거의 범위를 뜻한다. Google 로그인과 Drive를 실제 휴대폰에서 성공시킨 최종판이라는 뜻이 아니다.
- 최초 의뢰의 A~E와 이후 요청(슈라, 초등 1,000단어, 속도·문구·화면, Google 로그인 필수)을 함께 평가했다. 이후의 **Google 로그인 필수** 요청은 저장소 `AGENTS.md`와 최초 계획의 로그인 전 3문제 체험 조건을 변경한다. 현재 운영 설정에서는 먼저 Google 연결 게이트가 나온다. 따라서 최초 계획의 QA01/QA02를 충족했다고 판정할 수 없다.

## A~E 진행표

| 묶음 | 구현된 내용 | 현재 판정과 남은 검증 |
| --- | --- | --- |
| A. 학습 정확성 | 같은 날 반복 복습의 간격 과대 증가, 연속일의 단순 `max` 병합, 고정 선택지 순서, 영어팩 생성기와 검사 불일치를 수정했다. 날짜별 출석 원장과 중복 XP 방지 로직을 추가했다. | 관련 코드·테스트는 있음. 실제 두 기기 Drive 병합과 날짜 경계의 장기 실사용은 미검증. 이번 점검에서 초등팩 카탈로그 생성기의 `subjectId` 누락도 찾아 수정했다. |
| B. 첫 체험과 오늘 학습 | 첫 3문제, 홈 학습 동선, 답변 전후 세션 복원, 완료 후 출석·XP 표시, 재진입 흐름을 구현했다. 게스트 운영 모드의 첫 실행→출석 영상이 있다. | 이후 요구로 운영 빌드에 Google 필수 게이트를 적용했다. 현행 서명 APK에서 Google 로그인→첫 학습→출석을 한 번에 촬영하지 못했다. 이전 게스트 영상은 현행 인증 흐름의 증거가 아니다. |
| C. 슈라와 보상 | 공룡 캐릭터 슈라의 환영·생각·정답·격려·콤보·칭찬·스티커·완료·출석·이정표·복귀 자세, 모션, 콤보 XP 분리 배지, 효과음 연결, 모션 축소 설정을 적용했다. 7일 복귀와 중복 출석 검사가 있다. | 자산은 실제 PNG 12개(마스터 포함), 그림별 연출과 애니메이션이지만 모든 각도의 완전한 프레임 애니메이션은 아니다. 장기 미방문 시 회초리·화냄 연출과 다양한 시점의 동작이 요구 수준까지 완성됐는지 별도 시각 검수 필요. 기기 소리·햅틱 체감은 영상으로 확인하지 못했다. |
| D. 초등 과정 | 안정 ID의 초등 영어 1,000단어를 별도 다운로드팩으로 분리했다. 34개 단원 진입, 뜻 고르기·직접 쓰기·듣기, 그림 단서, 복습 진도에 연결했다. 관련 보기 우선 선택과 팩 해시 검증을 구현했다. | 단어 1,000개가 모두 그림·예문·음성까지 완전 검수된 것은 아니다. 아래 수량 참고. 실기기 다운로드·TTS·문항 품질과 Drive 연계는 미검증. |
| E. 다음 날 복습과 품질 | 앱 시계 주입 테스트와 Android 36 에뮬레이터 영상으로 다음 날 복습 3개, 연속 2일, 7일 출석, 재시작 후 출석·XP 중복 방지를 확인했다. 로딩 상태 표시와 코스 카드 지연 생성을 적용했다. | 날짜를 주입한 테스트이며 실제 일주일의 사용 기록은 아니다. 알림의 실제 도착, 실기기 반응 속도·접근성, 현행 서명 빌드의 처음부터 끝까지의 흐름은 검증되지 않았다. 전체 Flutter 회귀도 통과 상태가 아니다. |

## 이후 요청별 구현과 범위

- **문구·피드백:** 한국어 학습·설정·복구 문구를 여러 차례 다듬고, `2콤보! 감을 잡았어요`와 `+10 XP`를 분리했다. 슈라의 도장·별·반짝임과 효과음 자산을 연결했다. 정답 피드백 아래 버튼이 작은 화면에서 가려지는 경우를 수정했다. 모든 화면의 모든 문구를 실기기에서 전수 검수한 것은 아니다.
- **속도와 화면:** 시작·과목 전환 로딩 표시, 초등 34개 단원의 화면 근처 카드만 생성하는 방식, 코스 계산 캐시, 문제 피드백 자산 선불러오기를 적용했다. Android 36 디버그 에뮬레이터의 과목 전환 `1,701ms`, 코스 화면 진입 `474ms`가 기록돼 있다. 실기기 지연과 이전 APK 대비 개선량은 측정하지 않았다.
- **다운로드와 경량화:** 초등 1,000단어 JSON을 앱 번들 밖 다운로드팩으로 이동했다. 카탈로그의 크기·SHA-256을 검증한다. 다만 앱에는 슈라·그림 단서·기타 기존 자산이 포함되며, ARM64 APK도 아래처럼 약 53.4MB다. 다운로드 주소가 기본 브랜치가 아닌 작업 브랜치에 의존한다.
- **Google 연결:** 1.40.3에서 신고된 `GoogleSignInExceptionCode.canceled / [16] Account reauth failed`에 대해 원시 예외 대신 복구 안내를 표시하고, 오래된 세션을 한 차례 정리해 재시도한다. 1.40.4 서명 APK의 인증서가 과거 문서상 Google Cloud Android OAuth 등록 인증서와 일치하는 것은 확인했다. **현재 Cloud 콘솔 등록 상태와 실제 로그인 성공은 확인하지 못했다.**

## 초등 콘텐츠 수량과 검수 범위

- 다운로드팩: `language-packs/packs/sprache-en-elementary-1000-2026-12.json`의 단어 **1,000개**. 카탈로그의 `subjectId`는 `elementary:en`, 팩 크기 `332,804`바이트, SHA-256 `7bd313b12612b33a2967d2e92f2601d2d2482e96efa0718bc6526ffdb4608d44`.
- 그림 단서가 연결된 단어 **464개**(초기 120개 + 뜻을 검토한 확장 344개), 이를 위해 사용하는 OpenMoji PNG **359종**. 나머지 **536개 단어의 그림**은 미제작·미검수다. 출처는 `apps/client/assets/elementary/ATTRIBUTIONS.md`.
- 뜻에 맞춰 검수한 영·한 예문 **201쌍**. 나머지 **799개 단어의 예문**은 미검수다. 1,000개 각각의 녹음 파일을 제작한 상태가 아니며, 듣기는 기기 TTS와 실패 시 글자 단서에 의존한다. 실제 기기 음성 품질은 확인하지 못했다.
- 보기 생성은 주제·과목과 연관된 후보를 우선하지만 1,000개 모든 문제의 오답 보기가 교육적으로 적절한지 사람의 전수 검수는 하지 않았다.

## 실제 검증 기록

| 항목 | 확인된 결과 | 범위 |
| --- | --- | --- |
| 첫 실행→출석 영상 | `artifacts/mobile-first-run-to-attendance.mp4`에서 초기화한 디버그 Android 에뮬레이터의 첫 3문제와 완료·연속 1일을 녹화. `artifacts/mobile-first-run-to-attendance-production.mp4`는 **이전 게스트 허용 운영 설정**으로 3문제→학습 30 XP·출석 10 XP→재진입을 녹화. | 현행 Google 필수 1.40.4 서명 APK의 로그인 흐름은 아님. 영상에 앱 소리·햅틱 없음. |
| 다음 날·7일 | `artifacts/mobile-next-day-to-seven-day.mp4`, `artifacts/mobile-seven-day-reentry.mp4`와 앱 시계 주입 테스트. | Android 36 에뮬레이터, 로컬 QA 날짜·저장소 사용. 실제 7일 경과·Drive 동기화 증거는 아님. |
| 접근성 설정 | `artifacts/mobile-reduced-motion-attendance.mp4`에서 모션 축소 상태의 3문제·완료·출석 확인. | 화면 기록. TalkBack, 큰 글꼴, 실제 소리·햅틱은 별도 검증 필요. |
| 초등 진입 | `artifacts/qa/elementary-course-entry-android-final.log`의 Android 36 디버그 통합 테스트 1건 통과. | 단일 에뮬레이터 수치이며 실기기 성능 보증 아님. |
| 언어팩 생성기 | 2026-12-03 `npm run test:language-packs`: **11건 통과**, 생성 목록 최신 확인. 이번에 초등팩 `subjectId` 유지 검사를 추가. | Node 기반 생성·메타데이터 검증. 앱 내 실다운로드 테스트는 아님. |
| Flutter 전체 회귀 | 이전 기록 `artifacts/qa/flutter-full-test-final-20261203.log`: **1,179 통과·15 실패**. 그중 문구·스크롤·선택지 가정 11건 수정 후 관련 테스트 48건 통과. 2026-12-03에는 로컬 Flutter 3.50.1 경로를 찾아 `connection_diagnostic_test.dart` **7건 통과**를 다시 확인. | 남은 4건은 Flutter 3.50.1 semantics null 예외로 단독 재현. 이번에는 전체 회귀를 다시 실행하지 않았으므로 전체 통과라고 주장할 수 없음. |
| Android 서명 빌드 | [GitHub Actions 실행 47064364673](https://github.com/youkdonghun/Sprache/actions/runs/47064364673): ARM64 운영 APK 빌드·서명 인증서 확인·artifact 업로드 완료. 첫 실행 `47057739600`은 Gradle lint Metaspace 부족으로 중단됐고 `56d2a09`에서 메모리 상한을 올린 뒤 성공. | 서명과 빌드의 증거. 로그인/Drive의 런타임 성공 증거는 아님. |
| 1.40.4 서명 APK 실행 | 2026-12-03 Google Play Android 36 에뮬레이터의 별도 사용자 데이터 이미지에 APK를 설치해 앱의 [Google 시작 화면](../artifacts/qa/sprache-1.40.4-signed-google-gate.png)과 버튼을 누른 뒤 열린 [Google 계정 입력 화면](../artifacts/qa/sprache-1.40.4-signed-google-account-entry.png)을 캡처. 기존 테스트 설치에 덮어 설치하면 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`이 재현됨. | 에뮬레이터에 계정이 0개라 실제 계정 로그인·Drive 권한 승인·폴더 선택은 미검증. 기존 테스트 데이터는 삭제하지 않았음. |

### 1.40.4 APK의 현재 위치와 설치 주의

- Google Drive 전달 파일: [Sprache 1.40.4 ARM64 APK](https://drive.google.com/file/d/1IOvXjpuDVamca4uw_8Ghrb2JPqomG6Ia/view?usp=drivesdk). GitHub Actions artifact 이름은 `Sprache-1.40.4-registered-signature-arm64`다. Drive 링크의 타 계정 접근 가능 여부는 확인하지 않았다. APK 파일은 저장소에 커밋하지 않았다.
- 크기 **53,374,692바이트**, APK SHA-256 `0bb3fc26c5d38a9070541776076661c86553b5a7ae38849cb705f40c59ebaae`. `apksigner`로 v2 서명과 서명자 1명 확인. 인증서 SHA-1 `EF:1E:2A:C5:22:FC:BF:65:53:DC:35:35:0E:36:04:4F:F3:BC:F3:E2`, SHA-256 `0D:9C:FD:91:41:3F:00:14:5A:9E:5D:BF:F6:40:56:A6:47:A5:F0:F5:17:36:32:3A:EB:FE:44:A5:37:8B:4E:68`.
- 이전에 전달한 1.40.3 APK의 서명 SHA-1은 `F2:2D:09:5B:04:24:DA:E0:7D:51:67:67:24:69:BB:E1:22:45:8B:EC`로 다르다. Android는 서로 다른 서명의 APK를 덮어 설치하지 못한다. 기존 앱 삭제는 로컬 학습 데이터 유실 위험이 있으므로 백업·복구 방법을 확인하기 전에는 설치 성공을 위해 삭제했다고 기록하거나 권하지 않는다.
- 로컬 F2 서명키가 기존 APK 인증서와 일치하는 것을 확인해 [백업 전용 이전 빌드](https://github.com/youkdonghun/Sprache/blob/sprache-data-export-bridge-20261203/docs/android-data-export-bridge-2026-12-03.md)를 별도 브랜치 `sprache-data-export-bridge-20261203`의 `8403e89`에 구현했다. Android 36 에뮬레이터에서 JSON 파일 저장은 확인했지만, **사용자의 기존 설치본에 덮어 설치해 실제 진도를 보존·복원한 검증은 아직 없다.** 이 빌드는 Google 로그인 해결판이 아니며 실제 기기 서명·버전과 백업 파일을 확인하기 전에는 앱을 삭제하지 않는다.
- 이메일로 APK 링크를 전달했지만, 받는 쪽에서 다운로드·설치·Google 로그인·Drive 권한 승인을 완료했다는 회신이나 기기 기록은 없다.

## 남은 작업 — 우선순위

1. **실기기 인증 복구:** 현재 서명 1.40.4 APK를 데이터 보존 경로로 설치하고, Google 계정 선택→권한 승인→Drive 폴더 연결→앱 재시작 후 재연결을 실제 기기에서 검증한다. 실패하면 Android `logcat`의 인증 오류 코드, 설치된 APK의 서명 SHA, Google Cloud Android OAuth 패키지명·SHA 등록 상태를 대조한다. 지금은 실제 성공 여부를 단정할 수 없다.
2. **현행 운영판의 전체 흐름:** Google 필수 상태에서 첫 실행→초등팩 다운로드→문제 정오답·콤보→레슨 완료→출석→다음 날 복습→Drive 동기화/두 번째 기기 복원을 촬영·검증한다. 기존 게스트 영상과 날짜 주입 영상은 각각의 한계가 있다.
3. **콘텐츠 완성:** 그림 없는 536개와 예문 미검수 799개를 교육 기준으로 보강하고, 1,000개 문제 보기·발음·TTS 실패 경로를 기기에서 검수한다. 현재 1,000개는 단어 수 목표를 충족하지만 멀티미디어 완성 수량은 아니다.
4. **시각·접근성·성능:** 슈라의 장기 미방문 반응과 다양한 각도·동작, 실제 효과음과 햅틱, 360/390px 및 큰 글꼴의 하단 버튼, TalkBack, 저사양 실기기의 과목 선택·문제 버튼 지연을 확인하고 필요한 수정·재촬영을 한다.
5. **회귀와 배포 정리:** Flutter 전체 회귀의 남은 프레임워크 예외 4건을 해결하거나 별도 환경에서 원인을 분리한다. 변경을 기본 브랜치에 병합할 때 초등팩 카탈로그 URL을 안정적인 배포 경로로 옮기고 해시·다운로드를 재검증한다. 현재 작업 브랜치가 없어지면 현행 앱의 초등팩 URL이 깨질 수 있다.

## 주요 구현 위치

- Google 진단·재인증: `apps/client/lib/src/integrations/google/google_connection_service.dart`, `apps/client/lib/src/state/connection_state.dart`, `apps/client/lib/src/widgets/drive_connection_gate.dart`
- 초등팩·검증: `language-packs/packs/sprache-en-elementary-1000-2026-12.json`, `language-packs/catalog.json`, `tool/build-language-pack-catalog.mjs`, `apps/client/lib/src/services/language_pack_catalog_service.dart`
- 학습·출석: `apps/client/lib/src/domain/learning_day_policy.dart`, `apps/client/lib/src/domain/daily_queue.dart`, `apps/client/lib/src/domain/active_study_session.dart`
- 슈라 자산: `apps/client/assets/shura/` 및 `apps/client/assets/elementary/pictures/`
- Android 서명·배포 근거: `.github/workflows/android-auth-candidate.yml`, `tool/build-android-release.ps1`, `artifacts/qa/README.md`

이 문서는 **구현·검증·미완료 항목의 인수인계 기록**이다. APK 서명 확인만으로 실제 Google 인증과 Drive 동기화가 해결됐다고 판단하지 않는다.
