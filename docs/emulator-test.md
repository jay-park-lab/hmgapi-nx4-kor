# 에뮬레이터 테스트 (관리 앱)

Android 에뮬레이터에서 NX4 KOR 관리 앱(`io.github.jayparklab.nx4kor/.StatusActivity`)을 실제로 띄워, 상태마다 화면이 맞게 나오는지와 [지금 재부팅] 버튼이 root 쪽 답에 맞게 안내하는지 봅니다.

차에서는 root 쪽 스크립트가 `/data/local/tmp/nx4-kor-*.txt`를 쓰고 앱은 그 파일만 읽습니다. 이 시험은 그 파일을 손으로 만들어 넣습니다. 그래서 **앱 화면과 앱·root 사이 파일 약속**을 보고, root 쪽 스크립트·HMG-API·Wi-Fi는 보지 않습니다(그쪽은 `tests/mod-test.sh`).

| 파일 (`/data/local/tmp/`) | 차에서 쓰는 쪽 | 시험에서 넣는 것 |
|---|---|---|
| `nx4-kor-status.txt` | `mod/bin/status.sh` | `tests/emu/scen.sh` |
| `nx4-kor-progress.txt` | USB 설치기 (설치 진행, 형식은 `mod/svc/lib.sh` `PROG`) | `tests/emu/scen.sh` |
| `nx4-kor-notice.txt` | 알림(2.0.x 서비스·USB 설치기) | `tests/emu/scen.sh hint` |
| `nx4-kor-hint.txt` | 2.0.x 서비스(`hint_write`). 2.1.0에는 쓰는 곳이 없고 앱은 그대로 읽음 | `tests/emu/scen.sh hint` |
| `nx4-kor-reboot-result.txt` | `mod/bin/status.sh --take` (서비스 `req`, [지금 재부팅]을 누를 때 한 번 돎, #82) | `tests/emu/watch.sh answer <code>` |

앱이 쓰는 파일은 앱 폴더에 있습니다.
- `files/reboot.req`: [지금 재부팅] 요청(`<요청 id> <boot_id> <부팅 뒤 초>` 한 줄). 차에서는 쓴 뒤 `hmgapid service-start req`를 부릅니다. 에뮬레이터에는 `hmgapid`가 없어 부르지 않고 답을 기다리므로 `watch.sh answer`가 답합니다.
- `files/features.txt`: 순정 기능 목록(#82). 차에서 `launch`를 부르기 앞에 부팅마다 한 번 씁니다. 에뮬레이터에는 `hmgapid`가 없어 쓰지 않습니다.
- `files/diag.req`의 첫 줄은 수집 요청 번호입니다. 둘째 줄에는 앱이 같은 부팅의 요청을 이어받을 때 쓰는 부팅 ID와 경과 시간(ms)이 있습니다.

USB 진단 기록의 결과 파일 `/data/hmgapi/public/nx4-kor-diag.txt`(차에서는 `mod/svc/diag.sh`가 씀)는 `tests/emu/diag.sh`가 넣습니다. 이 스크립트는 `diag.req`도 넣어, HMG-API가 없는 에뮬레이터에서 앱이 그 요청을 이어 보이게 합니다.

## 준비 (처음 한 번)

Android SDK 위치는 코드에 기본값이 없습니다. 저장소 맨 위 `.env.local`의 `ANDROID_HOME`에 적으면(`.env.example` 참고) `scripts/build-app.sh`와 `tests/emu/` 스크립트가 읽습니다. 아래에서 손으로 치는 명령은 셸에도 같은 값을 둡니다.

```sh
export ANDROID_HOME=<Android SDK를 둘 폴더>
```

### 1. JDK

JDK 21(Temurin)로 확인했습니다. **JDK 21에서는 build-tools 37 이상이 필요합니다.** build-tools 34의 d8(8.2.2)은 `StatusActivity`의 안쪽 클래스를 변환하다 NullPointerException으로 멈춥니다. `build-app.sh`는 설치된 build-tools 중 가장 높은 판을 고릅니다.

### 2. Android SDK

`cmdline-tools`만 받아 `sdkmanager`로 나머지를 설치합니다. 내려받을 파일 이름은 <https://developer.android.com/studio>의 "Command line tools only"(macOS)에서 확인합니다. 2026-11-19에는 `commandlinetools-mac-15641748_latest.zip`이었습니다.

```sh
mkdir -p $ANDROID_HOME/cmdline-tools
curl -sS -o /tmp/cmdline-tools.zip https://dl.google.com/android/repository/commandlinetools-mac-15641748_latest.zip
unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools-unz
mv /tmp/cmdline-tools-unz/cmdline-tools $ANDROID_HOME/cmdline-tools/latest

yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --sdk_root=$ANDROID_HOME --licenses
$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --sdk_root=$ANDROID_HOME \
  "platform-tools" "emulator" "build-tools;37.0.0" "platforms;android-19" \
  "system-images;android-24;default;arm64-v8a"
```

- `platforms;android-19`: 앱 빌드용(`build-app.sh`가 `android.jar`를 씀).
- `system-images;android-24;default;arm64-v8a`: 에뮬레이터 이미지. 앱은 API 19(Android 4.4)를 대상으로 빌드하지만, API 19 이미지는 32비트 ARM·x86뿐이라 Apple Silicon Mac에서 돌지 않아 arm64 이미지(Android 7.0)를 씁니다. Google Play가 없는 `default` 이미지라 `adb root`가 됩니다.
- 다 받으면 약 4.8GB입니다.

### 3. AVD(가상 기기) 만들기

```sh
echo no | ANDROID_SDK_ROOT=$ANDROID_HOME $ANDROID_HOME/cmdline-tools/latest/bin/avdmanager create avd \
  -n nx4kor -k "system-images;android-24;default;arm64-v8a" --force
```

`~/.android/avd/nx4kor.avd/config.ini`에서 아래 값을 바꿉니다(없는 줄은 끝에 더함).

```ini
hw.lcd.width=1920
hw.lcd.height=720
hw.lcd.density=240
hw.initialOrientation=landscape
hw.gpu.enabled=yes
hw.gpu.mode=auto
hw.keyboard=yes
showDeviceFrame=no
```

- 1920x720 가로는 NX4 내비 화면 크기입니다.
- 밀도 240(앱 아래 줄에 "밀도 1.5"로 보임)은 어림값입니다. 차에서 관리 앱 화면 아래 줄의 "화면 …(밀도 …)"를 보고 다르면 맞춥니다.
- `hw.gpu.mode=swiftshader_indirect`는 에뮬레이터 37.2가 받지 않고 `auto`로 바꿉니다.

### 4. 시험용 앱 빌드

시험용 서명 키로 빌드합니다. 명령 앞에 준 `NX4_APP_KEYS`가 `.env.local`의 배포용 키 폴더보다 앞섭니다. 키 폴더가 비어 있으면 `build-app.sh`가 새 키를 만듭니다.

```sh
NX4_APP_KEYS=<시험 키 폴더, 예: /tmp/nx4-kor-test-keys> sh scripts/build-app.sh
```

> ⚠️ `build-app.sh`는 언제나 `mod/app/NX4KOR.apk`에 씁니다. 시험이 끝나면 **배포용 키로 다시 빌드한 뒤** `scripts/build.sh`로 묶습니다. 시험 키로 서명한 앱을 차에 올리면, 다음 업데이트를 배포용 키로 서명했을 때 Android가 업데이트를 받지 않습니다.

## 에뮬레이터 켜기 (매번)

```sh
ANDROID_SDK_ROOT=$ANDROID_HOME $ANDROID_HOME/emulator/emulator -avd nx4kor -no-snapshot -no-boot-anim -no-audio > /tmp/nx4kor-emulator.log 2>&1 &

ADB=$ANDROID_HOME/platform-tools/adb
$ADB wait-for-device
until [ "$($ADB shell getprop sys.boot_completed | tr -d '\r')" = 1 ]; do sleep 2; done

$ADB root
$ADB wait-for-device
$ADB shell setenforce 0
$ADB install -r mod/app/NX4KOR.apk
```

- `adb root`: 시험 파일을 `/data/local/tmp`에 넣고, 앱 폴더의 `reboot.req`를 읽으려면 root가 필요합니다.
- `setenforce 0`: Android 7은 adb로 넣은 `/data/local/tmp` 파일을 앱이 SELinux 때문에 읽지 못합니다. 그래서 에뮬레이터에서는 SELinux를 끕니다. **차에서 앱이 이 파일을 읽을 수 있는지는 이 시험이 보지 않습니다.**
- 부팅할 때마다 `adb root`와 `setenforce 0`을 다시 합니다.
- `adb install -r`이 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`로 실패하면 AVD에 다른 키로 서명한 앱이 남아 있는 것입니다. `$ADB uninstall io.github.jayparklab.nx4kor`로 지운 뒤 다시 설치합니다(앱 폴더의 테스트 파일도 함께 지워짐).

## 관리 앱 시나리오

```sh
for s in ready connected reconnect reconnectdg installing reboot failed nowireless nowifipart dongleoff donglegone nocar nobb hint bootguard bootguard2; do
  sh tests/emu/shot.sh $s
done
```

`shot.sh`는 `scen.sh <시나리오>`로 파일을 넣고, 앱을 끈 뒤 다시 열고, 2초 기다렸다가 `out/emu/<시나리오>.png`를 찍습니다(`OUT=<폴더>`로 바꿀 수 있음). 바로 찍으면 앱이 그리기 전이라 런처가 찍힙니다.

결과 화면은 순정 설정 상세 화면 모양입니다([`design.md`](design.md) "관리 앱").

- 위 제목 줄: 가운데 "NX4 KOR 2.0.0"만(앱 안 `<`는 2026-11-27에 뺌. 닫기는 뒤로 키)
- 왼쪽 칸: 요약 3줄(흰 제목, 회색 값)과 "자세히" 표, 맨 아래 확인 시각·앱 판·화면 크기 줄
- 오른쪽 칸: 판정과 안내, 맨 아래 [지금 재부팅] 블록(시안 글자)

아래 "볼 것"은 오른쪽 칸 기준입니다.

| 시나리오 | 넣는 것 | 볼 것 |
|---|---|---|
| `ready` | `verdict=ready`, 진행 100% | 시안 세로 표시와 시안 글자 "무선 카플레이·안드로이드 오토 준비됨."(띠 없음), [지금 재부팅]. 왼쪽 칸에 설치 "끝남", 무선 Wi-Fi "켜짐(HMG-API)", 폰 연결 "지금 연결된 폰 없음", "자세히" 표(공식 무선 모드 "2.2.0, 켜짐", 한국 카플레이 길안내 "켜짐"(#71), 무선 연결용 Wi-Fi "켜짐") |
| `connected` | `cp_conn=1`, `verdict=connected` | 시안 표시와 시안 "무선 카플레이 연결됨", 왼쪽 칸 폰 연결 "카플레이 1대 연결됨" |
| `reconnect` | `connected`와 같고 `rc_btn=yes`(#122) | `connected` 화면에 [지금 재부팅] 바로 위 [무선 다시 붙이기](보조). 누르면 확인 창(제목 "무선 다시 붙이기", "통화 중이면 통화가 끊깁니다", [다시 붙이기]·[취소]) 뒤 "블루투스와 무선 연결용 Wi-Fi를 껐다 켜는 중입니다…(1분쯤)"와 꺼진 버튼. 결과는 `files/reconnect.req`의 id로 `/data/local/tmp/nx4-kor-reconnect-result.txt`(`id=… boot=… code=ok cp=23`)를 넣어 "무선 카플레이가 다시 붙었습니다(23초)."를, `code=nocp`면 노란 띠로 아이폰 블루투스 안내를 봄. 240초 동안 결과가 없으면 "결과를 받지 못했습니다" |
| `reconnectdg` | `reconnect`와 같고 칩 없이 동글로 씀(`chip=no`, `dongle_on=rtl8831bu`, `dongle_btn=yes`, `rc_btn=yes`, PR #145 리뷰 3) | 오른쪽 칸 아래 버튼 셋([USB 진단 기록 모으기]·[무선 다시 붙이기]·[지금 재부팅]). [무선 다시 붙이기]의 확인 창이 동글 켜기까지 말하는지("USB Wi-Fi 동글이 아직 켜지지 않았으면 동글을 켜고, 켜져 있으면 블루투스와 무선 연결용 Wi-Fi를…", "1~3분", 2026-12-05 [동글 켜기]를 합침), 누른 뒤 "무선 연결을 다시 붙이는 중입니다…(1~3분)"와 꺼진 버튼. 버튼 위 안내 띠가 나와도, 결과(`code=nocp way=bt`, 노란 띠 세 줄)를 넣어도 판정 "무선 카플레이 연결됨"이 가려지지 않는지 |
| `installing` | 진행 `pct=55`, `step=3/5`, `state=run` | 결과 화면 대신 설치 진행 화면(가운데 정렬): "NX4 KOR 2.0.0 설치 중", "단계 3/5 · map을 확인하는 중입니다", 시안 막대 55%, 시안 "55%"와 회색 "경과 2분 02초", 회색 "보통 5분 안에 끝납니다 …", 맨 아래 [닫기] 블록 |
| `reboot` | `verdict=reboot` | 노란 띠 "[지금 재부팅]을 눌러 내비를 재부팅해 주세요." |
| `failed` | `verdict=failed`(설치기가 쓴 실패 문장), `hookmap=mismatch` | 빨간 띠(설치기 문장), 왼쪽 칸 설치 "안 됨(오른쪽 안내를 보세요)" |
| `nowireless` | `verdict=nowireless`, `wm=no` | 빨간 띠 "공식 무선 모드(Wireless CarPlay + Android Auto)가 설치되어 있지 않습니다 …", 표의 공식 무선 모드 "없음 (설치 필요)" |
| `nowifipart` | `verdict=nowifipart`(수준 1), `chip=no`, `ap_fail=yes` | 노란 띠 "이 차의 내비에는 Wi-Fi 부품이 없는 것으로 보여 …"(지우는 법 줄 없음), 왼쪽 칸 무선 Wi-Fi "부품 없음(USB 동글 필요)", 표의 Wi-Fi 칩 "안 보임" |
| `dongleoff` | `verdict=dongleoff`(수준 1), `chip=no`, `dongle_drivers=yes`, `dongle=0bda:b831 rtl8831bu`, `dongle_on=none`, `dongle_btn=yes`, `rc_btn=yes`(#60) | 노란 띠 "USB Wi-Fi 동글이 꽂혀 있지만 아직 켜지 않았습니다. 오른쪽 아래 [무선 다시 붙이기]를 눌러 주세요.", 그 아래 [무선 다시 붙이기](보조)와 [지금 재부팅]. 오른쪽 칸이 넘치지 않는지. 왼쪽 칸 무선 Wi-Fi "동글 꽂힘(켜기 전)", 표의 USB Wi-Fi 동글 "RTL8831BU (0bda:b831), 드라이버 안 걸림". [무선 다시 붙이기]를 누르면 동글 켜기까지 말하는 확인 창 뒤 "무선 연결을 다시 붙이는 중입니다…(1~3분)"와 꺼진 버튼. 결과는 `files/reconnect.req`의 id로 `/data/local/tmp/nx4-kor-reconnect-result.txt`(`id=… boot=… code=nocp way=dongle usb=0bda:b831 drv=rtl8831bu`)를 넣어 "동글(RTL8831BU)을 켜 무선 연결용 Wi-Fi가 떴습니다. …"를 봄. 결과를 넣기 전에 상태 파일을 `dongle_on=rtl8831bu`·`ap=yes`·`verdict=ready`로 바꿔 두면(root가 결과 바로 앞에 새로 쓰는 것을 흉내, #111), 결과를 받은 화면이 그 상태로 다시 그려져 띠가 "준비됨"이 되고 결과 안내가 버튼 위에 남는지 봄 |
| `donglegone` | `verdict=donglegone`(수준 1), `chip=no`, `dongle_drivers=yes`, `dongle=none`, `dongle_on=rtl8831bu`, `dongle_btn=yes`, `dongle_used=yes`, `rc_btn=yes` | 노란 띠 "USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요)."(지우는 법 줄 없음), 그 아래 [무선 다시 붙이기](보조, `rc_btn=yes`)와 [지금 재부팅]. 왼쪽 칸 무선 Wi-Fi "동글 빠짐", 표의 USB Wi-Fi 동글 "안 꽂힘". 결과 `code=nodongle way=dongle`을 넣으면 "꽂힌 동글을 찾지 못했습니다. …" |
| `nocar` | 다른 차 `product`, `verdict_end=yes` | 빨간 띠 "지원하지 않는 차입니다 …"와 그 아래 회색 지우는 방법 안내 |
| `nobb` | 짧은 상태 파일(`support=nobb`) | 노란 띠 "이 내비에서는 동작하지 않습니다(busybox를 실행하지 못함) …", 왼쪽 칸은 요약 없이 짧은 표, **[지금 재부팅] 없음** |
| `hint` | `ready`와 같고 힌트(`iph=wifi`, `aa=cpwait`)·알림 | 시안 판정 아래 노란 띠 두 개(아이폰 Wi-Fi 다시 연결, 안드로이드 오토는 카플레이 연결 중이라 대기), 연노랑 띠 "알림 HH:MM …", 맨 아래 [지금 재부팅] |
| `bootguard` | `verdict=bootguard`(수준 1, HMG-API 부팅 보호), 무선 연결용 Wi-Fi 꺼짐. `hooks`·`wm_hooks`·`kor_hooks`는 앞 시작의 기록 그대로 `on`(`scen.sh` `guard()` 주석, 차의 값은 [`design.md`](design.md) "차에서 확인할 것") | 노란 띠 "HMG-API가 이번 부팅에만 무선 기능을 껐습니다(부팅 보호). …"(5줄), 맨 아래 [지금 재부팅]. 왼쪽 칸 설치 "HMG-API 훅 꺼짐(부팅 보호)", 무선 Wi-Fi "꺼짐". 표의 공식 무선 모드 "2.2.0, 켜짐", HMG-API 훅 "켜짐", 한국 카플레이 길안내 "켜짐"(판정과 엇갈림) |
| `bootguard2` | `bootguard`와 같고 수준 2 | 빨간 띠 "HMG-API가 재부팅이 너무 잦은 것으로 보고 무선 기능을 껐습니다. …"(5줄), 왼쪽 칸은 `bootguard`와 같음 |

각 파일의 키는 `mod/bin/status.sh`(`status_kv`, `st_verdict`)와 `app/java/.../Report.java`를 따릅니다. 판정 코드를 더하거나 문구를 바꾸면 `scen.sh`에도 같은 경우를 넣습니다.

## [지금 재부팅] 버튼

### 앱과 root 사이 약속

1. 버튼을 누르면 확인 창("차를 세운 상태에서만 누르세요. …")을 띄웁니다. 감시자 파일은 보지 않습니다(#82에서 감시자를 없앰. 그 전에는 감시자가 끝났으면 "관리 앱을 닫았다가 다시 연 뒤 눌러 주세요."를 보였음).
2. [재부팅]을 누르면 `files/reboot.req`를 쓰고, 버튼을 끄고, "재부팅합니다…"를 보입니다. 차에서는 이어서 서비스 `req`를 부릅니다(받지 않으면 기다리지 않고 바로 빨간 RESET 안내).
3. 1초마다 `nx4-kor-reboot-result.txt`(`id=`, `boot=`, `code=`)를 읽습니다. 내 요청 id와 이번 부팅의 답이면 아래 표대로 안내하고 버튼을 다시 켭니다. 80초(`RB_WAIT`) 안에 답이 없으면 실패로 봅니다.

| `code` | 안내 | 색 |
|---|---|---|
| `install`, `fix`, `sysw` | 설정을 마무리하는 중입니다. 잠시 뒤 다시 눌러 주세요. | 노랑 |
| `old`, `bad` | 재부팅 요청을 받지 못했습니다. 다시 눌러 주세요. | 노랑 |
| `guard` | HMG-API는 내비가 켜지고 2분 안의 재부팅이 6번 이어지면 무선 기능을 끕니다.<br>3~5분 뒤에 다시 눌러 주세요. | 노랑 |
| `cmd`, 그 밖의 값, 80초 동안 답 없음 | 재부팅하지 못했습니다. RESET 버튼으로 재부팅해 주세요. | 빨강 |

`install`·`fix`·`sysw` 거절이 처음 거절부터 900초(`RB_STUCK_SECS`) 넘게 이어지면 빨간 RESET 안내로 바꿉니다(`ReportTest`가 봄).

### 순서

좌표는 1920x720 화면 픽셀입니다.

- [지금 재부팅]은 오른쪽 칸 맨 아래에 붙어 있어 힌트·알림 줄과 관계없이 (1600, 672)입니다.
- 확인 창의 [재부팅]은 (1200, 471)입니다.
- 닫기는 뒤로 키(`keyevent 4`)입니다. 앱 안 왼쪽 위 `<`는 없습니다. 차에서는 시스템 줄의 `<`로 닫힐 것으로 보지만, 아직 차에서 확인하지 않았습니다(아래 "이 시험이 보지 않는 것").
- 버튼 안내(보냄·거절·실패)는 버튼 바로 위에 나옵니다.

```sh
ADB=$ANDROID_HOME/platform-tools/adb
shot() { $ADB exec-out screencap -p > out/emu/$1.png; }

# 1. 확인 창 → [재부팅] → 어두운 상자 "재부팅합니다…", 버튼 글자 회색(꺼짐)
sh tests/emu/shot.sh ready
sh tests/emu/watch.sh off
$ADB shell input tap 1600 672; sleep 1; shot rb-confirm
$ADB shell input tap 1200 471; sleep 1; shot rb-sent

# 2. root가 부팅 보호로 거절 → 노란 띠 RB_GUARD, 버튼 다시 켜짐(시안 글자)
sh tests/emu/watch.sh answer guard; sleep 2; shot rb-guard

# 3. 재부팅 명령이 돌아옴 → 빨간 띠 RESET 안내
$ADB shell input tap 1600 672; sleep 1
$ADB shell input tap 1200 471; sleep 1
sh tests/emu/watch.sh answer cmd; sleep 2; shot rb-failed

# 4. 뒤로 키 → 화면이 닫히고 런처로 돌아감. 왼쪽 위(60, 85)를 눌러도 아무 일 없음(앱 안 < 없음)
$ADB shell input tap 60 85; sleep 1; shot no-back
$ADB shell input keyevent 4; sleep 1; shot closed
```

`watch.sh answer`는 앱이 쓴 `reboot.req`의 id를 그대로 씁니다. [재부팅]을 누르기 전에 부르면 요청이 없다고 멈춥니다.

오른쪽 칸이 넘칠 때도 봅니다. `hint` 시나리오에서 [지금 재부팅] → [재부팅]을 누르면, 버튼 안내 띠("재부팅합니다…")가 알림 띠와 틈을 두고 따로 보이고, 넘친 목록의 아래 끝이 흐려져야 합니다(PR #34 리뷰 1).

```sh
sh tests/emu/shot.sh hint
sh tests/emu/watch.sh off
$ADB shell input tap 1600 672; sleep 1
$ADB shell input tap 1200 471; sleep 1; shot rb-hint
sh tests/emu/watch.sh answer cmd; sleep 2
```

## USB 진단 기록

[USB 진단 기록 모으기]를 누르면 설치 진행 화면과 같은 진행 화면(`DiagActivity`)이 열립니다(2026-12-03 사용자 결정, [`design.md`](design.md) "관리 앱"). 에뮬레이터에는 HMG-API가 없으므로, 그냥 누르면 진단 서비스를 띄우지 못해 바로 멈춤 화면이 나옵니다. 진행·끝·멈춤 화면은 `tests/emu/diag.sh`가 진단 서비스(`svc/diag.sh`) 대신 앱의 요청(`files/diag.req`)과 결과 파일(`/data/hmgapi/public/nx4-kor-diag.txt`)을 넣어 봅니다. 앱은 이번 부팅의 요청이 아직 돌면 새로 시작하지 않고 그 요청을 이어 보입니다.

버튼을 누르면 먼저 확인 창(제목 "USB 진단 기록 모으기", "USB에 진단 기록을 모읍니다. 1분 30초쯤 걸리고, 끝날 때까지 USB를 빼면 안 됩니다.", [취소] (707, 476)·[모으기] (1212, 476))이 뜹니다(2026-12-07 사용자 결정). [취소]면 아무것도 하지 않고(`files/diag.req`가 생기지 않음), [모으기]면 진행 화면이 열립니다. 이번 부팅의 요청이 아직 돌거나, 보지 않은 결과가 있으면(지난 부팅의 것 포함) 확인 창 없이 바로 그 화면이 열립니다.

```sh
sh tests/emu/shot.sh ready
sh tests/emu/diag.sh off
$ADB shell input tap 1600 575; sleep 1; shot diag-confirm    # 확인 창
$ADB shell input tap 707 476; sleep 1; shot diag-cancel      # [취소]: 결과 화면 그대로, diag.req 없음
$ADB shell input tap 1600 575; sleep 1
$ADB shell input tap 1212 476; sleep 2; shot diag-nohmgapi   # [모으기]: 서비스를 띄우지 못함
$ADB shell input tap 960 670                                 # [닫기]: 결과 화면에 진단 띠가 없어야 함
sh tests/emu/diag.sh start
$ADB shell input tap 1600 575; sleep 2; shot diag-start      # 확인 창 없이 이어 보임: 단계 1/8, 0%
sh tests/emu/diag.sh step 4 35 "순정 iAP2 파일과 로그를 모으고 있습니다."; sleep 2; shot diag-run
$ADB shell input tap 960 670                                 # [닫기]: 결과 화면의 진단 띠
sh tests/emu/diag.sh step 8 85; sleep 2; shot diag-band-run
sh tests/emu/diag.sh done 42; sleep 2; shot diag-band-done
$ADB shell input tap 1600 575; sleep 1                      # 띠로 결과를 본 요청: 확인 창
$ADB shell input tap 1212 476; sleep 2; shot diag-band-seen  # [모으기]: 지난 끝 화면이 아니라 새로 모음(여기서는 서비스를 띄우지 못함)
$ADB shell input tap 960 670
sh tests/emu/diag.sh start
$ADB shell input tap 1600 575; sleep 2
sh tests/emu/diag.sh done 42; sleep 2; shot diag-done        # 진단 화면을 연 채로 끝남: 끝 화면
$ADB shell input tap 960 670
sh tests/emu/diag.sh start
$ADB shell input tap 1600 575; sleep 2
$ADB shell input keyevent 3                                  # 진단 화면에서 홈으로 나감
sh tests/emu/diag.sh done 42; sleep 2                        # 가려진 동안 끝남: 본 요청으로 남지 않음(shared_prefs/DiagActivity.xml의 shown 그대로)
$ADB shell am start -n io.github.jayparklab.nx4kor/.StatusActivity; sleep 2; shot diag-reopen   # 다시 엶: 띠 없음
$ADB shell input tap 1600 575; sleep 2; shot diag-hidden-end  # 보지 않은 결과라 확인 창 없이 그 끝 화면(PR #134 리뷰 6)
```

`partial`·`error`는 끝 화면을 본 요청에 다시 넣지 않고 `start`로 새 요청을 만든 뒤 넣고 [USB 진단 기록 모으기]를 누릅니다(앱은 끝 화면이나 결과 화면의 띠로 결과를 본 요청이면 새로 시작함, PR #134 리뷰 2). `shot`은 위 "[지금 재부팅]"의 것과 같습니다. 버튼 자리는 `ready` 화면(1920x720) 기준입니다: [USB 진단 기록 모으기] (1600, 575), 진단 화면 [닫기] (960, 670).

| 넣는 것 | 볼 것 |
|---|---|
| 없음(HMG-API 없음) | 제목 "USB 진단 기록", 단계 "진단 기록을 모으지 못했습니다.", 빨간 띠 "진단 서비스를 시작하지 못했습니다. HMG-API 상태를 확인한 뒤 다시 눌러 주세요.", 빈 막대, % 칸 비어 있음, 회색 안내 없음, [닫기]. 닫으면 결과 화면에 진단 띠가 없음(앱이 요청을 거둠) |
| `start` | 제목 "USB 진단 기록 모으는 중", "단계 1/8 · USB를 확인하고 있습니다.", 막대 0%, 시안 "0%"와 회색 "경과 N초", 회색 안내 "끝날 때까지 USB를 빼지 마세요. 보통 1분 30초쯤 걸리고, 화면을 닫아도 계속 모읍니다.", 맨 아래 [닫기] |
| `step 4 35 …` | "단계 4/8 · 순정 iAP2 파일과 로그를 모으고 있습니다.", 막대·글자 35%, 경과 시간이 1초마다 늚 |
| `done 42` | 제목 "USB 진단 기록", "진단 기록을 모두 모았습니다.", 막대 100%, "걸린 시간 42초", 시안 표시 줄 "USB에 저장했습니다. 이제 USB를 빼도 됩니다."와 회색 "저장한 폴더: NX4/diag/20261203-120000", 회색 안내 없음 |
| `partial` | "모으지 못한 기록이 있습니다.", 막대 100%, 노란 띠 "일부 기록만 USB에 저장했습니다. 이제 USB를 빼도 됩니다.", 저장한 폴더와 `collection-errors.txt` 안내 |
| `error 8 85` | "단계 8/8에서 멈췄습니다.", 막대·글자 85%, "걸린 시간 30초", 빨간 띠 "저장하는 도중에 USB가 빠졌습니다. USB를 다시 꽂고, …" |

진행 중에 [닫기](또는 뒤로 키)를 누르면 결과 화면으로 돌아가고, 버튼 안내 위(버튼 위)에 띠 "USB 진단 기록 모으는 중 N%. 끝날 때까지 USB를 빼지 마세요."가 붙습니다. 그 뒤 `diag.sh step`·`done`을 넣으면 띠가 1초 안에 따라 바뀌고, 끝나면 "USB 진단 기록을 저장했습니다. 이제 USB를 빼도 됩니다."(일부만은 노란 띠, 멈춤은 빨간 띠)가 됩니다. 관리 앱을 새로 열면(`shot.sh`) 끝난 결과 띠는 없습니다.

띠가 이미 끝난 결과를 보이는 동안 `diag.sh start`로 새 요청을 넣으면 띠는 따라 바뀌지 않습니다. 결과 화면은 자기가 진단 화면을 열었거나 화면에 돌아올 때 도는 진단을 찾기 때문입니다. 차에서는 요청을 늘 관리 앱이 버튼으로 쓰므로 이 경우가 없습니다.

수집 내용·단계 %·USB 쓰기 실패·저장 도중 USB가 빠졌을 때는 가상 USB를 쓰는 `tests/mod-test.sh`에서 확인합니다.

## 끝난 뒤

```sh
$ADB logcat -d -b crash               # 비어 있으면 앱이 죽은 적 없음
$ADB logcat -d -s AndroidRuntime:E
$ADB emu kill                         # 에뮬레이터 끄기
sh scripts/build-app.sh               # .env.local의 NX4_APP_KEYS(배포용 키)로 다시 빌드
```

## 이 시험이 보지 않는 것

- root 쪽 스크립트(`bin/status.sh`·`--take`, `svc/lib.sh`), 앱이 서비스 `req`·`launch`를 부르는 것과 순정 기능 목록 쓰기(`hmgapid`가 없음), HMG-API 엔진, 실제 Wi-Fi·카플레이·안드로이드 오토. 판정 코드가 맞게 나오는지는 `tests/mod-test.sh`가 봅니다.
- 차의 Android와의 차이(에뮬레이터는 Android 7.0): 글꼴, 화면 밀도, 위젯 모양, SELinux와 파일 권한(차에서 앱이 `/data/local/tmp` 파일을 읽을 수 있는지).
  - 화면 크기는 밀도가 아니라 화면 폭에 맞춰 늘이거나 줄이므로(`Ui.px`) 밀도가 달라도 배치는 같습니다.
  - 에뮬레이터 맨 위의 Android 상태 줄(시각·배터리)이 차에서 어떻게 보일지는 이 시험이 보지 않습니다.
  - 줄 나누기: 에뮬레이터(Android 7)는 한글을 띄어쓰기뿐 아니라 글자 사이에서도 줄을 바꿉니다(예: "눌 / 러 주세요"). 차(Android 4.4로 추정)는 줄 나누기가 다를 수 있으므로, 띠 문구가 어디서 끊기는지는 차에서 확인합니다.
- 순정 화면과 얼마나 같은지. 색·크기는 매뉴얼 그림에서 잰 근사값입니다([#28](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/28)).
- 차의 실제 재부팅. 이 테스트의 `watch.sh`는 root(`status.sh --take`)의 답만 흉내 냅니다.
- 실차 USB 마운트와 HMG-API 수동 서비스 실행.
- 관리 앱을 열 때 `launch` 서비스가 상태 파일을 새로 써 결과 화면을 다시 그리는 길(에뮬레이터에는 `hmgapid`가 없어 돌지 않음). 그때 진단 띠가 끝까지 따라가는지는 차에서 봅니다([`design.md`](design.md) "차에서 확인할 것", PR #134 리뷰 1).
- 차 화면 맨 위 시스템 줄의 `<`가 앱에 뒤로 키로 가는지. 이 시험은 `keyevent 4`만 봅니다(차에서 확인, [`design.md`](design.md) "차에서 확인할 것", 결과는 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)).

## 마지막 결과

2026-12-05, [동글 켜기]를 [무선 다시 붙이기]에 합친 앱(PR #145 브랜치 `feature/wireless-reconnect`, 테스트 키), 같은 에뮬레이터·이미지, 창 없이.

- `dongleoff`: 버튼은 [USB 진단 기록 모으기]·[무선 다시 붙이기]·[지금 재부팅]이고, 판정 띠가 [무선 다시 붙이기]를 가리킴. 누르면 확인 창이 동글 켜기까지 말하고("…동글이 아직 켜지지 않았으면 동글을 켜고, 켜져 있으면 블루투스와 무선 연결용 Wi-Fi를 잠깐 껐다 켭니다(…). 1~3분 걸립니다."), [다시 붙이기] 뒤 "무선 연결을 다시 붙이는 중입니다…(1~3분)"와 꺼진 버튼.
  - 차의 차례(결과 바로 앞에 상태 파일을 새로 씀)대로 상태를 `reconnectdg`(동글 켜짐)로 바꾼 뒤 `code=ok way=dongle cp=41 drv=rtl8831bu`를 넣으면, 표가 "켜짐(HMG-API)"·"카플레이 1대 연결됨"으로 바뀌고 "무선 카플레이가 다시 붙었습니다(41초)."와 켜진 버튼.
  - 상태를 그대로 둔 채 `code=nocp way=dongle drv=rtl8831bu`를 넣으면 "동글(RTL8831BU)을 켜 무선 연결용 Wi-Fi가 떴습니다. …"(세 줄).
- `donglegone`: 버튼 셋은 같음. `code=nodongle way=dongle`을 넣으면 "꽂힌 동글을 찾지 못했습니다. …"(세 줄). 판정 띠도 세 줄이라 셋째 줄이 띠 아래쪽 흐림에 가려짐(판정 띠가 넘칠 때의 모습). 예전 [동글 켜기]도 같은 버튼 셋·같은 안내였으므로 합쳐서 생긴 것은 아님. 위 `nocp`(상태를 새로 쓰지 않음)도 같음.
- `reconnect`(칩이 있는 차): 확인 창은 블루투스·AP 문구("…블루투스와 무선 연결용 Wi-Fi를 잠깐 껐다 켭니다. 통화 중이면 통화가 끊깁니다. 1분쯤 걸립니다.").
- `logcat`에 이 앱의 크래시·`AndroidRuntime` 오류 없음(부팅 때 시스템 `BatteryService` 오류 하나는 이 에뮬레이터 이미지의 것).

아래는 그 전 결과입니다.

2026-12-04, [무선 다시 붙이기]([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122), PR #145 브랜치 `feature/wireless-reconnect`)의 앱(테스트 키), 같은 에뮬레이터·이미지, 창 없이.

- `reconnect`: [지금 재부팅] 바로 위 [무선 다시 붙이기]. 누르면 확인 창(통화가 끊긴다는 안내, [다시 붙이기]·[취소]) 뒤 "…껐다 켜는 중입니다…(1분쯤)"와 꺼진 버튼. `code=ok cp=23`을 넣으면 1초 안에 "무선 카플레이가 다시 붙었습니다(23초)."로 바뀌고 버튼이 다시 켜짐.
- `reconnectdg`(PR #145 리뷰 3): 처음 판은 버튼이 넷이었고, `code=nocp`의 노란 띠(세 줄)가 나오면 판정 줄이 밀려 가려졌음(두 줄 띠는 괜찮음). [지금 재부팅]의 `guard` 띠도 세 줄이라 같을 것으로 봄(버튼 넷에서는 보지 않음). 두 버튼을 반 폭씩 한 줄에 두는 안을 해 본 뒤, 사용자 결정(2026-12-04 "상태에 따라 하나만")대로 동글이 켜진 차에서는 [동글 켜기]를 숨김. 고친 뒤 버튼 셋, `nocp` 띠와 판정이 함께 보임.
- `dongleoff`: 버튼은 [USB 진단 기록 모으기]·[동글 켜기]·[지금 재부팅]. [동글 켜기] → [켜기] 뒤 `reconnectdg`로 바꿔 열면 꺼진 [동글 켜기]와 "동글을 켜는 중입니다…(1~2분)"가 남고 [무선 다시 붙이기]는 없음. `code=ok drv=rtl8831bu`를 넣으면 [동글 켜기]가 [무선 다시 붙이기]로 바뀌고 "동글(RTL8831BU)을 켰습니다. …"가 버튼 위에 남음.
- [지금 재부팅]: 확인 창, [재부팅] 뒤 "재부팅합니다…"와 꺼진 버튼, `watch.sh answer guard`에 노란 띠(세 줄, 버튼 셋이라 판정이 보임).
- `logcat`에 이 앱의 크래시·`AndroidRuntime` 오류 없음.

아래는 그 전 결과입니다.

2026-12-03, USB 진단 기록 진행 화면(브랜치 `feature/diag-progress`)의 앱(테스트 키), 같은 에뮬레이터·이미지, 창 없이. 위 "USB 진단 기록"의 순서대로 봄.

- HMG-API 없음: 빨간 띠 "진단 서비스를 시작하지 못했습니다. …", 빈 막대와 빈 % 칸, 회색 안내 없음. 처음에는 [닫기] 뒤 결과 화면에 "모으는 중 0%" 띠가 15초 동안 남아, 서비스를 띄우지 못하면 앱이 요청(`diag.req`)을 거두고 결과 화면이 띠를 거두게 고친 뒤 다시 봐서 띠가 없음.
- `start`·`step 4 35`: 진행 화면이 설치 진행 화면과 같은 틀(가운데 제목·단계·시안 막대·%·경과 시간·회색 안내, 맨 아래 [닫기])로 나옴. 경과 시간이 1초마다 늚.
- [닫기] 뒤 결과 화면: 버튼 위 띠 "USB 진단 기록 모으는 중 85%. …"가 `step 8 85`를 따라 바뀌고, `done` 뒤 1초 안에 "USB 진단 기록을 저장했습니다. 이제 USB를 빼도 됩니다."로 바뀜.
- 끝 화면: `done`은 시안 표시 줄·저장한 폴더·"걸린 시간 42초", `partial`은 노란 띠와 `collection-errors.txt` 안내, `error 8 85`는 "단계 8/8에서 멈췄습니다."·85% 막대·빨간 띠.
- PR #134 리뷰 2를 고친 뒤(같은 날): 띠가 `done`을 보이면 앱의 `shared_prefs/DiagActivity.xml`의 `shown`이 그 요청 번호가 됨. 그 뒤 버튼을 다시 누르면 지난 끝 화면이 아니라 새로 모으기를 시작함(HMG-API가 없어 "진단 서비스를 시작하지 못했습니다", 요청은 거둠). 이어 `start` 뒤 진단 화면을 연 채로 `done`을 넣으면 끝 화면이 나옴.
- PR #134 리뷰 6을 고친 뒤(같은 날): 띠는 전처럼 85%에서 저장 완료로 바뀜. 진단 화면에서 홈으로 나간 사이 `done`을 넣으면 `shown`이 앞 요청 번호 그대로이고, 관리 앱을 다시 열면 띠가 없으며, 버튼을 누르면 그 요청의 끝 화면이 나온 뒤 `shown`이 그 번호가 됨. 가려진 동안 1초 갱신이 걸리지 않는 것 자체는 `kickWatch` 길(`hmgapid`가 있을 때)이라 에뮬레이터에서 돌지 않고 코드로만 봄.
- 띠 글은 에뮬레이터(Android 7)에서 "USB / 를"처럼 글자 사이에서 줄이 바뀜(위 "이 시험이 보지 않는 것"의 줄 나누기, 차에서 봄).
- `logcat`에 이 앱의 크래시 없음(에뮬레이터가 켜질 때의 `BatteryService` 한 건뿐).

아래는 그 전 결과입니다.

2026-12-03, 열 때의 부하를 줄인 앱([#82](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/82), 테스트 키), 같은 에뮬레이터·이미지, 창 없이.

- `installing`·`ready`·`hint`: 화면은 전과 같음(배치 바뀜 없음).
- [지금 재부팅]: 감시자 없이 바로 확인 창이 뜸("다시 연 뒤" 안내 없음). [재부팅]을 누르면 "재부팅합니다…"와 흐린 버튼, `reboot.req`가 써짐. `guard` 답에 노란 띠, `cmd` 답에 빨간 RESET 띠.
- `rb-hint`: 오른쪽 칸이 넘칠 때도 "재부팅합니다…" 띠가 알림 띠와 따로 보임.
- 에뮬레이터에는 hmgapid가 없어 앱이 서비스 `launch`·`req`를 부르지 않고 `features.txt`도 쓰지 않음(뜻한 대로). 답은 `tests/emu/watch.sh answer`가 씀.
- 뒤로 키로 런처로 돌아감. `logcat`에 이 앱의 크래시·`AndroidRuntime` 오류 없음.

아래는 그 전 결과입니다.

2026-11-27, 제목 줄의 앱 안 `<`를 뺀 앱(테스트 키), 같은 에뮬레이터·이미지, 창 없이.

- `nowifipart`: 제목 줄에 가운데 "NX4 KOR 2.0.0"만 보이고 왼쪽 위 `<`가 없음. 나머지(노란 띠, 요약 3줄, [지금 재부팅])는 전과 같음.
- 왼쪽 위(60, 85)를 눌러도 관리 앱이 그대로 앞에 있음. 뒤로 키(`keyevent 4`)를 누르면 런처로 돌아감.
- `installing`: 설치 진행 화면은 전과 같음(제목 줄이 없고 맨 아래 [닫기] 블록).
- `logcat`에 이 앱의 크래시 없음(에뮬레이터가 켜질 때의 `BatteryService` 한 건뿐).

아래는 그 전 결과입니다.

2026-11-24, PR #50(2.1.0 상태 판정)의 앱(테스트 키), 에뮬레이터 37.2.13, Android 7.0 arm64 이미지, 창 없이(`-no-window`) 띄워 화면을 찍음.

- 시나리오 10개(`ready connected installing reboot failed nowireless nowifipart nocar nobb hint`) 모두 위 표대로 나옴.
  - 자세히 표를 내려 보면 새 줄(공식 무선 모드 "2.2.0, 켜짐", 순정 핫스팟 기능 (Wi-Fi 칩 전원), Wi-Fi 칩, 무선 연결용 Wi-Fi (HMG-API))이 줄바꿈 없이 한 줄씩 보임.
  - `nowifipart`: 노란 띠 네 줄, 지우는 법 줄 없음, 표의 Wi-Fi 칩 "안 보임", 무선 연결용 Wi-Fi "꺼짐 (켜지 못함, 다시 시도 중)".
  - `nowireless`: 빨간 띠 네 줄, 표의 무선 연결용 Wi-Fi "꺼짐 (이번 부팅에 켰다가 꺼짐)".
- [지금 재부팅] 5단계(감시자 없음, 확인 창, 보냄, `guard`·`cmd` 답, `<` 닫기) 모두 위대로 나옴.
- `logcat`에 이 앱의 크래시 없음.

아래는 그 전 결과입니다.

2026-11-20, 앱 2.0.0(versionCode 38, 순정 5W 모양 #28), 에뮬레이터 37.2.13, Android 7.0 arm64 이미지.

- 시나리오 9개 모두 위 표대로 나옴. 바꾸기 전(2026-11-19 모양)과 나란히 찍어 비교함.
- [지금 재부팅] 4단계(감시자 없음, 확인 창, 요청 보냄, `guard`·`cmd` 답)와 `<` 닫기 모두 위대로 나옴. `reboot.req`는 `<id> <boot_id> <초>` 형식.
- 오른쪽 칸이 넘칠 때(`rb-hint`): 버튼 안내 띠가 알림 띠와 틈을 두고 따로 보이고, 넘친 알림 띠의 아래 끝이 흐려짐(PR #34 리뷰 1을 고친 뒤 다시 봄).
- `logcat`에 이 앱의 크래시 없음. 에뮬레이터가 켜질 때 시스템의 `BatteryService`가 남긴 크래시 한 건은 앱과 관계없음.
- 사소한 점: 확인 창이 떠 있는 동안 그 뒤에 직전 안내(예: 감시자 없음)가 남아 보임. [재부팅]을 누르면 바로 바뀜.

진단 기록 확인 창은 2026-11-23, PR #41 브랜치의 앱(시험 키), 같은 에뮬레이터에서 봤습니다.

- 투명 화면 위에 확인 창("진단 기록 모으기", 본문, [모으기]·[건너뛰기])만 보임
- 답 파일:
  - 창이 뜨면 `<id> shown`
  - [모으기]는 `yes`, [건너뛰기]·뒤로는 `no`
  - 5초 동안 고르지 않으면 `timeout`. 모두 창이 닫힘
- id 없이 열면 답 파일을 쓰지 않고 바로 닫힘
- `until`이 지난 뒤 열면 답 파일을 쓰지 않고 바로 닫힘. 아직이면 평소대로 `shown`(PR #41 리뷰 6)
- 관리 앱을 연 뒤 홈으로 나가 관리 앱 task가 뒤에 있어도, 창 뒤에 런처가 보이고 [건너뛰기] 뒤에도 런처가 앞에 옴(자기 task, PR #41 리뷰 7)
- 이 앱의 크래시 없음
