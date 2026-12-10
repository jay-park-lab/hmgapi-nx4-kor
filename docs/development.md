# 개발 기본 규칙

이 프로젝트의 코드를 만들고 고칠 때 늘 지키는 규칙입니다. 브랜치·PR 절차는 [`git-flow.md`](git-flow.md), 설계는 [`design.md`](design.md)에 있습니다.

## 성능

**모든 로직은 성능 문제가 없을지 따져서 만듭니다**(2026-11-30 사용자 결정).

이 프로젝트의 코드는 차의 내비(안드로이드 4.4.2, tcc803x, Dalvik)에서 돕니다. 느리고 메모리가 작으며, 훅은 HMG-API가 훅을 건 앱(CarPlay의 DiPO 등) 프로세스 안에서 돌아 느려지면 그 앱이 같이 느려지거나 멈춥니다.

### 반복해서 도는 곳을 먼저 봅니다

- 폰 갱신마다 도는 곳: `CpTurnsFit.near()`·`turn()`, `KorTbt`의 콜백
- 1초 타이머마다 도는 곳: `refresh()`
- 부팅 때 도는 서비스와 상주하는 서비스·감시 루프: `dongle.sh` 6단계, `nochip.sh`의 wifi 폴더 보기
- 관리 앱의 화면 갱신, 관리 앱을 열 때마다 도는 `status.sh`(외부 명령 수, `pm`·`ps` 같은 무거운 명령, #82)

### 이런 곳에서 피할 것

- **불필요한 할당:** 갱신마다 문자열 이어 붙이기·새 객체·박싱. 정수로 견줄 수 있으면 정수로 견줍니다(예: `CpTurnsFit`의 `nearType`).
- **셸 스크립트의 불필요한 프로세스:** `$(…)`·파이프·`sleep`·외부 명령. 셸 안의 `read`·`case`·글롭으로 되면 그것으로 합니다.
- **큰 파일을 통째로 읽기**, 같은 것을 되풀이해 읽기
- **락 안에서 오래 걸리는 일**과 동기 Binder 호출
- **끝이나 상한이 없는 루프·폴링:** 간격과 횟수 상한을 둡니다.
- **로그 폭주:** 한도를 둡니다(`DIAG_LOGS_MAX` 같은 것).
- **플래시 쓰기 횟수**

### PR에서

- PR 본문의 "확인" 절 옆에 **성능을 어떻게 따졌는지 한 줄** 적습니다. 예: "갱신마다 도는 `near()`에 정수 비교 한 번과 `now()` 한 번 추가, 할당 없음". 따질 것이 없는 변경(문서 등)은 "해당 없음"입니다.
- 리뷰어도 이것을 봅니다([`reviewer-brief.md`](../.claude/skills/pr-review-cycle/references/reviewer-brief.md) "판단"의 성능 항목). 본문의 한 줄이 실제 코드와 맞는지도 봅니다.

## 테스트

PC 테스트(`sh tests/mod-test.sh`)를 만들고 고칠 때 지키는 규칙입니다([#124](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/124), 2026-12-04 사용자 결정). 테스트를 영역으로 나눈 모습이 다시 한 파일로 엉키지 않고, 새 테스트도 늘 다른 영역과 따로, 그리고 함께(입구가 병렬로) 돌 수 있게 하는 것이 목적입니다. 규칙마다 사람이 지키기를 바라지 않고, 어기면 테스트가 스스로 실패하게 합니다("지키게 하는 장치").

### 돌리기

- `sh tests/mod-test.sh`가 모든 영역을 돌립니다. 영역 목록과 하는 일은 `--list`입니다. 고치는 중에는 `sh tests/mod-test.sh status dongle`처럼 고른 영역만 돌려도 되고, 리뷰·합치기 전에는 모든 영역을 돌립니다.
- `HMGAPI_SRC`에 HMG-API 소스를 주면 빌드와 HMG-API 엔진(PC)의 설치·계획·지우기, 차종 제한(NX4.KOR 260902만)까지 봅니다. `ANDROID_HOME`도 있으면 `hooks.jar`를 진짜로 만들고 곧 회전 그림 판단과 곧 회전 거리, 바이트로 온 차선 읽기(`NearFitTest`), 계기판·HUD에 보내는 것 전체의 출력 지문(`FitSameTest`, #146)도 돌립니다. 이 모드는 HMG-API 1.1.0 이상을 요구하므로 `HMGAPI_SRC`도 v1.1.0 이상이어야 합니다(낮으면 엔진이 설치를 거절하고 테스트가 실패로 알림). 주지 않으면 그 영역(`engine`·`fit`·`build`)을 건너뜁니다.
- 영역은 영역마다 따로 프로세스로, 오래 걸리는 영역부터 한 번에 `NX4_TEST_JOBS`개씩 함께 돕니다(기본: CPU 수, 많아야 6. `NX4_TEST_JOBS=1`이면 하나씩). `--each`는 차례대로 한 번, 거꾸로 한 번 돌려 결과 줄이 같은지 봅니다. `NX4_TEST_ORDER=shuffle`은 띄우는 차례를 섞습니다(알린 `NX4_TEST_SEED`로 같은 차례를 다시 돌림).
- 영역이 끝날 때마다 한 줄(통과·실패, ok 수, 걸린 초)을 내고, 실패한 영역은 그 영역의 출력 전체를 이어 냅니다. 끝에 구간별 걸린 시간(초, ok 수)과 영역별 합, 전체 시간을 내고, 끝 줄은 "모두 통과(ok N개)" 또는 "실패 N개(ok M개)"입니다(건너뛴 것이 있으면 skip 수도). 영역이 끝까지 돌지 않았거나, 같은 이름의 테스트 줄이 둘 이상이거나, 테스트가 도는 동안 저장소 체크아웃이 바뀌었거나, 영역이 끝난 뒤 그 영역이 띄운 프로세스가 남아도 실패입니다(아래 "지키게 하는 장치").
- 테스트 폴더는 영역마다 `TMPDIR`(없으면 `/tmp`) 아래에 따로 만들고 끝나면 지웁니다(`KEEP=1`이면 남기고 경로를 알림).
- 여러 테스트(다른 세션·리뷰어·워크트리)와 손 빌드를 같은 `HMGAPI_SRC`로 함께 돌려도 됩니다. `scripts/build.sh`가 빌드 한 번씩 `HMGAPI_SRC/out/.nx4-kor-build.lock`을 잠그고 다른 빌드는 기다립니다([`design.md`](design.md) "묶음과 라이선스 파일"). 테스트는 고정 `/tmp` 경로에 쓰지 않습니다(정적 검사가 `scripts/*.sh`·`drivers/lib.sh`를 봄).

### 모습

| 파일 | 하는 일 |
|---|---|
| `tests/mod-test.sh` | 입구. 영역 목록 `AREAS`의 영역을 영역마다 따로 프로세스(따로 프로세스 그룹)로, 적힌 차례(오래 걸리는 것부터)대로 한 번에 `NX4_TEST_JOBS`개씩 함께 돌립니다(기본: CPU 수, 많아야 6). 영역이 끝날 때마다 한 줄(통과·실패, ok 수, 걸린 초)을 내고, 실패한 영역은 그 영역의 출력 전체를 이어 냅니다. 끝에 구간 시간과 끝 줄을 냅니다. 결과 줄은 화면 출력이 아니라 영역이 남긴 결과 파일에서 셉니다(실패 뒤 덤프한 출력의 `ok`·`FAIL` 줄이 섞이지 않게). `sh tests/mod-test.sh <영역>...`(고른 영역만, 같은 영역을 두 번 주어도 한 번), `--list`(영역과 하는 일), `--each`(차례대로 한 번, 거꾸로 한 번 돌려 결과 줄을 견줌), `NX4_TEST_JOBS=1`(하나씩), `NX4_TEST_ORDER=shuffle`(띄우는 차례를 섞음. 쓴 씨앗을 알리고 `NX4_TEST_SEED=<수>`로 같은 차례를 다시) |
| `tests/lib.sh` | 공통. 결과 함수(`ok`·`bad`·`check`·`skip`: 화면과, 입구가 돌리면 영역의 결과 파일에 한 줄씩), 영역 시작·구간·끝(`area_begin`·`part`·`area_end`), 가짜 도구(`fake_bin`), 영역에 필요한 것을 그 영역 안에 만드는 함수(`mkstick`·`mkwireless`·`mkpkg`·`mkstatus`·`mkdongle`·`mkengine`·`mkpc`·`mkapk`). 테스트는 두지 않습니다 |
| `tests/mod/<영역>.sh` | 영역 파일. 그 영역의 테스트만 둡니다 |
| `tests/tools/test-rules.py` | 아래 규칙의 정적 검사(`static` 영역이 부름) |

영역 파일은 이 꼴입니다. 둘째 줄의 하는 일은 `--list`가 보여 줍니다.

```sh
#!/bin/sh
# tests/mod/<영역>.sh: <하는 일>(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh <영역>
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin <영역>
part "<구간 이름>"
mkpkg                                    # 필요한 것은 만드는 함수로 이 영역 안에서 만든다
check "<모든 영역을 통틀어 하나뿐인 이름>" '<셸 식>'
area_end
```

- `area_begin`이 그 영역의 테스트 폴더 `$T`(`${TMPDIR:-/tmp}` 아래 `mktemp -d`. 이름에 영역 이름을 넣지 않아 출력에 섞인 경로가 `watch`·`nochip` 같은 낱말 찾기에 걸리지 않음)와 가짜 도구(`$T/bin`)를 만들고, `area_end`가 마지막 구간을 닫고 FAIL이 있으면 종료 코드 1로 끝냅니다.
- `tests/lib.sh`가 쓰는 이름(`T`, `AREA`, `oks`·`fails`·`skips`, `_lib_`로 시작하는 것)은 영역 파일에서 바꾸지 않습니다.

### 코드 경로와 영역

고친 코드가 어느 영역에 속하는지의 표입니다. 그 코드의 테스트는 그 영역 파일에 둡니다. 새 영역은 `tests/mod-test.sh`의 `AREAS`, `tests/mod/<영역>.sh`, 이 표에 함께 더합니다(셋이 다르면 `static` 영역이 실패합니다).

| 영역 | 코드 경로 | 걸리는 시간(혼자 돌 때: `sh tests/mod-test.sh <영역>`)·필요한 것 |
|---|---|---|
| `static` | `mod/mod.json`, `hooks/src/`(소스 검사), `tests/tools/`의 작은 JVM 테스트(`TbtGate`·`TrapBar`·`Iap2Handover`·`Iap2Lanes`·`CpKeyFrame`·`ReconnectTool`), `app/`의 `Report`(`ReportTest`), 저장소의 셸 파일 전체(구문, 맨 `printf`, 고정 `/tmp`, `$VAR` 뒤 한글), 이 테스트 규칙(`tests/`) | 몇 초, `javac` 없으면 JVM 테스트는 skip |
| `install` | `usb/troubleShooter`, `mod/svc/launch.sh`, `mod/svc/env.sh`, `mod/bin/uninstall.sh` | 1분 안 |
| `diag` | `mod/svc/diag.sh` | 1분 안 |
| `status` | `mod/scripts/preun.sh`, `mod/bin/status.sh`의 판정, `mod/svc/lib.sh`, `app/`의 `StatusActivity`가 읽는 판정 | 30초 남짓 |
| `statusguard` | `mod/bin/status.sh`의 HMG-API 부팅 보호 판정 | 10초 안 |
| `statustake` | `mod/bin/status.sh --take`(관리 앱의 재부팅·무선 다시 붙이기 요청), `mod/svc/req.sh` | 20초 안 |
| `nochip` | `mod/svc/nochip.sh` | 20초 안 |
| `dongle` | `mod/svc/dongle.sh` 부팅 때 일(드라이버 걸기, 포트 끄고 켜기, AP 띄우기, 동글 찾기, 순정 자리) | 30초 안 |
| `donglestock` | `mod/svc/dongle.sh` 부팅 때 먼저 올라 있는 `bcmdhd`(순정·이 모드의 다른 드라이버) 내리기 | 20초 안 |
| `donglewatch` | `mod/svc/dongle.sh` 다시 붙는 동글 지켜보기 | 30초 안 |
| `donglenow` | `mod/svc/dongle.sh --now`(관리 앱 [무선 다시 붙이기]의 동글 켜기), `preun.sh`의 동글 부분 | 20초 안 |
| `reconnect` | `mod/svc/reconnect.sh`(관리 앱 [무선 다시 붙이기]: 동글 켜기와 블루투스·AP 껐다 켜기 고르기, 폰 기다림) | 20초 안 |
| `fetch` | `scripts/fetch-busybox.sh`, `scripts/fetch-wireless.sh` | 몇 초 |
| `drivers` | `drivers/`, `scripts/driver-source.sh`, `scripts/build-driver.sh`, `scripts/qemu-dongle-test.sh`, `tests/qemu/`, `.github/workflows/drivers.yml`, `release.yml`의 커널 뼈대 사본 확인 | 1분 안 |
| `engine` | HMG-API 엔진의 훅 계획(`tests/tools/HookPlanCheck.java`, `tests/fixtures/`), HMG-API 판 차례 | `HMGAPI_SRC`, 없으면 skip |
| `fit` | `scripts/build-hooks.sh`, `hooks/src/…/dipo/CpTurnsFit.java`과 그 클래스(`TurnArrow`·`LaneArrows`·`HudList`·`TbtResend`), `tests/tools/NearFitTest.java`, `tests/tools/fitsame/`(`FitSameTest`) | `HMGAPI_SRC`·`ANDROID_HOME`, 없으면 skip |
| `build` | `scripts/build.sh`(묶음, 라이선스, `HMGAPI_SRC` 잠금), 만든 묶음의 HMG-API 엔진 설치·계획·적용·지우기 | `HMGAPI_SRC`, 없으면 skip |

### 규칙

1. **언제 만드나:**
   - 동작을 바꾸면 같은 PR에 그 동작의 테스트를 둡니다.
   - 버그를 고치면 먼저 그 버그로 실패하는 테스트를 둡니다.
   - 테스트를 더하면 고친 곳을 일부러 깨뜨려 그 테스트가 FAIL이 되는지 봅니다. 늘 통과하는 테스트는 두지 않습니다.
2. **어디에 두나:**
   - 위 표에서 고친 코드가 속한 영역 파일 `tests/mod/<영역>.sh`에 둡니다.
   - `tests/mod-test.sh`(입구)와 `tests/lib.sh`(공통)에는 테스트(`ok`·`bad`·`check`·`skip`)를 두지 않습니다.
   - 영역 파일은 위 꼴로 시작하고(`B`, `tests/lib.sh` 읽기, `area_begin <자기 이름>`) `area_end`로 끝납니다.
3. **혼자 돌아야 합니다:**
   - 영역 하나만(`sh tests/mod-test.sh <영역>`) 돌려도, 다른 영역과 어떤 차례로 돌려도, 동시에 함께 돌려도 같은 결과가 나와야 합니다.
   - 다른 영역이 남긴 파일·변수·가짜 도구를 쓰지 않습니다. 영역마다 따로 프로세스와 `$T`라 쓸 수도 없습니다. 필요한 것은 `tests/lib.sh`의 만드는 함수로 그 영역 안에서 만듭니다. 두 영역이 같은 준비를 하면 그 준비를 만드는 함수로 옮깁니다.
4. **자기 자리만 씁니다:**
   - 파일은 영역의 `$T` 안에만 씁니다.
   - 고정 경로(`/tmp/…`, `$HOME`), 저장소 체크아웃(`$B`), `out/`에 쓰지 않습니다.
   - 가짜 도구는 영역의 `$T/bin`에 둡니다(`fake_bin`).
5. **기계 전체를 보지 않습니다:**
   - `ps -A`·`ps ax`로 찾기, `pkill`·`killall`을 쓰지 않습니다. 다른 테스트·다른 작업의 프로세스까지 잡습니다.
   - 띄운 프로세스는 pid 파일로 따라가고, 영역이 끝날 때 거둡니다.
6. **함께 쓰는 것은 잠금으로:**
   - `HMGAPI_SRC` 같은 바깥 경로는 읽기만 합니다.
   - 거기에 쓰는 일(`scripts/build.sh` → HMG-API `mkmodpkg.sh`)은 `build` 영역의 `bld`로만 부릅니다. `build.sh`가 `HMGAPI_SRC/out`을 잠가 함께 도는 다른 빌드와 한 번씩 씁니다(`build.sh` "HMGAPI_SRC 잠금").
   - 포트는 쓰지 않습니다.
7. **시간에 기대지 않습니다:**
   - 맞춰 기다리기는 고정 `sleep` 대신 상한 있는 폴링(줄·파일이 나올 때까지)으로 합니다.
   - 시간 상한 검사는 부하에서도 흔들리지 않게, 기다리는 시간 합의 몇 배로 넉넉히 잡고 까닭을 주석에 적습니다.
   - 입구가 영역을 함께 돌리므로 테스트는 늘 바쁜 PC에서 돈다고 봅니다(고정 `sleep` 뒤에 결과를 보는 테스트는 부하에서 흔들림).
   - 도는 서비스가 읽는 가짜 파일·폴더를 뒤에서 바꿀 때는 한 번에 바꿉니다: 옆 숨은 이름에 다 만든 뒤 `mv`로 놓고, 뺄 때도 `mv`로 숨긴 뒤 지웁니다. 가짜 USB 장치는 `tests/lib.sh`의 `usbdev`(장치 번호까지 함께)·`usbgone`을 씁니다. `rm -rf`나 파일 하나씩 쓰기는 바쁜 PC에서 서비스가 반쯤 된 것(장치 번호 없는 장치 등)을 읽게 합니다.
   - 한 번에 바꿔도 서비스가 여러 파일을 따로 읽는 사이에 바뀌는 것은 막지 못합니다(장치가 빠지는 사이에 `idVendor`는 읽히고 `devnum`은 못 읽음). 차의 sysfs도 같으므로 그런 경합은 서비스 쪽에서 막고(`svc/dongle.sh`의 포트 끄고 켜기 기다림, [#149](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/149)), 그 순간을 일부러 만드는 테스트를 둡니다(`tests/lib.sh`의 `dgnonum`).
   - 서비스가 기다리는 상한(`NX4_RB_WAIT` 등)은 테스트에서 줄이더라도 바쁜 PC에서 가짜 명령이 늦게 떠도 닿을 만큼 둡니다(끝나면 바로 빠지는 기다림이면 길게 둬도 시간이 들지 않음).
8. **인터넷을 쓰지 않습니다:**
   - `curl`·`wget`·`gh`·원격 `git clone` 같은 바깥 받기는 가짜 도구나 `file://` 저장소로 대신합니다.
   - 실제 인터넷이 필요한 확인은 CI 워크플로의 step으로 두고, 테스트는 그 step을 꺼내 가짜 도구로 돌립니다(`drivers` 영역의 "커널 뼈대 사본 확인"처럼).
9. **결과는 `ok`·`bad`·`check`·`skip`으로만 냅니다:**
   - 테스트 이름은 모든 영역을 통틀어 하나뿐이고, 실행마다 같아야 합니다. 나누기 전후 대조, `--each`, 실패 찾기의 열쇠입니다. 이름에 테스트 폴더(`$T`)나 그 아래 경로를 담은 변수, `$$`를 넣지 않습니다(경로를 적으려면 `\$T/…`처럼 글자로). 하위 테스트의 개수는 `$(grep -c '^ok ' $T/…)`처럼 수만 내는 명령 치환(`grep -c`, `… | wc -l`)으로 넣어도 됩니다.
   - 건너뛰면 까닭과 함께 `skip` 줄을 냅니다.
10. **느린 것은 따로:**
    - JVM 컴파일·빌드처럼 오래 걸리는 것은 그것만의 영역(`engine`·`fit`·`build`)에 둡니다. 빠른 영역에는 섞지 않습니다.
    - 영역 시간이 크게 늘면(예: 10초 넘게) PR 본문 확인 절에 적습니다. 영역을 혼자 돌린 `sh tests/mod-test.sh <영역>`의 끝에 나오는 "영역별 합"으로 봅니다(위 표의 시간도 혼자 돌 때. 모든 영역을 함께 돌리면 영역마다 느려져 혼자 돌 때의 두 배 가까이 됨).
    - 영역끼리 함께 돌아도 전체 시간은 가장 긴 영역보다 짧아지지 않습니다. 영역이 (혼자 돌 때) 30초를 크게 넘게 되면 하는 일로 나눕니다(같은 준비는 만드는 함수로 옮김. 예: `status`·`statusguard`·`statustake`·`nochip`, `dongle`·`donglestock`·`donglewatch`·`donglenow`). 새 영역은 `AREAS`에서 걸리는 시간 차례의 자리에 넣습니다(오래 걸리는 것부터 띄움).

### 지키게 하는 장치

- **정적 검사**(`static` 영역의 구간 "v 테스트 규칙", `tests/tools/test-rules.py`): 고치는 중에도 몇 초면 끝납니다.
  - 규칙 2: `AREAS`·`tests/mod/*.sh`·위 표의 영역이 같은지, 영역 파일의 머리(`B`, `tests/lib.sh`, `area_begin <자기 이름>`, `--list`가 읽는 둘째 줄)와 끝(`area_end`), `tests/lib.sh`의 이름을 영역 파일이 바꾸지 않는지, 입구와 `tests/lib.sh`에 테스트가 없는지
  - 규칙 4: 고정 `/tmp/`, `$B` 아래로 쓰기(`> $B/`, `cp`·`mv`·`touch`·`mkdir`·`rm`·`sed -i` … `$B/`). `$B` 아래를 담은 경로 변수(`tests/lib.sh`의 `PKG=$B/mod` 등) 아래로 쓰기도 같습니다. 그런 변수는 `tests/lib.sh`와 그 영역 파일의 대입을 따라 모읍니다(파일마다: 다른 영역의 같은 이름 변수는 `$T` 아래일 수 있음)
  - 규칙 5: `ps -A`·`ps ax`·`pkill`·`killall`
  - 규칙 6: `bld` 밖의 `scripts/build.sh` 호출
  - 규칙 8: `curl`·`wget`, 원격 `git clone`
  - 규칙 9: 테스트 이름(`check`·`ok`·`bad`·`skip`의 첫 인자) 속의 `$T`, `$T`에서 시작하는 경로를 담은 변수(`R=$T/root`처럼 대입을 따라 모음), `$$`
  - 예외는 그 줄 끝에 `# test-rule-ok: R<규칙> <까닭>`(예: `# test-rule-ok: R6 잠금 테스트는 …`, 둘이면 `R4,R6`)을 달 때만 받고, 그 줄에서 적은 규칙만 건너뜁니다(다른 규칙은 그대로 봄). 규칙이나 까닭이 없는 표시, 적은 규칙을 그 줄이 어기지 않는 표시(고친 뒤 남은 표시 등)는 실패합니다. 예외 수는 테스트 이름에 나옵니다(늘리면 그 테스트의 수도 고쳐야 해서 리뷰에서 보임).
  - 검사기가 어김을 잡는지는 같은 구간이 스스로 봅니다. 저장소 사본에 규칙마다 어김을 넣어 검사기가 모두 잡는지, 손대지 않은 사본은 통과하는지 봅니다.
- **입구**: 영역이 `area_end`에 닿지 않고 끝났거나(셸 오류 등) FAIL 줄 없이 종료 코드가 0이 아니면 실패로 셉니다. 영역이 센 수(`area_end`가 남김)와 결과 파일의 줄 수가 다르면(서브셸 안에서 부른 결과 함수처럼 영역이 세지 못한 결과) 실패입니다. 같은 이름의 결과 줄이 둘 이상이면 실패입니다(규칙 9).
- **실행 중 검사**(입구):
  - 체크아웃(규칙 4): 시작할 때와 영역이 끝날 때마다 저장소의 HEAD, `git status` 줄, HEAD와 다른 파일마다의 내용 체크섬, git이 무시하는 빌드 결과(`out/`·`mod/app/`·`mod/bin/busybox`)의 이름과 입구가 시작한 뒤 바뀌었는지(크기가 클 수 있어 체크섬 대신 `find -newer`)를 앞 것과 견줍니다. 바뀌었으면 그 영역과 그사이 함께 돈 영역을 적어 실패로 셉니다(무엇이 바뀌었는지 `<`·`>` 줄로 보임). 테스트가 도는 동안 손으로 고쳐도 걸리므로 그때는 다시 돌립니다. git 체크아웃이 아니면 건너뛰고 그렇다고 적습니다.
  - 남은 프로세스(규칙 5): 영역마다 따로 프로세스 그룹으로 띄우고(`setsid`가 있으면(리눅스) 그것으로, 없으면(맥) `set -m`으로), 영역이 끝난 뒤 그 그룹에 프로세스가 남았으면(2초 기다림) 그 명령을 적고 거두고 실패로 셉니다(영역의 줄도 `실패 … 남은 프로세스`). `set -m`은 bash(맥 `sh`)이거나, 터미널 앞에서 돌거나 터미널이 없을 때만 켭니다(dash의 `set -m`은 터미널 뒤(`sh … &`)에서 입구를 멈춤). 그룹을 따로 둘 수 없으면(`setsid`가 없고 작업 제어를 켜지 못함) 이 검사만 건너뛰고 그렇다고 적습니다.
  - 입구를 멈추면(Ctrl-C, TERM) 도는 영역의 그룹을 거두고 끝납니다.
- **차례**: `sh tests/mod-test.sh --each`가 차례대로 한 번, 거꾸로 한 번 돌려 결과 줄이 같은지 견줍니다(규칙 3, 이름이 실행마다 바뀌어도 여기서 드러남). `NX4_TEST_ORDER=shuffle`은 띄우는 차례를 섞어, 함께 도는 짝이 바뀌어도 같은지 봅니다(실패하면 알린 `NX4_TEST_SEED`로 같은 차례를 다시 돌림). 영역을 나누거나 옮기는 PR에서는 영역마다 혼자 돌린 결과 줄의 합이 전체 실행과 같은지도 봅니다.
- **리뷰**: 리뷰어 지시문 "판단"에 새 테스트가 맞는 영역에 있는지, 이 규칙을 지키는지, 깨뜨렸을 때 실패하는지를 보는 항목이 있습니다.
