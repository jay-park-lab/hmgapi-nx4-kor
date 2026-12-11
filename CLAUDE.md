# NX4 KOR

투싼 NX4 한국 내비(260902) 전용 HMG-API 모드. 사용 안내는 `README.md`에 있습니다.

- 호칭: [`docs/glossary.md`](docs/glossary.md)를 따릅니다. `io.github.jayparklab.nx4kor`는 '상태 화면 앱'이 아니라 '관리 앱'(2026-11-25 사용자 결정), '시험'이 아니라 '테스트'(2026-11-23 사용자 결정)라고 씁니다. 코드·파일 이름(`StatusActivity`, `status.sh` 등)은 그대로 둡니다.
- **구조(2026-11-23 결정. 2.1.0은 2026-11-25 태그만 있고 릴리스 묶음 없음, 2.1.1 정식 2026-11-26, 2.1.2 정식 2026-11-27, 2.2.0 정식 2026-12-10):** "HMG-API + 공식 무선 모드(고치지 않음) + 이 저장소의 NX4 추가분(USB 설치기, 관리 앱, 한국 카플레이 길안내 훅, 2.2.0에서 동글)"입니다.
  - **다른 프로젝트(공식 무선 모드, HMG-API, Korea Projection)에 기여하는 길은 선택지에 넣지 않습니다**(2026-11-25 사용자 결정). 고침과 한국 맞춤은 이 저장소의 모드에 넣습니다. 공식 모드와 같은 훅 지점은 `change`·`observe`로만 겁니다(`replace`로 겹치면 공식 모드가 꺼짐, #17).
  - 한국 카플레이 길안내([#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)): KP의 보정을 `hooks/`로 가져와 공식 모드 옆 DiPO에서 돌립니다(`docs/design.md` "한국 카플레이 길안내"). 그 안의 아이콘·HUD 목록·다시 보내기·차선 그림은 [#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146)부터 이 모드가 새로 쓴 코드입니다.
  - 근거와 역할 표는 [#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38)과 `docs/design.md` "2.1.0 구조"에 있습니다. 2.1.0의 할 일 [#45](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/45)와 첫 차 확인 [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)은 닫았습니다.
  - 다음 판 2.2.0(마일스톤 2.2.0)의 USB Wi-Fi 동글([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48))과 관리 앱 동글 켜기([#60](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/60), 2026-12-05 [무선 다시 붙이기]에 합침)는 끝나 닫았습니다(#48은 2.2.0-beta.7에서 RTL8831BU로 무선 카플레이가 동작해 2026-12-07 닫음). 남은 동글 replug 경합은 [#149](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/149)입니다. 한국 맞춤 목록과 남은 차 확인을 모으던 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)도 닫았고(2026-11-30), 그 뒤 차 확인과 문제는 항목마다 이슈로 남깁니다(아래 "문서 위치").
  - 모드(`mod/`)와 관리 앱 판정은 2.1.0 구조로 바꿨습니다(한국 포크 무선 모드 2.4.5와 `svc/hotspot.sh`를 빼고 관리 앱·`launch` 서비스·`svc/lib.sh`만 남김). USB 설치기(`usb/troubleShooter`, `scripts/build.sh`)도 2.1.0 구조로 바꿨습니다(HMG-API 쪽 일, 공식 무선 모드 설치, 옛 2.0.x 되돌리기, map·적용, PR #52). 2.0.x는 정식 없이 끝냅니다.
  - 2.0.x의 마지막 `release/2.0.4`(`v2.0.4-beta.1`)는 `main`에 합치지 않고 지웠습니다.
- 관리 앱은 지금 UI를 그대로 둡니다(사용자 결정). 예외로 결과 화면 제목 줄 왼쪽 위의 `<`는 차 화면 맨 위 시스템 줄의 `<`와 겹쳐 뺐습니다(2026-11-27 사용자 결정).
  - 예외 둘째(2026-12-03 사용자 결정): [USB 진단 기록 모으기]는 문구 한 줄 창 대신 설치 진행 화면과 같은 화면(단계·막대·%·경과 시간)으로 보입니다. 모으는 동안 회색 안내 "끝날 때까지 USB를 빼지 마세요"를 두고, 끝나면 시안 표시 줄 "이제 USB를 빼도 됩니다"와 저장한 폴더·걸린 시간을 보입니다. [닫기]는 두고, 닫아도 결과 화면 버튼 위 띠가 진행과 결과를 알립니다(`docs/design.md` "관리 앱").
  - 예외 셋째(2026-12-04 사용자 결정, [#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)): 결과 화면 [지금 재부팅] 바로 위에 [무선 다시 붙이기] 버튼을 둡니다. 2026-12-05 [동글 켜기]를 이 버튼에 합쳤습니다(사용자 결정 "내비가 누른 때 고름", PR #145). 공식 무선 모드가 프로젝션 AP를 요청한 내비와 칩 없이 동글로 무선을 쓰는 내비에서 보이고(동글 드라이버가 없는 묶음에서 Wi-Fi 부품이 없거나 다른 Wi-Fi 패키지가 Wi-Fi를 쓰면 숨김), 누를 때만 돕니다(자동으로 돌지 않음). 동글 쪽이 서지 않은 동글 차면 동글을 켜고(블루투스는 둠), 그 밖이면 블루투스와 무선 연결용 Wi-Fi를 껐다 켭니다. 공식 모드의 ★ 버튼 같은 다른 입구는 건드리지 않습니다(`docs/design.md` "무선 다시 붙이기").
  - 예외 넷째(2026-12-07 사용자 결정): [USB 진단 기록 모으기]를 누르면 먼저 확인 창([모으기]·[취소])을 띄웁니다. 잘못 누르면 끝날 때까지 1분 30초쯤 기다려야 해서입니다. 이미 도는 진단이나 아직 보지 않은 결과(지난 부팅의 것 포함)는 묻지 않고 그 화면을 엽니다.

## 문서 위치

| 경로 | 내용 |
|---|---|
| `README.md` | 2.2.0 소식, 대상 차·필요한 것, 설치, 문제가 생기면, 상태 확인(관리 앱), 설정, 알아 두실 점(NEMESIS), 삭제, 무엇으로 되어 있나(구조), 만들기와 테스트, 지난 판 |
| `docs/design.md` | 2.1.0 구조, 모드 구성, 관리 앱(판정 차례·재부팅 요청), 설치기, 다른 패키지·모드와 함께 쓸 때, 차에서 확인할 것 |
| `docs/flow.md` | 2.1.0 처리 흐름 그림(mermaid): 누가 무엇을 하나, USB 설치·업데이트, 재부팅 뒤 무선 연결, 관리 앱, 지우기. `design.md`의 요약 |
| `docs/hook-map.md` | NX4 훅 맵(393점): 종류별 수, 훅을 걸 수 있는 것(메서드·생성자만, AIDL 인터페이스 메서드는 안 됨), 같은 메서드에서 `change`·`observe`의 before가 `replace`보다 먼저 돎(after는 거꾸로), `replace` 겹침은 선언으로 판정(공식 모드 `replace`는 순정 내비, 이 모드 `change`는 DiPO), 공식 무선 모드 41곳과 이 모드 15곳, 메서드·생성자 211곳 중 직접 훅 대상 81곳(공개 소스·실차 기록 근거 링크)·추가 확인 76곳·걸 수 없음 54곳 |
| `docs/troubleshooting.md` | 차에서 설치하다 문제가 생길 때(설치기·관리 앱 문구별 할 일, 부팅 보호, 되돌리기, 남길 기록) |
| `docs/emulator-test.md` | 에뮬레이터에서 관리 앱 테스트(SDK·AVD 준비, 시나리오, [지금 재부팅] 흐름, 이 테스트가 보지 않는 것) |
| `docs/qemu-dongle-test.md` | QEMU에서 USB Wi-Fi 동글 테스트: 같은 판(3.18.24) 커널을 QEMU virt용으로 빌드해 우리 드라이버·패치를 올리고 PC에 꽂은 동글을 넘김. 보는 것·못 보는 것, 돌리기(`scripts/qemu-dongle-test.sh`, `tests/qemu/`), 결과(국가 코드 없이는 5GHz AP가 서지 않음) |
| `docs/development.md` | 개발 기본 규칙(성능: 모든 로직은 성능 문제가 없을지 따져서 만들기, PR 본문에 성능 한 줄. 테스트: 입구 `tests/mod-test.sh`·공통 `tests/lib.sh`·영역 파일 `tests/mod/<영역>.sh`의 모습, 코드 경로와 영역 표, 규칙 1~10, 지키게 하는 장치(`static` 영역의 `tests/tools/test-rules.py`, 입구의 실행 중 검사(체크아웃 비교·남은 프로세스), `--each`, `NX4_TEST_ORDER=shuffle`). 입구는 영역을 한 번에 `NX4_TEST_JOBS`개씩 함께 돌림) |
| `docs/glossary.md` | 용어: 무엇을 어떻게 부르는지(관리 앱, 테스트), 그 까닭과 예외 |
| `docs/git-flow.md` | 브랜치 전략(Git Flow) 규칙, 흐름(작업마다 워크트리), 강제 장치 |
| `drivers/README.md` | USB Wi-Fi 동글 드라이버(#48, RTL88x2BU·RTL8831BU): 순정 HAL 자리(`bcmdhd`)에 맞추는 방법, 보호 패치, RTL8831BU 빌드 맞춤, 두 드라이버와 자리 하나, 커널 준비(kernel.org 3.18.24 뼈대 + 현대모비스 GPL 공개 내비 커널 소스 + 차 설정에 맞춘 defconfig), 커널 소스 자산(릴리스 `src-mobis-avnt5w-r9`, `--src-asset`), Docker 빌드(`scripts/build-driver.sh`, CI `.github/workflows/drivers.yml`), 바깥 자료와 출처·라이선스(GPL-2.0). 차에 넣을 `.ko`는 CI(리눅스 x86) 것만(맥 에뮬레이션 빌드는 확인용) |
| GitHub 이슈(`gh issue list`) | 정하지 않은 것(라벨 `결정 필요`), 차에서 확인할 일(`차 확인`), 릴리스 일(`릴리스`). 결정을 기다리는 일과 이후 할 일은 모두 여기 |
| `docs/release.md` | 태그로 도는 배포 워크플로(`.github/workflows/release.yml`), 배포 키 secret, `production` 환경, 키 백업, 유출 위험 |
| `usb/README.txt` | USB 설치기 안내 |
| `NOTICE.md` | 바탕 프로젝트와 라이선스 고지 |

- 설계·테스트 문서는 `docs/`에 둡니다. 새로 만들면 위 표와 `README.md`의 "만들기와 테스트" 표에 함께 적습니다.
- 동작을 바꾸면 같은 변경에서 해당 문서도 고칩니다.
- 정하지 않은 일(사용자의 결정을 기다리는 안, 지원할지 정하지 않은 판 등)과 이후 할 일은 GitHub 이슈로 관리합니다(`gh issue create --label "결정 필요"` 등). 저장소 문서에는 따로 목록을 두지 않고 이슈 링크(`[#번호](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/번호)`)로 가리킵니다. 이슈에는 지금 상태, 정할 것, 아는 선택지, 근거(문서·코드·PR)를 적습니다. 정해지면 결정·날짜·반영한 PR을 이슈에 적고 닫습니다. 정하지 않기로 하면 그 이유를 적고 닫습니다. 예전 `docs/open-issue.md`의 OI-1~10은 #13~#22로 옮겼습니다.
- 해야 할 것이 정해진 확인 목록(예: `docs/design.md` "차에서 확인할 것")은 그 문서에 그대로 둡니다. 확인 결과는 그 항목을 맡은 이슈에 적고(닫힌 이슈면 그 이슈에 댓글로), 맡은 이슈가 없으면 `차 확인` 라벨로 새 이슈를 엽니다. 차에서 문제가 다시 나면 맡은 이슈를 다시 열고, 맡은 이슈가 없는 문제는 `bug` 라벨로 새 이슈를 엽니다. 결과를 한곳에 모으는 묶음 이슈는 두지 않습니다(전에 모으던 #48·#64는 닫음). 결과로 무엇을 할지 정해야 하면 `결정 필요` 이슈를 엽니다.

## 스킬

| 스킬 | 하는 일 |
|---|---|
| `pr-review-cycle` (`.claude/skills/pr-review-cycle/`) | Git Flow 규칙대로 커밋·푸시 → PR → 리뷰 서브에이전트 리뷰 → 수정·답글·재리뷰 반복 → merge commit 으로 합치기·태그 → 브랜치 정리 |

## 개발 기본 규칙

[`docs/development.md`](docs/development.md)의 규칙을 따릅니다(성능: 모든 로직은 성능 문제가 없을지 따져서 만들고, PR 본문에 성능 한 줄을 적습니다. 테스트: 고친 코드의 영역 파일 `tests/mod/<영역>.sh`에 두고, 영역은 혼자 돌며 자기 `$T`에만 쓰고, 다른 영역에 기대지 않습니다. 어기면 `static` 영역이 실패합니다).

## 브랜치 (Git Flow, 반드시 지킴)

[`docs/git-flow.md`](docs/git-flow.md)의 규칙을 따릅니다. 어기면 피해가 큰 것만 여기에 한 줄씩 적습니다.

- **작업은 워크트리에서 시작합니다:** `git fetch origin`, `git worktree add --no-track -b feature/<주제> .claude/worktrees/<주제> origin/develop` 뒤 `EnterWorktree`의 **`path`**로 들어갑니다(`name`으로 만들지 않습니다: `main`에서 규칙에 맞지 않는 브랜치가 생김). 메인 체크아웃은 `develop`에 두고 고치지 않습니다.
- **새 작업 브랜치는 늘 `origin/develop`에서 시작합니다**(예외는 `hotfix/`의 `origin/main`뿐). `release/<판>`에서 시작하는 `feature/`는 만들지 않습니다.
- `main`·`develop`에 직접 커밋·푸시하지 않습니다. PR의 `--base`는 `feature/` → `develop`, `release/`·`hotfix/` → `main`과 `develop`입니다.
- **판 번호**(`mod/mod.json` `version`, `app/AndroidManifest.xml` `versionName`·`versionCode`)는 `release/`·`hotfix/`에서만 바꿉니다. 베타는 `-beta.<n>`을 붙이고, `versionCode`는 지금까지 낸 묶음(`v2.*` 태그) 중 가장 큰 값보다 1 크게 합니다.
- 로컬 `develop`·`main`·`release/*`를 `git fetch origin <브랜치>:<브랜치>`로 옮기지 않습니다(다른 트리에 열린 브랜치면 그 트리가 어긋납니다).
- 커밋·푸시·PR·태그는 사용자가 시킬 때만 합니다.

## 저장소 밖 경로

- Android SDK, 서명 키, HMG-API 소스 같은 PC 경로는 코드와 문서에 기본값으로 적지 않습니다.
- PC 스크립트는 `scripts/local-env.sh`(`nx4_env`, `nx4_need`)로 저장소 맨 위 `.env.local`(git 제외)에서 읽고, 값이 없으면 멈춥니다. 명령 앞에 준 값이 `.env.local`보다 앞섭니다.
- 새 경로 변수는 `.env.example`에 설명과 함께 더합니다.
- 워크트리에는 `.env.local`이 없습니다. 메인 체크아웃의 것을 명령 앞에 `NX4_ENV_FILE=<메인 체크아웃>/.env.local`로 가리킵니다. 주지 않으면 빌드 스크립트는 멈추고 `tests/mod-test.sh`는 빌드·HMG-API 엔진 시험(`engine`·`fit`·`build` 영역)을 건너뜁니다.
- `tests/mod-test.sh`는 `.env.local`에서 `HMGAPI_SRC`·`ANDROID_HOME`만 읽고(`ANDROID_HOME`은 `hooks.jar`를 진짜로 만들 때), 시험이 부르는 스크립트는 `.env.local`을 읽지 않게 합니다(`NX4_ENV_FILE=`).
