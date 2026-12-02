# Android 실행 증거

- `sprache-existing-home-attendance-segments.mp4`: Android 34 `test-android` 에뮬레이터(360×800, 160 dpi)에서 실제 앱을 조작해 녹화한 네 구간을 시간순으로 이어 붙였다. 기존 테스트 설치의 출석 0일 홈, 문제 풀이, 오답 재출제, 슈라의 정답·도장·콤보 반응, 재시작 후 출석 1일과 별 스티커가 보인다.
- 녹화 빌드: 2026-12-02 18:13 KST에 생성한 debug APK, SHA-256 `B48F555739AEBC805540BA7B255897A54191A75AD97D9B35B05A04EAB28CB84D`. 로컬 테스트 데이터다.
- 에뮬레이터가 마지막 문제 후 종료돼 완료 화면의 녹화가 손상됐다. 이어 붙인 영상에는 기기 재시작 구간이 빠져 있으며, 끊김 없는 첫 실행부터 완료·출석까지의 영상이라고 해석하면 안 된다. 완료 뒤 출석이 저장된 것은 재시작 후 홈 화면과 별도 화면 캡처로 확인했다.
- `sprache-attendance-home.png`: 위 재시작 후 출석 화면의 실제 캡처.
- `sprache-clean-install-attendance.png`: APK SHA-256 `9E18CB4042A3154C0EA8D27D7FFF8D2B88FCCACD54E6A4771FFA586BB8512DAD`를 앱 데이터가 없는 에뮬레이터에 설치한 뒤, 홈의 첫 레슨이 실제 `1/3`으로 시작하고 3문제(오답 재출제 시 4문제)를 마친 결과다. 완료 진입 순간 Windows QEMU 프로세스가 `0xc0000005`로 종료됐으나 재시작 후 출석 1일, 35 XP, 별 스티커가 저장된 화면이다. Android 34, 360×800, 160 dpi, 로컬 테스트 데이터.
- 같은 종료가 Android 화면 녹화 사용 여부와 GPU 설정과 무관하게 반복됐다. 따라서 첫 실행 → 레슨 완료 → 출석을 끊김 없이 보여 주는 영상은 확보하지 못했다. 위 연결 영상은 이전 테스트 설치의 검증 기록이며 새 설치 영상으로 대체할 수 없다.
- Android 화면 녹화에는 앱 소리가 포함되지 않는다. 햅틱도 영상으로는 검증할 수 없다.
- `sprache-two-combo-360.mp4`와 `sprache-two-combo-360.png`: 별도의 초기화된 Android 34 에뮬레이터(360×800, 160 dpi)에 최신 debug APK(SHA-256 `CBFB2F6B4EEC832F037F677F67058F42C656D11DB399AC226C85D3F905C6F11B`)를 설치하고 첫 두 문제에 정답을 고른 실제 화면이다. 두 번째 정답에서 `2콤보! 감을 잡았어요`가 한 줄로 표시되고, `+10 XP`가 아래의 독립 배지로 보이며 슈라의 도장 자세와 반짝임이 나온다. 영상은 2콤보 반응까지만 담고 있다. 도장 효과음은 앱의 기본 설정에서 켜지고 번들 WAV에 연결되어 있지만, 이 Android 화면 녹화의 오디오 트랙에는 포함되지 않아 청각 검증 자료로 쓰지 않는다.
- 이후 `artifacts/mobile-first-run-to-attendance.mp4`에서 초기화된 Android 에뮬레이터의 첫 실행부터 3문제 정답, 완료 화면의 30 XP·연속 1일까지 끊기지 않는 화면 녹화를 확보했다. 위의 미완료 녹화 설명은 이전 검증 시점의 기록이다.
- `sprache-next-day-review-attendance.png`: Android 36 `sprache-qa-36` 에뮬레이터에서 첫날 3문제 완료 후 로컬 QA 데이터의 학습 날짜와 복습 예정 시각을 하루 전으로 조정했다. 앱을 다시 열자 홈에 복습 3개가 나타났고, 복습 중 틀린 문제는 재출제됐다. 완료 화면에 연속 2일, 35 XP, 기기 저장 완료가 표시된다. APK SHA-256 `CCF4D4AE599B356951BDAA434EFB19164D7B2AE1883B7F4CA88C82C304E65B61`. 실제 하루가 지난 실사용 자료가 아닌 날짜 조정 검증이다.
- `sprache-mobile-writing-no-desktop-hint.png`: Android 36 에뮬레이터의 `직접 쓰기` 입력 화면이다. 데스크톱용 `Enter`·`Ctrl+Space` 안내가 표시되지 않는다. APK SHA-256 `790593C833A8C29A8A7C40ED8C3357C5BFD431BAEA318A7B3E3766758842AAF8`.
- `apps/client/test/widget/next_day_return_flow_test.dart`: 앱 시계를 주입한 통합 테스트다. 첫날 한 문제를 맞혀 연속 1일을 저장하고 앱을 재시작한 뒤, 다음 날 홈의 복습 진입부터 쓰기 정답·연속 2일까지 검증한다. 위 Android 캡처의 날짜 조정 방식과 별개의 자동 검증이다.
