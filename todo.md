# TODO

## 유료 순간 고치기 (2026-12-27, 빌드 · 시뮬레이터 확인 전)
- [x] 일어나지 않은 비율 한 줄은 무료로: 출차 기록 맨 위, 그리고 "일어나지 않았다" 로 내보낸 직후 주차장 맨 위 띠(판가름 난 걱정 3개부터)
- [x] 무료 칸이 다 찼을 때 Pro 안내에 돈 안 내는 길: 꺼낼 때가 된 걱정 먼저, 없으면 가장 오래 세워 둔 걱정 일찍 꺼내기
- [x] Pro 안내 머리말을 들어온 문턱(칸 · 시간 지정 · 인사이트)에 맞게, 어디서 열렸는지 통계에 남김(`paywall_shown:<계기>`)
- [x] Pro 새 기능: 이번 주 돌아보기, 계획으로 적은 한 걸음 챙기기(완료 표시), 자꾸 돌아오는 걱정(다시 주차 3번부터)에 한 걸음 권하기
- [x] LeeoKit 3.100.2 → 4.2.1
- [ ] 빌드 · UI 시험(`FreeLimitTests`) 통과 확인
- [x] CloudKit 스키마: `CD_Worry` 에 `CD_actionDoneAt`(날짜) · `CD_actionStep`(글, 그동안 빠져 있었다)을 콘솔에서 더하고 프로덕션에 올림 (2026-12-27)
- [x] 무료 체험은 이번에 넣지 않는다(2026-12-28 결정). 비율 한 줄이 무료 맛보기 노릇을 하고, 연 구독 첫 해 할인과 함께 둘 수 없다. Pro 안내 유입 통계(`paywall_shown:<계기>`)가 쌓이면 다시 본다
- [x] 스토어 설명의 인사이트 문단을 25개 언어에서 고침(비율은 무료, Pro 는 그 뒤)
- [ ] 다음 배포 때: 스크린샷의 출차 기록 화면 다시 찍기(맨 위 비율 한 줄). 2026.52.1 은 지금 그림으로 낸다

## 앱 잠금 · 아이폰 위젯 (2026-12-23, 시뮬레이터에서 확인 · 실기기 확인 안 함)
- [x] 앱 잠금(무료): 설정에서 켜면 돌아올 때마다 Face ID · Touch ID · 기기 암호로 연다. 앱 전환 화면도 가린다
- [x] 아이폰 위젯(무료): 홈 화면 작은 크기 · 잠금 화면 3종. 주차된 수와 출차 시각만, 걱정 글은 담지 않는다
- [ ] 실기기: 잠금 켜기/끄기, 출차 게이트 · 시트가 열린 채 잠길 때, 잠금 화면 위젯 모습
- [ ] 첫 배포 전: App Group `group.com.devkoan.worryparking` 과 위젯 앱 ID 가 서명에 등록되는지(실기기 · 아카이브 빌드로)

## 완료
- [x] GitHub public 레포 생성 및 초기 커밋/푸시
- [x] 한국어 현지화 (Localizable.xcstrings, InfoPlist.xcstrings, StoreKit 설명)
- [x] 온보딩에 실제 사용 예시 페이지 추가 (적기 → 주차 → 출차)
- [x] GitHub Pages 소개 페이지 + 개인정보 처리방침 (docs/), `AppConfig.privacyURL` 교체, README 링크
- [x] 언어별 지원 페이지·개인정보 처리방침 (docs/ko, docs/en), 앱 내 링크 언어별 연결
- [x] 온보딩: 작동 원리+연구 근거 페이지, 실제 걱정 주차 체험, 체험·첫 출차 피드백(기기에만 저장, 출차 기록에 표시)
- [x] App Store 설명 문구 ko/en (`AppStore/metadata/`)
- [x] 앱스토어 스크린샷 5장 × ko/en (6.5" 1242×2688) — `AppStore/capture_screenshots.sh`로 재생성

## 출시 전
- [ ] App Store Connect에 구독 그룹/상품 생성 (한국어 표시 이름/설명 포함)
- [ ] App Store Connect 현지화별 지원 URL·개인정보 처리방침 URL 입력 (README 표) + 개인정보 라벨 "데이터 수집 안 함"
- [ ] 출시 후 소개 페이지의 "출시 예정" 배지를 App Store 링크로 교체
- [ ] App Store Connect에 메타데이터(`AppStore/metadata/`) 입력 · 스크린샷 업로드 (`docs/screenshots/` — DeployBar 가 배포 때 올림)
- [ ] 새 온보딩(작동 원리·체험 단계)이 반영되도록 스크린샷 재캡처 검토
- [x] 다국어 22개 추가(en-GB, zh-Hans, zh-Hant, ja, ru, es, de, fr, it, pt-BR, th, vi, cs, da, el, fi, id, nb, nl, pl, sv, tr) — 앱 문자열 · 스토어 문구 · docs/<언어>/ · 릴리즈노트 · AppStore/metadata
- [x] Mac에서 24개 언어 스크린샷 캡처·합성(`AppStore/capture_screenshots.sh`) 후 한·중·일·태국어 글꼴과 긴 문구 줄바꿈 확인
- [ ] Xcode 빌드로 22개 언어 문자열 확인, DeployBar 다국어 게이트(LOCALIZATION_GATE=strict) 확인

## 아이폰 듀오 대응 (2026-10-30, LeeoKit 3.26 Fold · 듀오 시뮬레이터 빌드 성공)
- [x] 루트(`RootView`)에 `.foldAware()` 한 번. 시트 · 알림창이 접힌 선을 비킨다
- [x] 펴면(세로 고정 앱이라 세로) 아래 판은 주차장 · 설정, 위 판은 출차 기록(`MainTabView` 의 `foldTab`). 주차해 두는 쪽 | 그 걱정이 어떻게 됐는지
- [x] 출차 기록은 늘 위 판이라 펼친 탭 막대에는 주차장 · 설정만. 출차 기록 탭에서 펴면 주차장으로 옮긴다
- [x] 탭 막대 자리(`.foldTabBarRoom()`)는 주차장 · 설정의 NavigationStack 안에 건다. 판 밖에 걸면 '걱정 주차하기' 버튼이 막대 밑에 깔린다
- [x] 탭 구조를 그대로 두고 `FoldSplitView` 로 나눠, 펴고 접어도 보던 주차장 · 시트가 남는다
- [x] 출차 게이트(fullScreenCover) · 온보딩은 `.foldConfined()` (아래 판에만)
- [x] 툴바 글자 버튼에 아이콘: Cancel · Done · Later · Not now (문자열은 그대로라 번역 추가 없음)
- [ ] 실기기 · Xcode 27.1 빌드로 펼친 화면 확인 (27.0 빌드는 듀오에서 호환 틀로 뜬다)
- 확인 방법: 듀오 시뮬레이터에 `-FoldPretend` 로 실행하면 펼친 배치, 인자 없이 실행하면 지금 화면 그대로
