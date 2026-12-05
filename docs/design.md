# NX4 KOR 설계

2.1.0의 처리 흐름(설치·업데이트, 재부팅 뒤 무선 연결, 관리 앱, 지우기)을 그림으로 줄인 것은 [`flow.md`](flow.md)에 있습니다. 이 문서의 흐름을 바꾸면 그 그림도 함께 고칩니다.

## 2.1.0 구조

2026-11-23에 방향을 다시 정하고([#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38), 할 일 [#45](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/45), 마일스톤 [2.1.0](https://github.com/jay-park-lab/hmgapi-nx4-kor/milestone/1)) 2026-11-25에 2.1.0 태그를 달았습니다. 2.1.0 릴리스 묶음은 HMG-API가 rc.8 릴리스를 지워 만들지 못했고, HMG-API 1.1.0-rc.10으로 고친 2.1.1을 2026-11-26에 정식으로 냈습니다(PR #70). 2.1.0은 다음 셋으로 됩니다.
- HMG-API(1.1.0 이상. 2.1.1~2.1.2는 rc.10 이상, 2.1.0은 rc.8 이상, 2.2.0에서 정식판으로 올림. 아래 "2.1.0 모드 구성"의 `hmgapi`)
- 공식 무선 모드 `wireless-carplay-aa`(2.2.0 이상, 2.1.x는 2.2.0-rc.9 이상, 고치지 않음, NX4에는 `--any-car`로 설치)
- 이 저장소의 NX4 추가분

| 일 | 맡는 곳 | 2.0.x에서 |
|---|---|---|
| 무선 카플레이·AA 훅, 계기판·HUD 길안내 | 공식 무선 모드. 카플레이 계기판·HUD 길안내는 이 저장소의 모드가 한국 차에 맞춰 덮어씁니다(아래 "[한국 카플레이 길안내](#한국-카플레이-길안내-hooks-67)", [#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)). 그 밖의 한국 맞춤(`aa_name_hold`, `star_popup_skip` 등)도 이 저장소의 모드에 넣습니다([#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)). 다른 프로젝트에 기여하는 길은 쓰지 않습니다(2026-11-25 사용자 결정) | 한국 포크 2.4.5를 이 모드에 합쳐 씀(2.1.0에서 뺌, 아래 "2.1.0 모드 구성") |
| 프로젝션 AP, 순정 핫스팟 기능 | HMG-API(`"wifi": {"projection": true}`) | `svc/hotspot.sh`가 순정 `hostapd`·`dnsmasq`로 직접 띄움 |
| HMG-API 설치·업데이트, 공식 모드 설치, NX4 map, 되돌리기(옛 NX4 KOR 2.0.x 정리 포함, 2.0.x는 `conflicts: ["wireless-carplay-aa"]`라 공식 모드와 함께 설 수 없음) | 이 저장소의 USB 설치기 | 설치기와 `setup_hmgapi` |
| 설치 진행·판정 화면 | 이 저장소의 관리 앱(지금 UI 유지, 지우기 버튼은 두지 않음 [#44](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/44)). 판정은 새 구조에 맞춤 | 같은 앱 |
| USB Wi-Fi 동글 | 이 저장소(2.2.0, [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)) | 없음 |

- 공식 모드가 `replace`하는 훅 지점은 이 저장소의 모드가 `replace`로 다시 걸 수 없습니다. 같은 지점을 `replace`하는 모드 둘은 함께 켜지지 않습니다([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)). `change`·`observe`는 `replace`와 함께 걸립니다(HMG-API `HookPlan`). 그래서 이 저장소의 훅은 `change`·`observe`만 씁니다.
- HMG-API는 모드를 지울 때 선언한 것(`patches.json`, `apps`, `services` 등)만 되돌리고, 지울 때 부르는 콜백이 없습니다(rc.8). 그래서 새 구조에서는 바꾸는 것을 선언으로 둡니다. 그래야 HMG-API 앱에서 지워도 남는 것이 없습니다.
- 판: 베타도 판에 꼬리를 붙입니다(`2.0.4-beta.1`부터, `docs/git-flow.md` 규칙 4). 2.0.x의 마지막 `release/2.0.4`는 `main`에 합치지 않고 지웁니다(끝 커밋은 `v2.0.4-beta.1` 태그가 남김).
- 아래 절은 모두 2.1.0 코드입니다. USB 설치기(아래 "[설치·업데이트·지우기](#설치업데이트지우기-usbtroubleshooter)")가 HMG-API 쪽 일(옛 2.0.x 정리, 공식 무선 모드 설치, map 만들기·확인, 계획 확인 뒤 적용)을 모두 하고, nx4-kor 모드는 부팅 때 이 일을 하지 않습니다.

## 2.1.0 모드 구성 (`mod/`)

`nx4-kor`는 관리 앱과 그 앱이 부르는 서비스, 한국 카플레이 길안내 훅(아래 "[한국 카플레이 길안내](#한국-카플레이-길안내-hooks-67)", [#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67))을 담은 HMG-API 모드입니다(2.1.0 할 일 #45 "지금 `nx4-kor` 모드에서 빼기"로 줄인 뒤 #67에서 길안내 훅을 더함). 무선 카플레이·안드로이드 오토는 HMG-API와 공식 무선 모드가 맡습니다. 이 모드의 훅은 DiPO(카플레이 앱) 안과, 곧 회전 게이지 막대 칸을 바꾸려고 순정 내비(`com.mnsoft.navi`) 안의 단속 정보 프레임 두 메서드에만 겁니다([#96](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/96), 아래 "곧 회전 게이지"). 그 밖에 순정 HSCAN 서비스를 쓰는 앱 프로세스마다 그 서비스의 뒷좌석 벨트 버클·SBR 매트 조회에 읽기만 하는 훅을 겁니다([#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126), 아래 "[뒷좌석 벨트 조회 기록](#뒷좌석-벨트-조회-기록-hooks-126)"). 순정 iAP2 서버(`com.tcc.iap2server`) 안에서는 공식 모드의 카플레이 채널 넘기기가 예외로 끝나면 같은 연결 호출을 다시 부릅니다([#131](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/131), 아래 "[카플레이 채널 넘기기 다시 부르기](#카플레이-채널-넘기기-다시-부르기-hooks-131)"). 같은 프로세스에서 순정 iAP2 라이브러리(`libiap2session.so`)를 메모리에서만 여섯 곳 바꿔 카플레이 차선 안내가 계기판까지 오게 합니다([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90), 아래 "[카플레이 차선](#카플레이-차선-hooks-90)"). DiPO 안에서는 카플레이 그림이 멈출 때(디코더 실패·화면 시간 초과) 폰에 키 프레임을 요청합니다([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122), 아래 "[카플레이 그림 멈춤 복구](#카플레이-그림-멈춤-복구-hooks-122)"). 시스템 파일(라이브러리 파일 포함)·Wi-Fi 설정은 바꾸지 않습니다.

> 2.1.0 구성은 2026-11-25 차(NX4HEV 260902, 2.1.0-beta.3)에서 무선을 빼고 확인했습니다: USB 설치, map 확인, 적용, 관리 앱과 [지금 재부팅], 재부팅 뒤 훅 켜짐([#23 기록](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23#issuecomment-7157758896)). 이 차는 Wi-Fi 부품이 없어 무선은 동글로 확인합니다([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)). PC 테스트의 HMG-API 엔진은 2.1.1부터 1.1.0-rc.10입니다.

| `mod.json` 항목 | 하는 일 |
|---|---|
| `system` | `NX4`·`NX4HEV`, `KOR`, `260902`에만 설치됩니다 |
| `hmgapi` | `>=1.1.0`(2.2.0부터, 2026-11-30 사용자 결정: HMG-API 1.1.0과 공식 무선 모드 2.2.0 정식판이 나와 USB 묶음과 최소 판을 정식판으로 바꿈. 공식 무선 모드 2.2.0이 `>=1.1.0`을 요구하고, 1.1.0은 rc.10과 같은 코드입니다. 2.1.1~2.1.2는 `>=1.1.0-rc.10`(2026-11-25·26 사용자 결정), 2.1.0은 공식 무선 모드 2.2.0-rc.9가 요구하는 rc.8이었음). `mod.json`의 `>=1.1.0`은 HMG-API 엔진이 꼬리를 떼고 보므로(rc.10도 채움) 엔진 쪽 거절은 아니고, 최소 판은 USB 설치기(`hmg_ok`)·`status.sh`·관리 앱이 지킵니다(adb·HMG-API 앱으로 직접 넣는 길은 엔진의 규칙만 따름). 아래는 rc.10을 정했던 까닭입니다. rc.8 이하는 NEMESIS 1.17(LivePatch)을 몰라, 그 위에서 지우면 재부팅 한두 번 뒤 Android가 뜨지 않고, 업데이트도 zygote 래퍼를 실제로 바꾸지 못하며, NEMESIS 1.17이 먼저 깔린 차에는 설치를 거절합니다(rc.9 `install/common/lib.sh` `nemesis_livepatch`가 고침). rc.9는 그 거절을 `FORCE`로 넘겨 설치한 차를 올리면 마지막 순정 파일을 덮어써 Android가 뜨지 않습니다(rc.10이 고침, HMG-API 1.1.0-rc.10 릴리스 노트). 근거는 [Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397). 처음에 rc.9로 정했다가, 리뷰 중 rc.10이 나오며 rc.9 릴리스가 지워져 rc.10으로 올렸습니다(PR #70). 최소 판을 올려 두면 USB 설치기가 rc.8~rc.10 차의 HMG-API를 스틱의 1.1.0으로 먼저 올립니다(업데이트는 안전). 2.1.2부터 NEMESIS가 깔린 차에서는 설치기가 HMG-API도 올리지 않고 멈추므로, 그런 차는 HMG-API 릴리스의 USB·update zip으로 올립니다([#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75)). `svc/lib.sh` `HMG_MIN`, 관리 앱 `Report.MIN_HMGAPI`, 설치기 `HMG_MIN`도 같은 판 |
| `services` | `launch`(`svc/launch.sh`, root, 앱이 부를 때만), `nochip`(`svc/nochip.sh`, root, 부팅 때 한 번, 2.1.2-beta.4부터. 아래 "[Wi-Fi 칩이 없는 차](#wi-fi-칩이-없는-차의-hmg-api-다시-시도-멈추기-svcnochipsh)"), `dongle`(`svc/dongle.sh`, root, 부팅 때 한 번 하고 다시 붙는 동글을 지켜봄(2.2.0-beta.3부터), 2.2.0부터. 아래 "[USB Wi-Fi 동글](#usb-wi-fi-동글-드라이버-걸기-svcdonglesh-4880)"). `car_events`는 쓰지 않습니다(쓰면 HMG-API 차량 서비스가 새로 뜸) |
| `apps`, `provides.launcher` | 관리 앱(`app/NX4KOR.apk`)과 앱 메뉴 타일. 타일 그림은 `icons/`의 순정 꼴 넷(낮·밤, 모드를 껐을 때의 회색 낮·밤)이고, 저장소의 `art/tile.svg`를 HMG-API `tools/mkicon.sh`로 만든 것입니다([#47](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/47)) |
| `hooks` | 한국 카플레이 길안내(#67): `hooks.jar`(저장소의 `hooks/src`를 `scripts/build-hooks.sh`로 만듦), 진입 클래스 `io.github.jayparklab.nx4kor.hook.Nx4KorHooks`, 훅 지점 15곳. DiPO 안 계기판 호출 `framework.navigation_cluster.*` 8곳은 `change`, DiPO의 길안내 멈춤 `dipo.iap2_proxy.stop_route_guidance`는 `observe`. 순정 iAP2 서버의 `iap2.service.receive_connect`·`receive_disconnect`는 `observe`(#131), 같은 프로세스의 `framework.runtime.load`·`load_library`도 `observe`(차선 안내가 든 라이브러리가 올라오는 때를 봄, #90). DiPO의 디코더 실패 `dipo.carplay.decode_failure`·화면 시간 초과 `dipo.carplay.screen_timeout`은 `observe`(#122. 키 프레임 요청 `dipo.carplay.force_key_frame`은 `Points.call`로 부르기만 해서 선언하지 않음). `replace`는 쓰지 않습니다. 이 밖에 순정 내비 안 `NavigationCluster.updateTBTTrapInfo`·`updateTBTTrapInfoNew`에 이름으로 훅을 겁니다(map에 없는 메서드라 `points`에 없음, 단속 정보 프레임의 막대 칸만 바꿈, #96). HSCAN을 쓰는 앱 프로세스마다 순정 HSCAN의 뒷좌석 벨트·SBR 조회(`ITM_HSCANService$Stub.onTransact`, `$Stub$Proxy`의 그 메서드들)에 이름으로 읽기만 하는 훅을 겁니다(map에 없음, 값을 바꾸지 않음, #126) |
| `settings.json` | `kor_tbt`(한국 카플레이 길안내, 기본 켬), `kor_tbt_far_big`(먼 회전도 큰 그림, 기본 켬, [#89](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/89)), `kor_tbt_lanes`(카플레이 차선, 기본 켬, [#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90)), `kor_tbt_log`(그 진단 줄, 2.1.2-beta.2부터 기본 끔, [#77](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/77)), `cp_key_frame`(카플레이 그림 멈춤 복구, 기본 켬, [#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)). 모두 HMG-API 앱에서 바꾸고 다시 시작하면 적용됩니다 |

- **빠진 것:** 한국 포크 무선 모드 2.4.5(`parts`·`feature_flags`, 그 `hooks.jar`·`settings.json`, 레시피 5개, `files/libleafiaaac.so`, `patches.json`, 저장소의 `wireless/`), `"wifi": {"hotspot": true}`, `conflicts: ["wireless-carplay-aa"]`, 서비스 `ap`(`svc/ap.sh` → `svc/hotspot.sh`의 순정 `hostapd`·`dnsmasq` 핫스팟, Wi-Fi 설정 잠금, 칩 깨우기, 자동 설정 `setup_hmgapi`)와 `scripts/post.sh`. 공식 모드와 `replace`로 겹치는 훅이 없습니다([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)).
- **`requires`로 공식 모드를 걸지 않습니다.** HMG-API는 요구한 모드가 없거나 꺼지면 이 모드의 앱·서비스까지 멈춥니다(rc.8 `docs/mod-reference.md` "Other mods", `engine/Engine.java` `visit`). 그러면 관리 앱이 그 사실을 알릴 수 없습니다. 대신 관리 앱이 공식 모드가 있는지·켜졌는지·판을 봅니다(아래 "관리 앱").
- **map 만들기·확인과 적용은 USB 설치기가 합니다**(#45에서 정함, PR #52). 프로젝션 AP는 HMG-API가 공식 모드의 `"wifi": {"projection": true}` 요청으로 띄웁니다.
- 이 모드는 HMG-API에 선언한 것만 바꾸므로 HMG-API 앱에서 지워도 남는 것이 없습니다(관리 앱의 작업 파일 `/data/local/tmp/nx4-kor*`와 기록 `/data/nx4-kor`는 남음. USB `NX4/UNINSTALL`이 지움). 2.2.0부터 USB Wi-Fi 동글 드라이버를 순정 자리에 거는 bind mount가 있지만 재부팅하면 풀립니다(HMG-API 앱에서 지우면 다음 재부팅까지 남음).

| 파일 | 하는 일 |
|---|---|
| `svc/env.sh` | 위치(`NX4_APP` 모드 폴더, `NX4_ROOT=/data/nx4-kor`, `APLOG`). `BK`는 2.0.x의 백업 폴더 이름(설치기가 옛 판을 알아보는 데 씀) |
| `svc/lib.sh` | 관리 앱·`nochip` 서비스·지우기가 함께 쓰는 함수(busybox 고르기, 판 비교, 프로젝션 AP·Wi-Fi 칩 상태 읽기, 이번 부팅에 칩이 없는지, 카플레이 연결 수, 재부팅 요청 받기). 2.0.x의 `svc/hotspot.sh`를 줄인 것입니다 |
| `svc/launch.sh` → `bin/status.sh` | 상태 파일(`/data/local/tmp/nx4-kor-status.txt`). 관리 앱을 열 때 한 번 돌고 끝남 |
| `svc/req.sh` → `bin/status.sh --take` | 관리 앱의 [지금 재부팅]·[동글 켜기] 요청 받기. 누를 때 한 번 돌고 끝남([#82](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/82). 그 전에는 화면을 연 뒤 10분 도는 감시자 `--watch`) |
| `svc/nochip.sh` | 칩이 없는 부팅이면 HMG-API Wi-Fi 지기의 다시 시도를 멈춤(칩 없음 기록 `/data/local/tmp/nx4-kor-nochip.txt`, HMG-API `wifi/ap.boot`) |
| `svc/dongle.sh`, `drivers/`(묶을 때 넣음) | 꽂힌 USB Wi-Fi 동글에 맞는 드라이버를 순정 Wi-Fi 드라이버 자리에 bind mount하고, 포트 끄고 켜기 뒤 AP가 꺼져 있으면 한 번 껐다 켬, 뺐다 꽂거나 깨어나 다시 붙은 동글도 켬(기록 `/data/local/tmp/nx4-kor-dongle.txt`, AP 도구는 `hooks.jar`의 `ApTool`) |
| `bin/uninstall.sh` → `scripts/preun.sh` | 지우기(`engine remove`)·업데이트 전 정리 |

- **지우기**(`bin/uninstall.sh`): 관리 앱이 띄운 설치 대기(`status.sh --wait`. #82 전 판에서 바꿀 때는 감시자 `--watch`도)를 멈추고 작업 파일을 지운 뒤 `hmgapid engine remove nx4-kor`를 합니다. HMG-API는 그때 앱·서비스 목록(`state/apps.txt`·`services.txt`)을 다시 써서 관리 앱과 서비스를 내립니다(rc.8 `Packages.remove` → `LiveState.publish`). 이 모드는 적용할 것이 없으므로 계획을 보거나 적용하지 않습니다. 그다음 기록 폴더 `/data/nx4-kor`를 지웁니다.
  - 2.0.x의 백업 폴더(`$BK` = `/data/nx4-kor/backup`)가 있으면 그 폴더만 남깁니다. 2.1.0은 그 폴더를 만들지 않으므로, 있으면 2.0.x가 바꾼 것(Wi-Fi 설정 잠금, 치운 crc32 파일, 순정 AP 저장값)을 되돌릴 기록입니다. 출력에 "2.0.x USB(v2.0.4-beta.1) 또는 NX4 KOR 2.1.0 이후 USB의 UNINSTALL로 되돌려 주세요"를 남기고(설치기 `NX4/install.log`), 종료 코드는 0입니다(PR #50 리뷰 2·9).
  - `--update`(새 판으로 바꾸기 전)는 설치 대기·감시자와 작업 파일만 정리합니다. 설치 진행 기록은 USB 설치기가 쓰는 파일이라 두고, 지울 때만 지웁니다.
  - 2.0.x가 바꾼 것(Wi-Fi 설정 잠금, 무선 권한 파일, 순정 AP 저장값, 한국 포크 무선 기능)은 2.1.0의 지우기가 되돌리지 않습니다. USB 설치기가 2.1.0을 넣기 전에 옛 판 자신의 `bin/uninstall.sh`로 정리합니다.

### Wi-Fi 칩이 없는 차의 HMG-API 다시 시도 멈추기 (`svc/nochip.sh`)

2026-11-26 차(NX4HEV 260902, 2.1.2-beta.3)의 진단 기록과 HMG-API rc.10 소스로, 칩이 없는 차에서 HMG-API Wi-Fi 지기가 운전 내내 프로젝션 AP를 다시 띄우려 하는 것을 찾았습니다. 순정 시스템에 걸리는 부하라서 이 모드가 멈춥니다(2026-11-26 사용자 결정, 2.1.2-beta.4).

- **원인:** 지기(`engine/HomeWifi.java`, 서비스 `hmgapi wifi`)는 공식 모드의 `"wifi": {"projection": true}` 요청으로 부팅마다 AP를 띄웁니다.
  - 못 띄우면 약 2초마다 30번, 그 뒤로는 부팅이 끝날 때까지 30초마다 다시 시도합니다. 시도마다 `app_process`(Dalvik)를 하나 띄웁니다(`tool ensure-projection`).
  - QuickBoot에서 깨어나면(`woke`) 처음부터 다시 합니다.
  - 칩이 없는 차에서는 이 시도가 하나도 성공하지 못합니다.
- **멈추는 법:** 지기는 `wifi/ap.boot`에 이번 부팅 id가 있으면 시도하지 않습니다(`ap_keep`). `nochip` 서비스(start `boot`, `restart` false)가 칩이 없는 부팅이면 그 id를 씁니다.
  1. 순정 Wi-Fi 드라이버의 결과를 기다립니다(부팅 뒤 약 20초. 5초마다, 부팅 뒤 120초까지). 포기한 줄이 있어도 부팅 뒤 50초까지는 기다려 USB Wi-Fi 동글이 올라올 틈을 둡니다. 이 차는 부팅 약 40초에 앞쪽 USB 포트 전원을 껐다 켜서(`dwc_otg_vbus_set` OFF→ON), 꽂힌 장치가 43~44초에야 다시 보이기 때문입니다(11-26 진단 기록 4개, 동글 세션 지적). 정하기 전에 5초 뒤 한 번 더 보고, 그때 동글이 보이면 아무것도 쓰지 않습니다(포트 전원을 껐다 켜는 때가 늦은 부팅에 밀린 경우, PR #86 리뷰 7).
  2. 칩이 없는 부팅인지 봅니다(`lib.sh` `nochip_now`). 이 내비에서 칩을 본 적이 없고(HMG-API `public/wifi-chip`, SDIO 장치), `wlan0`이 없고, USB Wi-Fi 동글일 수 있는 장치(`lib.sh` `dongle_present`: Realtek `0bda`·TP-Link `2357`, 동글 드라이버가 받는 `0bda:b812`·`2357:012d`·`0bda:b831`·`0bda:b851`의 만든 곳)가 없고, 커널 기록에 `failed to power up DHD generic adapter, max retry reached`가 있어야 합니다. 그 부팅에는 드라이버를 다시 올리지 않아 칩이 올라오지 않습니다(11-26 진단: 부팅 뒤 19분 동안 그 줄은 부팅 때 한 번뿐).
  3. 순정 핫스팟 기능 권한 파일(`/system/etc/permissions/com.hkmc.software.wifihotspot.xml`)과 프로젝션 AP 요청이 있을 때만, 이번 부팅 id를 이 모드의 기록 `/data/local/tmp/nx4-kor-nochip.txt`(관리 앱 판정·진단용)와 HMG-API `wifi/ap.boot`에 씁니다.
  4. 그 뒤 `wifi` 폴더에서 파일이 지워질 때만 깨어나는 `inotifyd`(함께 넣은 busybox 1.36.1)를 띄워 둡니다. 지기가 깨어남에 `ap.boot`를 지우면 다시 씁니다. 주기적으로 깨지 않습니다. 그때 칩·`wlan0`·동글이 보이면(나중에 꽂은 동글을 켜려고 `ap.boot`를 지운 경우 등) 다시 쓰지 않고, 칩 없음 기록을 지운 뒤 `inotifyd`를 멈추고 끝냅니다. 안 보여도 5초 뒤 한 번 더 보고 씁니다(포트 전원을 껐다 켜는 4초쯤에는 꽂힌 동글이 안 보임). 그래서 깨어날 때마다 지기의 시도는 두어 번 남습니다. `inotifyd`가 없는 busybox면 3까지만 합니다.
- **차 이벤트를 쓰지 않는 까닭:** HMG-API `car_events`의 `wake`로도 깨어남을 받을 수 있습니다. 하지만 하나라도 쓰면 hmgapid가 HMG-API 차량 서비스(`hmgapi.vehicle.Hub`, 상주 Dalvik)를 띄웁니다(rc.10 `ModRuntime`). 이 차에서는 지금 그것을 쓰는 모드가 없어 돌지 않습니다.
- **하지 않는 차:** 칩이 있는 차, 순정 핫스팟 기능이 없는 차, USB Wi-Fi 동글을 꽂은 차([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)·[#80](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/80)). 그때는 아무것도 쓰지 않고 끝납니다(상주 없음).
  - 동글을 꽂은 부팅에도 순정 드라이버가 먼저 올라 포기한 줄과 "`wlan0` 없음"이 생기고, 그 뒤에 동글 드라이버가 순정 자리에 올라 `wlan0`이 생깁니다(2.2.0 계획, #80 동글 세션 지적). 그래서 커널 줄과 `wlan0`만으로는 동글 차를 가르지 못해 USB 장치를 봅니다.
  - Realtek·TP-Link의 다른 USB 장치(카드 읽개 등)가 꽂혀 있어도 물러납니다. 잘못 동글로 보면 예전처럼 다시 시도할 뿐이고, 잘못 칩 없음으로 보면 동글 AP를 막으므로 넓게 잡습니다.
- **위험:** HMG-API rc.10의 내부 파일(`wifi/ap.boot`)에 기댑니다. HMG-API가 이 파일을 바꾸면 효과만 없어지고 예전처럼 다시 시도합니다. rc.10에서 이 파일을 읽는 곳은 지기 자신과 이 모드의 관리 앱뿐입니다. 관리 앱은 이 모드가 쓴 `ap.boot`를 "떴다가 꺼짐"(`apoff`)으로 보지 않습니다.
- **끄기·지우기:** 이 모드를 끄거나 지우면 hmgapid가 서비스의 프로세스 묶음(setsid)을 함께 내립니다. 칩 없음 기록은 지울 때 지우고 업데이트 때는 둡니다. `ap.boot`는 부팅마다 바뀌는 HMG-API 파일이라 둡니다.
- **기록:** 줄은 hmgapid 서비스 기록 `logs/nx4-kor/nochip.log`(USB 진단 기록 `logs/service/`)에 남습니다. 지기의 기록 `wifi.log`도 2.1.2-beta.4부터 진단 기록 `logs/hmgapi-wifi.log`로 모읍니다.

### USB Wi-Fi 동글 드라이버 걸기 (`svc/dongle.sh`, #48·#80)

Wi-Fi 칩이 없는 차(NX4HEV 260902)의 무선은 USB Wi-Fi 동글로 합니다([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)). 2.2.0부터 이 모드가 동글 드라이버 둘을 싣고, 부팅마다 꽂힌 동글에 맞는 것을 순정 Wi-Fi 드라이버 자리에 겁니다([#80](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/80) 결정, 2026-11-27). 그 뒤는 순정 그대로입니다: 순정 HAL이 그 자리를 `bcmdhd`로 올리고, HMG-API가 공식 무선 모드의 요청으로 프로젝션 AP를 띄웁니다.

- **싣는 것:** `drivers/rtl88x2bu/bcmdhd.ko`, `drivers/rtl8831bu/bcmdhd.ko`(빌드 정보 `bcmdhd.ko.txt` 함께), 받는 USB ID 목록 `drivers/usb-ids.txt`, GPL-2.0 전문 `drivers/COPYING`과 대응 소스 안내 `drivers/SOURCE.txt`. `scripts/build.sh`가 `NX4_DRIVERS`(CI 빌드)에서 넣습니다. 드라이버는 `drivers/README.md`.
- **`dongle` 서비스**(start `boot`, `restart` false, root). 부팅 때 1~5를 한 번 하고, 그 뒤 6처럼 다시 붙는 동글을 지켜봅니다.
  1. Wi-Fi 칩이 있는 내비(SDIO, HMG-API `public/wifi-chip`)이거나 묶음에 드라이버가 없으면 아무것도 하지 않습니다.
  2. 꽂힌 USB 장치에서 `usb-ids.txt`의 동글을 찾습니다(부팅 뒤 30초까지 1초마다, 횟수 상한도 있음). 차의 데이터 포트 장치는 부팅 뒤 11.5~12초에 처음 보입니다(11-26·27 진단 기록 5개, PR #99 리뷰 1). HMG-API 데몬은 부팅 약 2.6초에 서비스를 띄웁니다(#80 차 기록). 동글이 없으면 6으로 갑니다.
  3. 맞는 `.ko`를 `/system/wifi/bcmdhd.ko` 위에 bind mount합니다. 루트 이름공간의 `/system`이 `shared`라 `system_server`(HAL) 쪽에도 보입니다. 다른 것이 이미 걸려 있으면 건드리지 않습니다. 이번 부팅에 건 것을 `/data/local/tmp/nx4-kor-dongle.txt`에 한 줄 남깁니다(부팅 id, USB ID, 드라이버, 건 때). 이 기록은 재부팅·업데이트에는 남고, 이 모드를 지울 때와 드라이버를 건 뒤 칩이 보일 때(4)만 지웁니다. 관리 앱은 이 기록으로 동글을 쓰는 차인지 봅니다(아래 판정 `donglegone`).
  4. 순정 HAL은 동글이 보이기 전(약 9.8초)에 순정 `bcmdhd`를 올리고, 그 모듈은 18초까지 칩을 찾다 포기한 채 남습니다. HAL은 그 모듈이 올라 있다고 보고 다시 올리지 않습니다(11-26 진단: 그 줄은 부팅 때 한 번뿐). 그래서 순정(또는 이 모드의 다른 드라이버)이 올라 있으면, 칩 찾기가 끝난 뒤(`/sys/module/bcmdhd/initstate`가 `live`, 30초까지) `rmmod`합니다. 그러면 다음 Wi-Fi 요청(HMG-API 지기는 처음 1분 동안 2초마다)에 HAL이 이 자리의 우리 것을 올립니다. 내리기 전에 칩을 다시 봅니다. 칩이 있는 내비라도 HMG-API 표시 파일이 아직 없으면 1에서 빠지지 않고 SDIO 칩은 약 10초에야 보이므로, 그때 칩이 보이면 내리지 않고 건 것도 풉니다. 순정은 이번 부팅에 칩 켜기를 포기한 줄이 있을 때만 내립니다(PR #99 리뷰 8). 올라 있는 것이 어느 것인지는 우리 드라이버(Realtek 원본)의 매개변수 `rtw_country_code`(순정 `bcmdhd`에는 없음)와 드라이버의 proc 폴더(`/proc/net/rtl88x2bu`, `rtl8851bu`)로 가립니다.
  5. 순정은 호스트 세션마다 USB 포트 전원을 한 번 껐다 켭니다(꽂은 채 부팅 약 40초). 그때 동글이 떨어졌다 다시 붙고, AP가 꺼진 채 남을 수 있습니다(Android는 AP가 켜져 있다고 보고, HMG-API 지기는 이번 부팅에 띄웠다고 적어 둠. HMG-API #386). 서비스는 동글이 다시 붙을 때까지(장치 번호가 바뀜, 부팅 뒤 75초까지, 횟수 상한도 있음. 장치 번호를 못 읽으면 빠지는 중으로 보고 더 기다림, [#149](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/149)) 기다린 뒤 `wlan0`(20초)과 AP(30초)를 봅니다. 그래도 AP가 없으면 지기의 기록과 상관없이 AP를 한 번 껐다 켭니다(`hooks.jar`의 `ApTool`, Android Wi-Fi 서비스로. HMG-API `WifiAp`과 같은 호출을 우리 것으로 둠. 차의 Wi-Fi 클라이언트가 켜져 있거나 되살릴 것이면 둠). `wlan0`이 생기지 않았어도 합니다(껐다 켜면 HAL이 이 자리의 드라이버를 올림).
     - `wlan0`은 우리 드라이버가 올라 있을 때만 기다립니다(`lib.sh` `ours_loaded`: `/sys/module/bcmdhd/parameters/rtw_country_code`가 있음. 우리 두 드라이버(Realtek 원본)에 있고 0644라 sysfs에 보이는 매개변수로, 순정 `bcmdhd`에는 없어 순정과 가름. HAL 패치는 그 기본값만 KR로 바꾸므로, 드라이버를 바꾸면 이 판정도 함께 봄. 셸의 `test` 하나로 봄). 포트 전원을 껐다 켜기 전에 HAL이 우리 것을 올렸으면 다시 붙은 동글에 `wlan0`이 새로 생기므로 지금처럼 20초까지 기다립니다. 아직 안 올라왔으면 `wlan0`이 생길 수 없으니 기다리지 않고 곧바로 AP를 껐다 켭니다. HAL은 그때에야 우리 것을 올립니다(2026-12-02·03 차 진단 기록: 12-03 부팅은 43초에 다시 붙고 20초 기다린 뒤 껐다 켜 68초에 AP가 섰고, 드라이버 등록 줄 `registered new interface driver rtl8851bu`는 껐다 켠 뒤인 65.8초. 기록이 남은 어느 부팅에서도 20초 기다림이 `wlan0`을 본 적이 없고 첫 무선 연결만 그만큼 늦췄음). 고른 쪽을 `dongle.log`에 한 줄 남깁니다("우리 드라이버가 아직 올라오지 않음: wlan0을 기다리지 않음…" 또는 "우리 드라이버가 올라 있음: wlan0을 기다림…").
     - 예전에는 지기가 아직 다시 시도 중이면 맡기고 끝냈는데, 지기가 AP를 이미 켜진 것으로 보고 손대지 않으면 [동글 켜기]를 누를 때까지 그대로였습니다([#107](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/107), 2026-11-28 사용자 결정 "이 케이스 방어 대응").
     - 껐다 켜지 못했거나 30초 뒤에도 AP가 없으면 지기의 이번 부팅 기록(`ap.boot`·`ap.fail`)을 지워 지기가 다시 시도하게 합니다(PR #99 리뷰 4).
     - 동글로 AP를 띄웠으면 이번 부팅의 칩 없음 기록(`nochip.sh`)을 지웁니다. 관리 앱이 "Wi-Fi 부품 없음"이 아니라 실제 AP를 보게 하려는 것입니다.
     - 프로젝션 AP를 요청한 모드가 없으면 5는 하지 않습니다.
  6. **다시 붙는 동글 지켜보기**([#107](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/107), 2026-11-28 사용자 결정 "이미 아는 동글이면 그냥 바로 사용"). 1~5가 끝나면(동글이 없었어도) 서비스가 남아, 뺐다 꽂거나 포트 전원이 껐다 켜지거나 QuickBoot에서 깨어나 동글이 다시 붙으면 버튼 없이 [동글 켜기]와 같은 일(`dongle.sh --auto`)을 합니다.
     - 대상: `drivers/usb-ids.txt`에 있는 동글(이번 부팅에 건 것이 아니어도, 그 동글에 맞는 드라이버를 겁니다)
     - 보는 법: 5초마다 USB 장치 목록(`/sys/bus/usb/devices/*`의 이름과 `devnum`)만 셸 안에서(글롭과 `read`) 읽습니다. 목록을 읽는 데 외부 명령을 띄우지 않습니다(5초 기다림의 `sleep`은 셸에 따라 외부 명령 하나, PR #113 리뷰 5). 목록이 바뀌었을 때만 동글을 찾고, 새로 보이거나 장치 번호가 바뀌었으면 켭니다. 켜는 동안의 포트 끄고 켜기로 바뀐 번호는 끝난 뒤의 목록을 기준으로 삼아 다시 켜지 않습니다.
     - 사건으로 깨우지 않는 이유: sysfs의 USB 장치 폴더는 `inotifyd`로 생기고 사라지는 것을 받을 수 없습니다. `nochip`처럼 파일이 지워지는 사건이 없습니다. 커널 uevent를 받는 도구(busybox `mdev`·`uevent`)는 내비의 `ueventd`와 겹칩니다.
     - 유선 카플레이: 순정 포트가 장치 모드가 되면 USB 버스(usb3·usb4)가 사라졌다 생깁니다. 그때 목록은 바뀌지만 동글이 없으니 아무것도 하지 않습니다.
     - 지켜보는 동안에는 `dongle.pid`를 쥐지 않습니다. 켤 때만 쥐므로 [동글 켜기]를 막지 않고, 버튼이 도는 중이면 이번 켜기는 하지 않습니다(버튼이 함).
     - 지켜보지 않는 경우: Wi-Fi 칩이 있는 내비, 동글 드라이버가 없는 묶음, 다른 것이 자리에 걸린 경우, 걸기에 실패한 경우
- **하지 않는 것:** 시스템 파일을 바꾸지 않습니다(`patches.json`·순정 md5 확인 없음, 재부팅하면 풀림). 드라이버를 직접 `insmod`하지 않습니다(순정 HAL이 같은 자리를 올림). `rmmod`는 4의 경우(먼저 올라 칩 없이 남은 순정, 또는 꽂힌 동글의 것이 아닌 우리 드라이버)에 한 번만 합니다. 상주는 6의 지켜보기뿐이고, 그것도 USB 목록만 셸 안에서 읽습니다(#48 부하 점검의 설계 규칙을 #107에서 이렇게 바꿈).
- **지우기:** `scripts/preun.sh`가 이 모드가 건 mount를 풀고 기록을 지웁니다. 업데이트 때는 둡니다(다음 부팅에 새 판이 다시 겁니다). 같은 부팅에 업데이트해 원본이 `stage/package-prev`로 옮겨져 지워진 것(mountinfo의 `//deleted`)도 이 모드 것으로 봅니다. USB 설치기(`UNINSTALL`)는 DSP OTA 프로세스에서 지우므로, 그 프로세스의 mount 이름공간에 따라 푼 것이 `system_server` 쪽에 미치지 않을 수 있습니다[추정, 차 확인]. 재부팅하면 풀립니다.
- **기록:** hmgapid 서비스 기록 `logs/nx4-kor/dongle.log`(USB 진단 `logs/service/`).
- **차에서 확인할 것:** 아래 "차에서 확인할 것"의 동글 항목.

### 한국 카플레이 길안내 (`hooks/`, #67)

공식 무선 모드 2.2.0-rc.9(2.2.0도 같은 코드. 아래는 2026-11-25 차에서 본 rc.9)는 카플레이가 보낸 안내 중 자기 아이콘 표에 없는 것(차선 유지, 각도 없는 "약간 좌·우회전", 각도가 딱 맞지 않는 회전 등)이나 내용(iAP2 121)을 받지 못한 안내를 계기판에 보내지 않습니다. 그러면 계기판에는 앞 안내(예: 좌회전 0 m)가 남습니다(2026-11-25 차, [#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)). Korea Projection(KP)이 같은 문제를 이미 고쳤으므로, 그 코드를 이 모드로 가져와 공식 모드 옆에서 돌립니다(2026-11-25 사용자 결정 A2).

- **공식 모드의 `tbt`는 켠 채로 둡니다.** 공식 모드가 계속 하는 일: 아이폰에 "이 차는 길안내를 받는다"고 알리기(`iap2.init_info`), 순정 내비가 계기판에 끼어드는 것 막기(순정 내비 프로세스의 `framework.navigation_cluster.*` `replace`), 안드로이드 오토 계기판 길안내, 무선 전환 뒤 길안내 다시 요청. 그래서 `tbt`를 끄면 아이폰이 길안내를 보내지 않아 이 모드의 길안내도 멈출 것으로 봅니다(공식 코드 근거, 차에서 확인하지 않음).
  - 공식 모드의 `tbt_standard`("Turns in the car's own format", 기본 끔, 재시작해야 적용)는 회전까지 약 457 m(1,500 ft, `CpTurns.GUIDE_WINDOW`) 안에서 공식 모드도 순정 내비 형식(회전 종류·각도·거리 막대, AR HUD 애니메이션)으로 보내게 합니다. 그보다 멀면 공식 모드도 프로젝션 아이콘입니다. 카플레이는 이 모드가 길안내 중 공식 모드의 계기판 값을 바꾸므로 그 설정과 상관없이 이 모드의 기준(일반 350 m, 고속도로 출구 1,050 m)으로 그려집니다. 그 설정이 보이는 것은 공식 값이 그대로 나가는 때뿐입니다. 안내 시작·재개 순간(아래 "공식 호출 잠깐 붙잡기"), 이 모드가 그리지 못한 안내(이 모드의 리스너만 내용 121을 놓쳐 붙잡아도 이 모드의 값이 생기지 않음, 다시 요청해 받을 때까지 3~5초), 이 모드가 비켜 주는 동안(이 모드의 리스너가 3초 넘게 못 들음, `giving way`), 그리고 안드로이드 오토(이 모드가 손대지 않음)입니다. 켜 두어도 이 모드와 겹치는 곳은 없습니다(2026-11-26, 공식 모드 2.2.0-rc.9 소스로 확인).
- **이 모드가 하는 일**(DiPO 프로세스 안, `hooks/src/.../hook/dipo/KorTbt.java`):
  1. iAP2 서버에 자기 길안내 리스너(`NX4KOR_RG`, 종류 4096, 공식 모드의 `HMGAPI_RG`와 같은 종류)를 등록해 120·121·122를 받습니다.
  2. KP의 `CpTurnsFit`으로 계기판·HUD에 보낼 값을 정해 HMG-API `Cluster` API로 보냅니다. 표에 없는 안내도 가까운 화살표로 보내고(`TurnArrow`), 길안내 중에는 1초마다 다시 보냅니다(`refresh`, `TbtResend`). 내용(121)을 3초 넘게 못 받으면 길안내를 다시 요청합니다(KP 2.4.7).
  3. DiPO 안 계기판 호출 8곳을 `change`로 겁니다. 이 모드의 스레드가 보낸 값을 기억하고, 길안내가 켜진 동안 다른 스레드(공식 모드)가 부르면 인자를 이 모드의 마지막 값으로 바꿉니다. 그래서 두 엔진이 계기판에서 다투지 않습니다. 이 모드의 길안내가 꺼져 있으면(리스너가 받은 것이 없거나 안내가 끝남) 공식 모드의 호출은 그대로 갑니다. 다만 이 모드의 리스너가 같은 갱신을 막 받았거나 곧 받을 때는 아래 "공식 호출 잠깐 붙잡기"처럼 이 모드의 값을 잠깐 기다립니다.
     - **중복 호출 줄이기**([#77](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/77), 2026-11-26): 공식 모드의 호출이 이 모드의 값을 실어 가므로, 계기판은 같은 지점을 두 번 받습니다(폰 갱신 하나에 공식 5회와 이 모드 4회, KP는 4회). `change` 훅은 공식 모드의 호출을 건너뛸 수 없어(HMG-API가 되돌림), 이 모드 쪽을 줄입니다. 보낼 값이 이 모드가 마지막에 보낸 것과 같고, 공식 모드의 호출이 900ms 안에 그 최신 값을 실어 갔으면 이 모드의 호출을 건너뜁니다(`ClusterOut`, `TbtGate.skipOurs`). 공식 모드가 보내지 않는 안내(위 #67의 0 m 멈춤)와 폰이 조용할 때의 1초 다시 보내기(공식 모드는 다시 보내지 않음)는 그대로 나갑니다. 이름·회전 목록은 이 모드의 입력 값으로 견줍니다(공식 모드 호출의 인자는 견줄 수 없는 프레임워크 객체).
     - **비켜 주기:** 공식 모드는 3초 넘게 계속 부르는데(마지막 호출도 3초 안) 이 모드의 리스너는 3초 넘게 아무것도 받지 못하면(폰은 보내는데 이 모드만 못 받음), 공식 모드의 호출을 그대로 보내고 이 모드의 1초 다시 보내기도 멈춥니다. 이 모드가 다시 받거나 공식 모드도 3초 조용하면 돌아옵니다(로그 `giving way until it hears again`). 신호 대기처럼 폰이 아무에게도 보내지 않는 동안이나, 공식 모드가 한 번 부르고 모두 조용해진 때는 비켜 주지 않습니다(PR #68 리뷰 3·13). 비켜 주는 동안은 1초마다 깨지 않고 비키기가 끝날 시각(공식 모드의 마지막 호출 3초 뒤)에 다시 봅니다(#77).
     - **공식 호출 잠깐 붙잡기**(2.1.2-beta.4, [#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)): 두 리스너는 같은 갱신을 따로 받습니다. 이 모드가 아직 그린 것이 없을 때(길안내 시작, 멈춤·앱 바뀜·안내 끝 뒤 다시 시작) 공식 모드의 스레드가 먼저 그리면, 그 한 묶음(화살표·길 이름·HUD 목록·2C·남은 거리·다음 회전)이 공식 모드 값 그대로 계기판에 갔습니다. 공식 모드에는 다시 보내기 타이머가 없어, 그 그림은 이 모드의 스레드가 보낼 때까지 남았습니다(2026-11-26 차 기록: 공식 모드의 `CarPlay: hud list type 70 next 0`이 이 모드의 `guidance on`보다 먼저 나옴). 이제 이 모드가 줄 값이 없는 공식 호출(길안내 꺼짐, 또는 그 지점을 이 모드가 아직 부르지 않음)은 이 모드의 리스너가 받은 것을 이 모드의 스레드가 모두 끝낼 때까지 최대 250ms(`TbtGate.HOLD_MS`) 기다렸다가, 그사이 이 모드의 값이 생기면 그 값을 싣습니다. 기다리는 사이 리스너가 더 받은 것도 끝날 때까지 기다립니다(앞의 121만 끝나고 길안내를 켤 120이 아직이면 끝난 것이 아님, PR #85 리뷰 1).
       - 이 모드의 길안내가 꺼져 있고 리스너가 그 갱신을 아직 받지 않았으면(공식 모드 쪽이 먼저 받음) 받기까지 50ms(`TbtGate.HEAR_MS`)만 기다립니다.
       - 길안내가 켜져 있는데 이 모드가 부르지 않는 지점(차로를 보내지 않는 앱의 차로, 공식 모드의 HUD 지우기 등)은 이미 받은 것만 끝나길 기다리고, 오지 않을 수도 있는 갱신을 50ms씩 기다리지는 않습니다. 켜져 있으면 화살표·이름·HUD 같은 주된 값은 이미 이 모드 것이라, 이 모드가 부르지 않는 지점은 곧 부를 지점이 아닐 때가 많기 때문입니다(PR #85 리뷰 3).
       - 그래도 값이 없으면 지금처럼 그대로 보내고, 리스너가 새 갱신을 받기 전에는 다시 기다리지 않습니다. 그래서 갱신 하나에 많아야 한 번 기다리고, 아무것도 받지 못하는 리스너면 처음 한 번 50ms 뒤로는 기다리지 않습니다(공식 모드 혼자).
       - 앱에서 이 모드를 껐을 때, 비켜 주는 동안, 메인 스레드의 호출, 이 모드의 값이 있는데 인자 개수만 다른 호출은 기다리지 않습니다. 이 모드의 값이 아직 없을 때는 인자 개수를 알 수 없어 기다린 뒤, 개수가 다르면 그대로 보냅니다(PR #85 리뷰 4).
       - 공식 모드의 스레드만 `Object.wait`로 기다리고(바쁜 반복 없음), 이 모드의 스레드가 갱신을 끝내면 깨웁니다(`TbtGate.done`, `noteActive` 다음). 이 모드의 스레드는 공식 모드를 기다리지 않습니다.
       - 이 모드가 그 갱신으로도 그리지 못하면(내용 121을 못 받은 회전 등) 공식 모드의 값이 그대로 가는 것은 전과 같습니다.
       - 기록 줄은 기본으로 늘지 않습니다. `kor_tbt_log`를 켜면 붙잡은 호출마다 `<지점> from the official mod held N ms, carries ours`(우리 값을 실음) 또는 `…, passed as it was`(기다렸지만 공식 값 그대로)가 남습니다(PR #85 리뷰 2). 줄 수는 모두 100줄(`TbtGate.HELD_LOGS_MAX`), 한 지점 20줄(`HELD_LOGS_PER_POINT`)까지이고, 이 모드의 길안내가 꺼질 때(`guidance off`)와 연결이 끝날 때 다시 셉니다. 그래서 다음 길안내 시작의 붙잡기는 늘 남고, 길안내 중 이 모드가 부르지 않는 지점(출발 화면에서 공식 모드의 HUD 지우기가 보내는 차로 등)이 줄을 다 쓰지 못합니다(PR #85 리뷰 6. 다른 기록 한도는 프로세스마다 한 번이지만, 이 줄은 시작 때 보려는 것이라 길안내마다 셈).
  4. 이 모드 것이 아닌 길안내 멈춤(`dipo.iap2_proxy.stop_route_guidance`, `observe`)을 보면 2초 뒤에 이 모드의 안내를 지웁니다. 그 사이 폰이 다시 보내면 지우지 않습니다. 멈춤 뒤 150ms 안에 온 것은 멈춤 전에 폰이 보낸 것이므로 세지 않습니다(다시 요청은 멈춤, 200ms, 시작이라 그보다 늦게 옴, 리뷰 12). 공식 모드도 같은 길로 다시 요청(멈춤 뒤 시작: 길안내 앱 이름이 바뀔 때, 무선에서 감시가 다시 요청할 때)을 하므로, 바로 지우면 계기판이 깜빡이기 때문입니다. DiPO가 정말로 멈추면(카플레이 끝남) 폰이 더 보내지 않아 2초 뒤 지워집니다. 이 모드 자신의 다시 요청은 처음부터 뺍니다(PR #68 리뷰 1).
  5. HMG-API 앱에서 NX4 KOR를 재시작 없이 끄면 HMG-API가 이 모드의 훅을 통과시키고, 이 모드도 받기·다시 보내기를 멈추고 상태와 "그렸다" 표시를 비웁니다(지우지는 않음: 공식 모드가 이어 그림). 다시 켜면 처음 받을 때 폰에 길안내 전체를 다시 요청합니다(폰은 갱신을 항목마다 보내, 상태 항목이 없는 갱신만으로는 "안내 끝"으로 읽히기 때문, PR #68 리뷰 2·11). 그 다시 요청의 멈춤에 공식 모드가 HUD(거리·차선·목록)를 비우므로, 다시 켠 직후 HUD가 1초 안팎 빌 수 있습니다. 계기판 화살표는 그대로입니다(리뷰 14, 재시작 없이 다시 켤 때만).
  - 3·4·5의 판단, 중복 호출 줄이기, 공식 호출 잠깐 붙잡기는 `TbtGate.java`에 따로 두고 `tests/mod-test.sh`가 PC에서 돌립니다(`tests/tools/TbtGateTest.java`. 붙잡기는 가짜 시계·대기로, 깨우기는 실제 스레드 둘로 테스트).
  - KP 2.4.10에서 더해진 곧 회전 그림 판단(아래 "가져온 것과 바꾼 것"), `CpIcons`, 곧 회전 거리(`near()`를 직접 불러 일반 600 m·나갈 때 650 m·고속도로 출구 1,050 m, `dynamicD`·`bar`)는 `tests/tools/NearFitTest.java`로 돌립니다. `hooks/src` 전체를 `scripts/build-hooks.sh`와 같은 클래스 경로로 컴파일해야 해서, `HMGAPI_SRC`와 `ANDROID_HOME`이 있을 때만 돕니다(없으면 skip 줄에 나옴).
  - `CpTurnsFit`이 계기판·HUD에 보내는 것 전체는 `tests/tools/fitsame/FitSameTest.java`가 정한 입력으로 돌려 SHA-256으로 모으고, #146에서 새로 쓰기 전 코드의 값과 맞춥니다(아이콘 전체 범위, 차선 하나의 색·그림 약 900만 가지(전수 약 800만과 무작위 100만), HUD 목록의 장면 7가지(차선 뒤 출발, 출발 먼저, 회전 뒤 출발, 경로 찾기 뒤 출발, 길안내 앱이 돌아온 뒤 같은 회전·출발·회전 없음) 등 7부분, 약 3초). `NearFitTest`와 같은 클래스 경로에 HMG-API `Cluster`·`ModContext`와 `SystemClock` 대역을 앞세워 돌립니다(`tests/tools/fitsame/shadow/`). 출력을 일부러 바꾸면 그 부분의 줄이 `FAIL`이 되고, 정말로 바꾸는 변경이면 그 값을 새로 적습니다.
- **설정:** `kor_tbt`를 끄면 위 일을 하나도 하지 않아 공식 모드 그대로입니다. `kor_tbt_far_big`(기본 켬)을 끄면 먼 회전을 KP처럼 네모 칸 아이콘으로 보냅니다(아래 "먼 회전도 큰 그림"). `kor_tbt_lanes`(기본 켬)를 끄면 순정 iAP2 라이브러리를 바꾸지 않아 순정처럼 차선이 계기판에 오지 않습니다(아래 "[카플레이 차선](#카플레이-차선-hooks-90)"). `kor_tbt_log`는 KP의 진단 줄(곧 회전 판단의 차로 수·거리·D, 계기판에 보낸 값, 차선, 처음 본 길안내 앱 이름)과 보낸 HUD 목록 줄(`CarPlay: hud list …`, 시작마다 300줄까지, #77. 공식 모드도 자기 것을 남김), 붙잡은 공식 호출 줄(`… from the official mod held N ms, …`, 길안내·연결마다 100줄, 한 지점 20줄까지, 위 "공식 호출 잠깐 붙잡기")을 HMG-API 기록에 더 남깁니다. 2.1.2-beta.2부터 기본으로 끕니다(2026-11-26 사용자 결정, #77: 켜고 끄는 설정으로 두고 기본은 끔). 기록이 필요하면 HMG-API 앱의 NX4 KOR 설정에서 켜고 다시 시작합니다. HMG-API 앱은 설정 하나를 바꿀 때 그 모드의 모든 값을 함께 저장하므로, 2.1.2-beta.1까지 설정을 바꾼 적이 있는 차는 켜진 채 남습니다(그때의 기본이 켬). 꺼도 받은 안내의 숫자 줄(`CarPlay: maneuver type … side … junction … exit …`, 시작마다 300줄까지), 길안내 앱이 바뀐 줄(`route guidance source changed from <앱> to <앱>`), 지운 줄(`turn-by-turn cleared`)은 남습니다. 길 이름·장소 이름은 어느 쪽이든 남기지 않습니다. 줄 머리는 공식 모드처럼 `CarPlay:`이고, HMG-API 앱 기록에서 출처가 `nx4-kor`로 나옵니다.
- **가져온 것과 바꾼 것**(`NOTICE.md`):
  - KP `StopDragon/HMG-API` `korea-build` `ebca56f`(무선 모드 2.4.10, Korea Projection 1.8.1): `CpTurnsFit.java`·`CpTbt.java`(그대로, 패키지·로그만 바꿈), `CpTurns.java`의 `exactIcon`·`distStrState`(`CpIcons.java`). `CpTurnsFit`의 아이콘·HUD 목록·다시 보내기·차선 그림은 2026-12-04부터 이 모드가 새로 쓴 코드입니다(아래 "아이콘·HUD 목록·다시 보내기·차선 그림을 새로 씀"). 처음(2026-11-25)에는 `6258357`(2.4.9)에서 가져왔고, 2026-11-26에 2.4.10에서 다시 가져왔습니다.
  - **아이콘·HUD 목록·다시 보내기·차선 그림을 새로 씀(2026-12-04, [#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146)):** `CpTurnsFit`의 다음 부분을 이 모드의 구조와 이름으로 새로 썼습니다. 계기판·HUD에 보내는 것은 전과 같습니다(위 `FitSameTest`).
    - `TurnArrow`(`hook/dipo/TurnArrow.java`): 표에 없는 안내의 아이콘(`pick`: 종류마다 정해진 아이콘, 회전의 각도 띠 `angled`, 회전교차로 출구 `roundabout`, 각도에 따른 화살표·유턴·직진, 각도가 없을 때의 종류 아이콘), 화살표 없음(`NONE` 8), 다가오는 회전의 작은 아이콘(`small`).
    - `HudList`: HUD 목록(프레임 0xF2)을 만들고, 같은 목록은 다시 보내지 않고, 아이콘이 없는 회전은 빈 목록 {0xF2, 0}으로 지우고, 마지막 프레임을 2초(`RESEND_MS`)마다 다시 보냅니다.
    - `TbtResend`: 길안내 중 마지막 회전을 0.9초(`TURN_MS`)마다 다시 보내고, 폰이 5분(`PHONE_MAX_MS`) 조용하면 그만둡니다. `CpTurnsFit.refresh`가 이것과 `HudList`로 줄었습니다.
    - `LaneArrows`: 차선 화살표 각도의 8방향(`dir`), 한 차선의 상태 바이트(칸마다 2비트 색)와 그림 번호 3칸(`lane`). 여러 방향을 함께 그리는 그림 26가지는 글 표(`COMBOS`)로 두고 처음 쓸 때 방향 묶음별 표로 풉니다. 표에 없는 묶음은 약간·급회전을 보통 회전으로 보고, 그래도 없으면 경로 위 방향 하나만 그립니다.
    - 다른 차에서 본 값으로 정한 것(차선 그림 번호·칸 순서, 한 방향 그림 1~8, 칸 색 2비트, 화살표 없음 8, HUD 빈 목록·2초 다시 보내기, HUD 작은 아이콘, `D_GENERAL`의 근거)은 아래 "차에서 확인할 것"에서 이 차로 확인합니다.
  - 2.4.10에서 더해진 카플레이 곧 회전 그림(KP도 차에서 아직 확인하지 않음):
    - 회전교차로 32: 오른쪽 통행이고 폰이 출구 각도를 줄 때. 들어가기(종류 6)는 출구를 몰라 그대로 출구 아이콘입니다.
    - 지하차도 46(왼쪽·오른쪽 모두)·고가 44(왼쪽만. 오른쪽 고가 번호는 KP가 순정에서 보지 못해 넣지 않음): 왼쪽·오른쪽이 갈리는 회전(좌·우회전, 약간 좌·우, 갈림, 길 끝 좌·우: 종류 1·2·13·14·20·21·49·50)에서, 폰 안내 문구나 길 이름에 "지하차도·지하도로·고가차도·고가도로"가 있고 두 글 어디에도 "방면·옆길·측도·사거리·교차로·입구·앞" 등 18 낱말이 없을 때. 지하차도와 고가 낱말이 함께 있으면 바꾸지 않습니다.
    - 각도를 주지 않는 진입 램프(종류 9)는 직진 대신 순정 오른쪽 진입 모양(13, 22.5도). iAP2가 램프가 어느 쪽인지 주지 않아 왼쪽 램프도 이 모양입니다.
    - 기록 줄에 표시 거리 문자열의 유무·단위(`dist str N units U`, 문자열 자체는 남기지 않음).
  - **곧 회전 거리(2026-11-26 사용자 결정, 2.1.2-beta.4):** 일반 도로에서 큰 도로 그림·거리 막대("곧 회전" 화면)를 여는 거리 `D_GENERAL`을 KP의 350 m에서 600 m로 늘렸습니다. 그 밖에서는 계기판에 네모 칸 아이콘(먼 회전, 프로젝션 아이콘 번호)이 나와 투박하다는 사용자 의견 때문입니다. 고속도로 출구 1,050 m와, 처음 받은 거리가 더 짧으면 D를 그만큼 줄이는 규칙(`dynamicD`)은 그대로입니다. 근거는 다른 차와 다른 프로젝트의 값입니다: 다른 차(기아 NEEV KOR)에서 본 순정 창 150~600 m(시내 150~375 m, 고속도로 580~600 m. 이 차의 순정 창은 아직 보지 못함, 아래 "차에서 확인할 것"의 [#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146)), 공식 모드 457 m(`GUIDE_WINDOW`), `HMG_Phone_Projection_TBT` 기본 400 m. 일반 회전에서 본 순정 최대 375 m보다는 깁니다. 막대(10~90)는 600 m에 걸쳐 더 천천히 줄어듭니다. KP·타 프로젝트 모두 먼 회전은 아이콘이고, 먼 회전까지 큰 그림으로 보낸 프로젝트는 없습니다.
  - **먼 회전도 큰 그림(2026-11-27 사용자 결정, [#89](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/89), 설정 `kor_tbt_far_big` 기본 켬):** 2.1.2-beta.5 주행 뒤 사용자 의견은 두 가지였습니다. 먼 회전 칸(네모 아이콘)은 큰 의미가 없고, 회전이 바뀔 때 그 칸이 잠깐 끼는 깜빡임이 보인다는 것입니다. 그래서 KP와 다르게 바꿨습니다.
    - **D 밖의 회전:** 곧 회전과 같은 큰 그림에 막대를 가득 찬 채(90, `BAR_FULL`)로 보냅니다. D(일반 600 m, 고속도로 출구 1,050 m)부터 막대가 지금처럼 줄어듭니다. 진단 줄은 `-> near (far-big)`입니다. 들어가고 나가는 히스테리시스(`nearOn`)는 그대로입니다. 그림이 같고 막대만 90이라 경계에서 모양이 바뀌지 않습니다.
      - 큰 그림이 있는 모든 종류가 같습니다. 그래서 먼 직진·길 따라가기(종류 3·5, 예: 고속도로의 "30 km 직진")도 큰 직진 그림(막대 90)이 됩니다(PR #94 리뷰 1). 회전교차로(32)·지하차도(46)·고가(44) 그림도 먼 거리부터 나옵니다.
      - 도로 이름: `turn()`은 큰 그림일 때 회전 뒤 도로 이름(`crossroadName`)을 보냅니다(순정은 멀 때 빈 이름). 그래서 몇 km 앞 회전에서도 도로 이름이 계기판에 나옵니다.
    - **회전이 바뀌는 순간(네이버 지도 꼴):** 새 회전의 첫 거리가 앞 회전 값과 같아 미루는 그 한 번(`put-off`)은 먼 회전 칸 대신 계기판·HUD를 그대로 둡니다(PR #94 리뷰 3: `turn()`이 HUD 목록·거리도 보내지 않음, 그 한 번은 HUD 화살표도 앞 회전 그대로). 이미 그린 것이 있을 때만이고(`shown`), 뛴 거리 붙잡기(`jump-hold`)와 같은 길(`nearHeld`)입니다. 진단 줄은 `-> held (put-off)`입니다. 그 뒤 폰의 다음 갱신 전에 1초 다시 보내기가 묵은 거리로 다시 물으면(`stale-dist`), 새 회전의 큰 그림을 막대 90으로 보냅니다(거리 숫자는 다음 갱신까지 앞 회전 값).
      - `stale-dist`는 #89 선택지 1에서 "아이콘 그대로"로 적었던 것과 다르게 큰 그림으로 했습니다(PR #94 리뷰 2). 미루기를 붙잡은 뒤 0.9~1.9초에 오는 다시 보내기가 네이버 지도의 진짜 거리(약 0.93~0.98초 뒤)보다 먼저 오면 `stale-dist`가 되는데, 거기서 아이콘이면 없애려던 깜빡임이 남기 때문입니다.
    - **같은 회전에서 거리가 뛸 때(카카오내비 꼴):** 뛴 값이 D 밖이어도 한 번 붙잡습니다(`staysNear`). 앞 회전 그림을 새 거리로 다시 그리지 않으려는 것입니다.
    - **안내를 시작할 때(2026-11-28 사용자 결정, [#109](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/109)):** 2.2.0-beta.1에서 앱을 바꿔 새 안내를 시작하면 작은 아이콘 칸으로 시작했습니다. 폰은 회전을 먼저, 남은 거리(item 10)를 뒤에 보낼 수 있습니다. 그래서 거리가 아직 없는 회전(`no-dist`)과 아직 그린 것이 없을 때의 미루기(`put-off`, `shown` 거짓)도 그 회전의 큰 그림을 막대 90으로 보냅니다(`farPicture`, D는 그 종류의 기준). 진단 줄은 그대로 `-> near (no-dist)`·`-> near (put-off)`입니다.
      - **첫 거리가 올 때까지 그대로(2026-12-03 사용자 결정, #109):** PR #112는 거리 없는 그림을 5초(`NO_DIST_PICTURE_MS`)까지만 보냈습니다. item 10을 끝내 보내지 않는 앱이 막대가 줄지 않는 그림을 회전까지 남기지 않게 하려던 것입니다(PR #112 리뷰 1). 그런데 2.2.0-beta.6 차에서 네이버 지도는 안내를 시작하고 21초, 1분 49초 뒤에야 첫 거리를 보냈습니다. 그래서 5초부터 그때까지 아이콘 칸(`-> far (no-dist)`)이 나왔습니다. 이제 제한 없이 폰의 첫 거리가 올 때까지 큰 그림을 둡니다. item 10을 끝내 보내지 않는 앱이면 막대 90의 그림이 남습니다. 그런 앱은 아직 보지 못했습니다.
    - **같은 회전에서 종류만 바뀔 때(2026-11-28, [#108](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/108)):** 2.2.0-beta.1에서 고속도로 출구는 약 1 km부터 막대가 줄다가 600 m에서 다시 가득 찼습니다. 곧 회전 상태의 열쇠에 종류가 들어 있어, 같은 회전 번호에서 폰이 종류만 바꿔 보내도(예: 출구 23 → 오른쪽 유지 14) 처음 거리와 D를 그 자리에서 다시 잡았기 때문입니다. 이제 "다른 회전"은 회전 번호로만 가립니다(`turnChanged`). 종류만 바뀌면 처음 거리·히스테리시스를 이어 가고, D의 기준은 이 회전에서 본 종류 중 큰 값(`nearBase`, 출구였으면 1,050 m)입니다. 번호가 바뀐 회전은 전처럼 그 자리에서 새로 시작합니다. 묵은 거리(`stale-dist`)도 번호가 바뀐 때만 봅니다(종류만 바뀐 갱신의 거리는 같은 회전의 것). 뛴 거리 붙잡기의 판단(`staysNear`)도 같은 기준을 씁니다(PR #112 리뷰 3). farBig을 꺼도 같습니다.
    - **같은 출구를 번호만 바꿔 다시 보낼 때(2026-11-30, #108, 2.2.0-beta.5 차에서 그대로 재현):** 11-28 진단 기록에서 폰이 같은 고속도로 출구(종류 23)를 번호만 바꿔 보냅니다(54 → 57 → 60). 새 번호의 첫 거리가 앞 번호의 마지막 거리와 같고(620 → 620, 이어서 538) 그 앞 한 번은 `put-off`로 붙잡힙니다. 위 수정은 "번호가 같은" 경우만 이어 가서, 이 경우는 새 회전으로 받아 처음 거리 620 m로 D를 다시 잡아 막대가 90으로 가득 찼습니다. 이제 **새 번호가 같은 종류이고 거리가 늘지 않았으며 줄어든 만큼이 그사이 달릴 수 있는 거리**(`SAME_SPOT_M` 20 m + 초당 `SAME_SPOT_MPS` 40 m x 앞 값을 받은 뒤 흐른 초) 이내이면 같은 자리의 이어짐으로 보고 처음 거리·D 기준·히스테리시스를 이어 갑니다(진단 줄의 이유 끝에 `+same`). 거리가 늘었거나(다음 진짜 회전), 달릴 수 없는 만큼 줄었거나(다른 회전), 종류가 다르면 전처럼 새 회전입니다. 테스트(`NearFitTest`)에 11-28 기록의 54 → 57 → 60 순서를 그대로 넣었습니다.
    - **회전 없음에 각도가 올 때(2026-12-03, [#136](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/136)):** 보통 교차로에서 회전 없음(종류 0)에 나가는 길 각도가 오면, 다른 회전처럼 그 각도의 큰 그림(13, 각도 칸, 막대)을 보냅니다.
      - 까닭: 2.2.0-beta.6 차에서 TMAP이 왼쪽 120도 회전을 종류 0, 각도 -120으로 보냈습니다. 공식 모드는 그 각도로 아이콘 69를 골랐습니다. 전에는 종류 0에 큰 그림이 없어 338 m부터 11 m까지 3분 넘게 아이콘 칸(`-> far (type)`)이었습니다.
      - 각도가 157도 이상이면 유턴(4)과 같은 유턴 그림(31)입니다. 종류 0의 아이콘은 `TurnArrow.pick`이 고르는데, 그 범위에서는 유턴(72·73)이라 그림을 아이콘과 맞췄습니다(PR #138 리뷰 2).
      - 각도가 없는 종류 0은 그대로 아이콘입니다. 회전교차로의 종류 0(교차로 종류 1)은 전처럼 회전교차로 그림입니다.
      - KP 2.4.11도 보통 교차로의 종류 0은 바꾸지 않습니다(회전교차로의 종류 0만 12시 출구로 봄).
    - **아이콘 그대로:** 큰 그림이 없는 종류(각도 없는 회전 없음·목적지·경유지·출발·페리, `type`)입니다. farBig을 끄면 거리가 없을 때도 아이콘(KP)입니다. 출발(11·18)에도 큰 그림을 보낼지는 #136에 남아 있습니다.
    - **남는 것:** 묵은 짧은 거리를 받아들인 큰 그림(`d 30`, 막대 20~40)이 한 번 나갔다가 진짜 거리로 다시 그려지는 일은 그대로입니다(같은 큰 그림 안에서 막대가 뜀).
    - **끄면:** KP 그대로(D 밖은 먼 회전 칸, 미루기·묵은 거리도 먼 회전 칸)입니다. 클래스의 기본값은 KP 쪽(`farBig` false)이고, `KorTbt`가 설정에서 켭니다.
    - **근거·테스트:** 2.1.2-beta.5 로그(#64). `NearFitTest`의 farBig 경우를 봅니다(2,400 m·5,000 m의 막대 90, 600 m부터 그대로, 목적지는 아이콘, 거리 없음은 그림(#109), 미루기 붙잡기와 그린 것이 없을 때의 그림(#109), 묵은 거리의 그림, 뛴 거리 붙잡기, 끄면 KP, 출구 23 → 오른쪽 유지 14에서 D 1,050 m와 막대가 이어짐·번호가 바뀐 회전은 새로 시작(#108), 회전 없음 + 각도 -120의 그림, 157도부터 유턴 그림, 각도 없는 회전 없음과 각도가 와도 출발은 아이콘(#136)).
  - KP 2.4.10은 진단 줄 한도를 300에서 1200으로 올렸지만 이 모드는 300으로 둡니다(PR #74). `kor_tbt_log`를 켜면 그 줄이 쌓이고, HMG-API 앱 Logs 탭은 공식 모드와 함께 쓰는 `log.log`의 마지막 64KB만 보여 주기 때문입니다.
  - **곧 회전 게이지(단속 정보 프레임 막대, 2026-11-27, [#96](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/96)):** 계기판은 곧 회전 큰 그림 옆의 거리 게이지를 `updateTBTInfo`의 막대 인자가 아니라, 순정 내비(`com.mnsoft.navi`)가 보내는 **단속 정보 프레임**(`NavigationCluster.updateTBTTrapInfo`·`updateTBTTrapInfoNew`)의 막대 칸(`barGraphLevel`)으로 그립니다. KP가 2026-11-09 차 로그로 찾았고, 회전 프레임 막대만 보낸 시험판에서는 게이지가 늘 비어 있었습니다.
    - 이 모드도 2.1.2까지는 KP의 `TrapBar`를 가져오지 않아 같았습니다(`PhoneBarOut`은 아무것도 보내지 않음). 그래서 2.1.2-beta.5 주행에서 게이지가 비어 있었고, 로그의 막대 값(90→10)은 보낸 값일 뿐이었습니다.
    - 지금은 KP와 같게 합니다.
      - DiPO의 `CpTurnsFit`이 막대(곧 회전이면 10~90, 먼 회전 칸이면 0, 안내가 끝나면 `NONE`)를 `PhoneBarOut`으로 방송합니다(`io.github.jayparklab.nx4kor.PHONE_BAR`, 값이 바뀔 때와 10초마다).
      - 진입 클래스가 순정 내비 프로세스에서 `TrapBar`를 겁니다(`kor_tbt` 켬). `TrapBar`는 단속 정보 프레임의 **막대 칸만** 폰 막대로 바꿉니다. 단속 카메라·제한속도 같은 다른 칸은 순정 값 그대로입니다.
      - 방송이 오면 순정이 마지막으로 보낸 단속 정보에 막대만 바꿔 다시 보냅니다(200 ms 간격 이상, 순정 호출을 한 번도 못 봤으면 보내지 않음). 다시 보내는 사이 순정 호출이 끼어들면 최신 순정 값으로 한 번 더 보냅니다.
      - 순정 막대로 되돌리는 때: 안내가 끝난 `NONE` 방송, 폰 안내가 끝난 뒤의 다음 순정 단속 정보 호출, 방송이 3분 끊긴 때(시계). 그리고 이 모드에만 있는 두 경우(PR #98 리뷰 2·3, KP에는 없음):
        - DiPO가 공식 모드에 비켜 줄 때(`TbtGate.yielding`). 그동안은 `turn()`이 돌지 않아 막대도 보내지 않으므로, 비켜 주기에 들어갈 때 `NONE`을 보냅니다. 다시 들으면 바뀐 막대를 바로 보냅니다.
        - HMG-API 앱에서 모드를 끌 때. DiPO가 `NONE`을 보냅니다. 이름 훅은 HMG-API의 모드 끔 감싸기(`mod.hook` 지점만)가 없어 `TrapBar`가 직접 `mod.enabled()`를 봅니다. 꺼져 있으면 순정 호출을 폰 안내가 아닌 것처럼 그대로 보내고(최신 순정 값은 기억), 방송은 `NONE`으로 봅니다.
      - 폰 안내 여부는 카플레이만 봅니다(`Car.carPlayGuiding`, PR #98 리뷰 5). 막대를 보내는 쪽이 DiPO뿐이기 때문입니다. KP는 안드로이드 오토도 보내 `Car.phoneGuiding`을 썼습니다.
    - 두 메서드는 HMG-API map에 없어 그 프로세스에서 이름으로 겁니다(`Hooks.findAndHookMethod`, KP와 같음). 그래서 `mod.json` `hooks.points`에는 없습니다. 이 차에 그 메서드가 없으면 한 줄 남기고 아무것도 하지 않습니다(객체 판은 칸이 모두 `public int`일 때만).
    - KP는 순정 내비의 다른 계기판 호출에도 훅을 걸어 거기서도 되돌릴지 봤지만(`Wireless.navigation`), 이 모드는 그 호출에 훅을 걸지 않습니다(순정 내비가 폰 안내 중 계기판에 끼어드는 것은 공식 모드가 막음). 위의 경우(세 가지와 이 모드에만 있는 두 경우, 모두 다섯)로 되돌립니다.
    - 공식 무선 모드는 단속 정보 프레임을 건드리지 않습니다(2.2.0-rc.9 `hooks.jar`에 그 이름이 없음. 2.2.0은 같은 코드).
    - 기록(모두 숫자만)
      - 설치: `navigation (NX4 KOR): phone turn bar goes into the stock trap frame (N hooks)`
      - 처음 받은 방송: `… first phone turn bar heard (B), stock trap frame seen: yes|no`. 처음 본 순정 호출: `… first stock trap frame (17 ints|object, bar B)`. 둘 다 한 번씩입니다(PR #98 리뷰 4). 차에서 게이지가 비어 있을 때 "방송이 오지 않음"과 "순정 단속 정보 프레임을 아직 못 봄"을 가르려는 것입니다.
      - 막대를 바꾸거나 다시 보낸 줄은 프로세스마다 30줄까지입니다.
    - 테스트: `tests/tools/trapbar/`(KP의 PC 테스트 틀, 가짜 시계·대기열·계기판)로 `TrapBarTest`를 돌립니다. `PhoneBarOut`이 `PhoneBar`와 이름·값·간격이 같은지, DiPO 방송이 방송 이름으로 `TrapBar`까지 닿는지, 모드 끔(`modOff`), 처음 방송·처음 순정 호출 줄(`firstLines`)도 봅니다.
  - KP의 순정 층 `CpTurns`(설정 `tbt_fit` 끔)와 무선 전환 뒤 다시 요청 `RgAsk`는 가져오지 않았습니다(무선 전환 뒤 다시 요청은 공식 모드가 함).
  - 공식 모드의 iAP2 스텁 4개(`hooks/stubs/com/tcc/iap2`, 컴파일할 때만 쓰고 `hooks.jar`에는 넣지 않음).
- **빌드:** `scripts/build-hooks.sh`가 `hooks/src`를 HMG-API 런타임 소스(`HMGAPI_SRC`의 `core/runtime`)에 대고 컴파일해 d8로 `hooks.jar`를 만듭니다(Android SDK, `ANDROID_HOME`). `scripts/build.sh`가 그것을 모드에 넣어 서명합니다.
- **테스트**(`tests/mod-test.sh`): HMG-API 엔진의 `HookPlan`에 이 모드와 공식 모드 2.2.0의 훅 선언(`tests/fixtures/wireless-carplay-aa-2.2.0-hooks.json`, rc.9와 훅 지점이 같음)을 NX4 map 지점(`tests/fixtures/nx4-map-points.txt`, 2026-11-25 Car Report의 393점)으로 함께 올려 둘 다 올라오는지, `replace`를 하나라도 섞으면 공식 모드가 꺼지는지를 봅니다. `hooks.jar` 덱스에 이 모드의 클래스만 들었는지도 봅니다.
- **한계(차에서 확인):**
  - 리스너 둘이 같은 종류(4096)로 함께 받는지는 iAP2 서버 소스가 없어 차에서만 확인됩니다. 이 모드의 리스너가 아무것도 받지 못하면 공식 모드가 그대로 보내고, 공식 모드가 받지 못하면 이 모드가 혼자 보냅니다. 받다가 이 모드만 끊기면 3초 뒤 비켜 줍니다(위 3). HMG-API 기록의 `CarPlay (NX4 KOR): route guidance reaches this listener`가 받은 표시입니다.
  - 남의 멈춤을 2초 미루므로, 카플레이가 끝난 뒤 계기판의 화살표가 지워지기까지 2초쯤 걸립니다.
  - 무선(동글, #48)에서는 공식 모드가 자기 블루투스 브리지 세션의 끝(`disconnected`)을 거르지만, 이 모드는 그 세션을 알 수 없어 거르지 못합니다. 무선 카플레이에서 길안내가 잠깐 지워졌다 다시 나오는지 봅니다.
  - 공식 모드가 iAP2를 카플레이 채널로 넘길 때(무선 카플레이 세션마다 한 번: 기본은 카플레이 채널로 iAP2가 처음 들어올 때, 그 전에 블루투스가 끊기면 그때) 그 넘기기가 순정 iAP2 서버의 예외로 실패하면 그 세션 동안 폰이 길안내를 보내지 않습니다. 이 모드가 iAP2 서버에서 다시 부릅니다(아래 "[카플레이 채널 넘기기 다시 부르기](#카플레이-채널-넘기기-다시-부르기-hooks-131)", #131).

### 카플레이 채널 넘기기 다시 부르기 (`hooks/`, #131)

- **증상(2026-12-03 차 기록, [#131](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/131)):** 부팅 직후 무선 카플레이가 붙은 뒤 블루투스가 끊기자 계기판에 길안내가 나오지 않았습니다. 카플레이를 끊었다 다시 붙이니 나왔습니다. 그사이 Now Playing도 오지 않습니다(같은 iAP2 세션).
- **흐름:** 공식 무선 모드(DiPO의 `Bridge`)는 무선 카플레이 세션마다 한 번 iAP2를 카플레이 채널(component 5)로 넘기라고 iAP2 서버에 방송합니다(`com.ev6.cpwl.BT_ATTACHED`). 기본은 카플레이 채널로 iAP2가 처음 들어올 때(`iAP2 data from CarPlay channel`)이고, 그 전에 블루투스가 끊기면 그때(`bluetooth dropped during wireless CarPlay`), `persist.ev6.cpwl.handover=created`이면 세션이 만들어질 때(`session created`)입니다(공식 모드 기록 `iAP2 handover to CarPlay channel requested (…)`). #131 기록은 블루투스가 끊긴 때였습니다. iAP2 서버의 공식 모드(`Wireless.btAttach`)는 메인 스레드에서 `receive_disconnect(4)` 다음 바로 `receive_connect(5)`를 부릅니다.
- **원인(순정 iAP2 서버 260902를 풀어 봄. 서버 파일은 올리지 않음):**
  - `receive_disconnect`는 끊기를 서버의 작업 스레드 큐에 넣기만 합니다. `receive_connect`는 메인 스레드에서 연결 정보(`Iap2InitInformationMsg.init` → `initVariable`)를 다시 만든 뒤 큐에 연결을 넣습니다.
  - 같은 때 작업 스레드도 끊기를 처리하며 같은 `init` → `initVariable`을 돕니다. 그 안의 `InitSupportLanguage`는 정적 필드에 새 언어 배열(길이 2)을 넣고 필드를 다시 읽어 `[1]`에 씁니다. 두 스레드가 겹치면 다른 스레드가 막 넣은 배열을 읽고, 길이가 아직 0으로 보이면 `ArrayIndexOutOfBoundsException: length=0; index=1`로 던집니다.
  - `receive_connect`는 `init`이 던지면 큐에 아무것도 넣지 않고 끝납니다. 그래서 component 5 세션이 시작되지 않고 서버 상태도 바뀌지 않습니다. DiPO에는 아무 신호가 없어 공식 모드의 다시 붙이기(`Reattach`: 연결 실패, component 5 끊김, 채널 송신 막힘에만 돎)도 돌지 않습니다.
  - 처음 붙을 때(component 4)는 앞선 끊기가 없어 이 경합이 없습니다. 넘기기와 다시 붙이기만 겹칩니다.
- **이 모드가 하는 일**(iAP2 서버 프로세스 안, `hooks/src/.../hook/Iap2Handover.java`):
  - `iap2.service.receive_connect`·`receive_disconnect`에 `observe`만 겁니다. 공식 모드는 이 둘을 `Points.call`로 부르기만 하고 훅 지점으로 선언하지 않아 겹치지 않습니다. 인자·결과·예외는 바꾸지 않습니다.
  - 남이 부른 `receive_connect(5)`가 던지면, 같은 서비스에 같은 인자로 0.3초, 1초, 3초 뒤 메인 스레드에서 다시 부릅니다(최대 3번, 모두 4.3초). 공식 다시 붙이기가 준비를 기다리는 8초 안에 끝납니다. 던진 호출은 아무것도 바꾸지 않았고, 나중에 부르는 호출과 겹치는 끊기가 없어 다시 부르면 넘기기가 하려던 대로 component 5가 시작됩니다.
  - 그사이 누가 `receive_connect`(어느 component든: 공식 다시 붙이기, USB 폰)나 `receive_disconnect(5)`(공식 모드의 끊기·다시 붙이기)를 부르면 그만둡니다. 그래서 공식 모드와 둘이 붙이지 않습니다. 그 호출이 다시 던지면 거기서 새로 셉니다. 이 모드가 부른 호출은 남의 호출로 치지 않습니다(부르는 동안 그 스레드를 적어 둠).
  - DiPO에서 넘기기를 다시 요청하는 안(`BT_ATTACHED` 다시 보내기)은 고르지 않았습니다. 그 길도 끊기 다음 바로 연결을 불러 같은 경합을 다시 만듭니다.
  - component 4(블루투스 세션)가 던지는 것은 다시 부르지 않습니다(위처럼 경합이 없음. 생기면 따로 봅니다).
  - `kor_tbt`와 상관없이 돕니다(길안내뿐 아니라 Now Playing도 같은 세션). HMG-API 앱에서 모드를 끄면 다시 부르지 않습니다.
- **기록:** HMG-API 기록에 `[nx4-kor] iAP2 server (NX4 KOR, #131): …`로 남습니다(진단 기록의 `logs/hmgapi-log.log`).
  - 시작: `calls receive_connect(5) again if it throws (the official mod's CarPlay channel handover)` 한 줄(iAP2 서버가 뜰 때).
  - 실패: `receive_connect(5) threw ArrayIndexOutOfBoundsException: length=0; index=1: calling it again in 300 ms (#1 of 3)`
  - 다시 부른 결과: `receive_connect(5) again #1 went through, 300 ms after the first failure`, 또 던지면 `… again #1 threw …: calling it again in 1000 ms (#2 of 3)`, 3번째도 던지면 `… giving up (component 5 stays down until CarPlay reconnects)`.
  - 그만둠: `receive_disconnect(5) was called: call again #1 dropped`, `receive_connect(2) was called: …`, HMG-API 앱에서 끔.
  - 넘기기가 되면 줄이 없습니다. 프로세스마다 60줄까지입니다.
- **성능:** iAP2 연결·끊기 호출(연결마다 몇 번)마다 HMG-API 훅 디스패치와 정수 비교 몇 번이 더해집니다. 다시 부르기는 실패했을 때만 메인 Looper에 최대 3번 올리고, 락은 상태를 바꾸는 동안만 잡습니다(다시 부르는 호출은 락 밖). 문자열은 줄을 쓸 때만 만듭니다.
- **테스트:** `tests/tools/iap2handover/Iap2HandoverTest`. TrapBar 테스트 틀(가짜 시계·대기열·`ModContext`)에서 가짜 `Param`이 원래 메서드의 예외를 받고, 가짜 `Points.call`이 테스트의 가짜 iAP2 서버(훅이 걸린 순정처럼 before·원래·after)로 갑니다. 진입 클래스부터 돌려 거는 곳, 넘기기가 될 때, 0.3·1·3초와 포기, 우리 호출 구별, 끊기·다른 연결·공식 다시 붙이기에 그만두기, 새로 세기, component 4, 모드 끔, 60줄을 봅니다.
- **한계(차에서 확인):** 경합이 `InitSupportLanguage`라는 것은 풀어 본 코드와 기록의 예외로 정했습니다. 다시 부른 연결이 component 5 세션을 시작하고(`iAP2 connected comp=5`·`connect success comp=5`) 공식 모드의 길안내 다시 요청(`RgWatch`)으로 길안내가 다시 오는지는 차에서 봅니다(아래 "차에서 확인할 것"). 3번 모두 던지면 전처럼 그 세션 동안 길안내가 오지 않습니다(DiPO에 신호가 없어 공식 다시 붙이기도 돌지 않음, 카플레이를 다시 붙여야 함). 차에서 그런 경우가 보이면 DiPO 쪽 안을 따로 봅니다.

### 카플레이 차선 (`hooks/`, #90)

- **증상([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90)):** 카플레이로 길안내를 받을 때 차선 안내가 계기판에 나오지 않습니다. `CarPlay lane 122:` 세션 요약의 `received`가 늘 0입니다(DiPO에 차선 안내가 한 번도 오지 않음). 길안내 앱(TMAP, 네이버 지도, 카카오내비)은 차선을 보내고 있습니다.
- **원인(이 차의 순정 `libiap2session.so` 260902를 직접 풀어 확인. 라이브러리는 올리지 않음):**
  - 라이브러리는 폰이 보낸 메시지의 처리 함수를 표 `iAP2CtlHandleMsgFuncList`(45줄)에서 메시지 번호로 찾고, 처음 맞는 줄을 씁니다(`iAP2ControlSessionHandleMsg`). 그 표의 차선 안내 줄(LaneGuidanceInformation, 처리 함수 `iAP2ControlLaneGuidanceInformation`)의 번호가 바로 위 회전 안내 줄(RouteGuidanceManeuverUpdate)과 같은 0x5202입니다. 0x5204인 줄은 없습니다. 그래서 차선 안내는 라이브러리 안에서 버려지고 Java(DiPO)까지 오지 않습니다. 길안내 메시지 목록 `iAP2CtlRouteGuidanceMsgs`에는 0x5200~0x5204가 다 있습니다.
  - 그 줄만 0x5204로 고쳐도 풀리지 않습니다. `iAP2ControlLaneGuidanceInformation`은 묶음을 풀 함수로 `iAP2ControlLaneGuidanceInformationGetPointer`를 넘기는데, 이 함수가 차선(항목 2)에 돌려주는 `iAP2ControlLaneInformationGroup`은 아무것도 하지 않는 빈 함수입니다. 또 차선 목록 `iAP2LaneGuidanceInformationList`의 항목 넷의 종류(5, 5, 0x0d 묶음, 0x0a 글)가 실제 메시지와 맞지 않습니다.
  - 묶음을 풀 함수를 넘기지 않으면(NULL) 묶음을 푸는 `iAP2SessionPacketParseParamListNew`가 `iAP2SessionPacketSetNotifyDataWithoutCb`로 가서 값을 바이트 그대로 베낍니다. 종류 0x0b는 "바이트 그대로"입니다(`iAP2SessionPacketGetNotifyDataLenByType`가 길이 + 6을 잡고, 두 SetNotifyData가 길이만큼 베낌). 처리 함수는 DiPO에 알림 122로 넘깁니다. 차선 하나의 하위 항목은 라이브러리의 `iAP2LaneInformationGroupList`에 0~3(종류 5, 8, 5, 5)으로 있습니다.
- **이 모드가 하는 일**(순정 iAP2 서버 프로세스 안, `hooks/src/.../hook/Iap2Lanes.java`):
  - 라이브러리가 올라온 뒤 그 프로세스의 메모리에서 여섯 곳을 바꿉니다. 파일은 그대로이고, iAP2 서버가 다시 뜨면(재부팅) 순정으로 돌아갑니다.
    - 코드 한 곳(파일 위치 0x23690, 2바이트): 묶음을 풀 함수를 넘기지 않게 합니다(`iAP2ControlLaneGuidanceInformationGetPointer`를 싣던 `add r0, pc` 자리에 `movs r0, #0`).
    - 데이터 네 곳(0x33b7c·0x33b94·0x33bac·0x33bc4): `iAP2LaneGuidanceInformationList` 항목 넷(24바이트씩)의 종류 칸(+4)을 0x0b(바이트 그대로)로 바꿉니다.
    - 데이터 한 곳(0x30c80): 차선 안내 줄의 번호를 0x5204로 바꿉니다. 이것을 맨 끝에 씁니다. 이것이 쓰이기 전에는 차선 메시지가 위의 곳에 닿지 않으므로, 중간에 못 쓰면 순정과 같습니다.
  - 이 차의 순정 라이브러리(파일 md5 `fc7cb675b46a44bd893a1edc054c5e71`)일 때만 씁니다. 여섯 곳이 모두 라이브러리 자리(`/proc/self/maps`에서 코드는 읽기+실행, 데이터는 읽기+쓰기)에 있고 순정 바이트(곳마다 md5)여야 합니다. 하나라도 아니면 하나도 쓰지 않고 까닭을 한 줄 남깁니다. 다 쓴 뒤 다시 읽어 맞는지 봅니다. 모두 이미 바뀌어 있으면 그대로 둡니다.
  - 위치는 파일 위치입니다. 데이터는 메모리에서 파일 위치보다 0x1000 뒤에 있어, 라이브러리 ELF 머리의 PT_LOAD 구역으로 주소를 셉니다.
  - HMG-API의 네이티브 패치(`mod.json` `hooks.native`)로는 하지 못합니다. 그 패치는 코드 구역만 받고, 쓴 뒤 페이지를 읽기+실행으로 돌려놓습니다(데이터 페이지는 쓰기가 남아야 함). 그래서 코드는 HMG-API의 쓰개(`Bridge.pokeNative`: 쓰는 동안만 쓰기 가능, 명령 캐시 비움)로, 데이터는 그냥 저장(`libcore.io.Memory.pokeByteArray`)으로 씁니다. 둘 다 리플렉션으로 부릅니다.
  - 라이브러리가 올라오는 때를 `framework.runtime.load`·`load_library`의 `observe`로 봅니다(결과를 바꾸지 않음). 훅을 걸 때 드물게 이미 올라와 있으면 바로 씁니다. 프로세스마다 한 번입니다.
  - DiPO에서는 차선 메시지(알림 122)의 항목이 바이트 그대로(종류 11) 옵니다. `dipo/LaneBytes.java`가 읽습니다: 항목 1은 차선 안내 번호(2바이트), 항목 2는 차선 하나씩입니다. 차선 안은 하위 항목이 끝까지 이어지고, 하나는 "크기 2바이트(이 머리 4바이트 포함)·id 2바이트·값"입니다(id 1 상태, 2 화살표 각도, 3 경로 각도를 씀. 0 차선 번호와 다른 id는 건너뜀). 차선 머리에 그 항목 자신의 머리(id 2)가 한 번 더 붙은 꼴도 읽습니다. `CpTurnsFit.lanes`가 전처럼 계기판 0xF1 프레임(8차선까지)으로 보냅니다. 못 읽는 차선이 있으면 그 메시지는 보내지 않고(계기판은 보이던 것을 둠) 프로세스마다 한 줄 남깁니다.
  - 경로 각도의 방향이 차선 화살표의 방향 중에 없으면, 그 방향도 그 차선의 화살표(경로 위)로 보고 앞에 둡니다(`LaneArrows.lane`. 3칸에 넣을 때 밀려나지 않게). 경로 각도가 화살표 각도 중 하나면 전과 같습니다. 다른 260902 차의 기록(2026-11-30)에서 TMAP·카카오내비가 직진을 이렇게 경로 각도로만 보냈습니다(직진만 가는 차선은 화살표 각도가 없고, "직진 + 우회전"은 화살표 [90], 경로 [0]). 이 차에서는 아직 보지 못했고 차에서 확인합니다.
  - `kor_tbt`와 `kor_tbt_lanes`(둘 다 기본 켬)가 켜져 있고, 라이브러리가 올라올 때 HMG-API 앱에서 이 모드가 켜져 있어야 합니다. 끄면 라이브러리를 바꾸지 않습니다. 바꾼 메모리는 iAP2 서버가 다시 뜰 때까지 남으므로 끄는 것도 재부팅해야 적용됩니다.
- **기록:** HMG-API 기록에 `[nx4-kor] iAP2 server (NX4 KOR, #90): …`로 한 줄 남습니다(진단 기록의 `logs/hmgapi-log.log`).
  - 됨: `the lane message (0x5204) is let through to DiPO (6 places written in memory)`
  - 쓰지 않음: `not this car's library (md5 …): this mod writes nothing`(다른 패키지가 파일을 고쳐 두었을 수도 있어 차선이 나오는지는 말하지 않음), `not the stock bytes (other at 0x… | partly changed already): this mod writes nothing`, `0x… isn't mapped read+write|read+exec at 0x…`, `couldn't write at 0x… (n of 6 written; …)`, `off (setting kor_tbt|kor_tbt_lanes)`, `turned off in the HMG-API app`, 이미 됨: `was already let through`
  - DiPO: `CarPlay lane 122:` 세션 요약 끝에 `bytesRead=`(바이트로 온 차선을 읽은 메시지 수)·`bytesUnread=`(못 읽어 버린 수)가 붙습니다. 처음 읽을 때 `lane bytes read`, 처음 못 읽을 때 `lane bytes unread` 요약이 나오고, 못 읽은 차선의 바이트(64바이트까지)가 `CarPlay lane 122: a lane's bytes didn't read (…)` 한 줄로 남습니다. `kor_tbt_log`를 켜면 연결마다 첫 메시지가 `CarPlay diag: lane 122 bytes items=<항목 수> <id>/<종류>/<크기>=<바이트>…`로 남습니다(항목마다 48바이트까지. 항목 3 차선 설명 글은 크기만).
- **성능:** iAP2 서버가 뜰 때 한 번 라이브러리 파일(약 210 KB)의 md5, ELF 머리 512바이트, `/proc/self/maps`를 읽고 여섯 곳을 짧게 읽고 씁니다. 라이브러리가 올라오기 전에는 다른 라이브러리 load마다 `/proc/self/maps`를 한 번 읽고(iAP2 서버가 뜰 때 몇 번), 그 뒤 load 훅은 바로 돌아갑니다. DiPO에서는 차선 메시지마다(폰이 차선 안내를 바꿀 때) 차선 8개까지 각 차선의 바이트(수십 바이트)를 서너 번 훑습니다(머리 세기·자리 적기·값 읽기). 새로 만드는 것은 차선마다 작은 배열 몇 개입니다.
- **테스트:** `tests/tools/iap2lanes/Iap2LanesTest`(TrapBar 테스트 틀에 가짜 `/proc/self/maps`·ELF 머리 파일·메모리. 차 라이브러리는 쓰지 않음. 진입 클래스부터 "let through" 줄까지 한 번에 도는 것 포함)와 `NearFitTest`의 차선 부분(`LaneBytes`, `laneFrame`, `LaneArrows.lane`, `itemsLine`).
- **한계(차에서 확인):** 여섯 곳과 차선 하위 항목의 꼴은 이 차의 라이브러리를 직접 풀어 확인했습니다. 앱마다 차선을 어떻게 보내는지(위 경로 각도 규칙, 테스트의 예시 바이트)는 다른 260902 차의 기록(2026-11-30, TMAP·네이버 지도·카카오내비)에서 왔고 이 차에서는 아직 보지 못했습니다. 계기판에 차선이 나오는지, 앱마다 화살표와 색이 맞는지는 차에서 봅니다(아래 "차에서 확인할 것"). 라이브러리 판이 다르면 아무것도 쓰지 않습니다.
### 카플레이 그림 멈춤 복구 (`hooks/`, #122)

- **증상([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)):** 카플레이 화면이 멈추거나 검게 남고 소리는 계속 나다가, 카플레이를 나갔다 들어와야 돌아오는 경우입니다. #122의 "카플레이 버튼을 누르면 검은 화면 뒤 메뉴로 돌아옴"이 세션은 살아 있는데 그림만 안 오는 경우라면 이것으로 돌아올 수 있습니다. 세션 자체가 끊긴 경우에는 돌아오지 않습니다(무선 다시 붙이기는 따로 다룸).
- **원인(순정 DiPO):** 순정 카플레이 라이브러리는 화면 디코더가 실패하면(`CarPlayService.onNotifyDecodeFailure(int)`) 또는 화면 스트림이 시간 초과되면(`onScreenTimeout()`) DiPO에 알리지만, DiPO는 둘 다 기록만 합니다. 폰에 새 키 프레임(그림 한 장 전체)을 요청하는 `forceKeyFrame()`은 아무도 부르지 않습니다. 그래서 디코더가 그림을 내지 못하게 되면, 카플레이를 다시 열어 렌더러와 스트림이 새로 설 때까지 그림이 멈춘 채 남습니다. 다른 차(미국 EV6 260507)에서 같은 보정을 넣은 결과, 하루 주행에서 화면 시간 초과 4번·디코더 실패 1번이 모두 바로 새 그림으로 돌아왔습니다(아래 출처의 공식 모드 PR 본문).
- **이 모드가 하는 일**(DiPO 프로세스 `com.daudio.app.dipo` 안, `hooks/src/.../hook/CpKeyFrame.java`, 판단은 `KeyFrameGate.java`):
  - `dipo.carplay.decode_failure`·`dipo.carplay.screen_timeout`에 `observe`만 겁니다(원래 메서드 뒤, 인자·결과·예외는 그대로). `replace`를 쓰지 않으므로 공식 모드와 겹치지 않습니다([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)). 공식 모드 2.2.0은 이 세 지점을 쓰지 않습니다.
  - 디코더 실패(종류 1 출력 없음, 2 시퀀스 헤더, 3 검은 화면)나 화면 시간 초과가 오면, 그 콜백이 온 `CarPlayService`에 `dipo.carplay.force_key_frame`(`forceKeyFrame()`)을 `Points.call`로 부릅니다. 종류 0은 라이브러리가 검은 화면 횟수를 되돌리는 알림이라 부르지 않고, 모르는 종류도 부르지 않습니다.
  - 마지막 요청 2초 안에는 다시 부르지 않습니다. 키 프레임은 커서, 느린 Wi-Fi에서 더 자주 요청하면 멈춤이 더 길어질 수 있습니다. 시간에 맞춰 주기적으로 요청하지는 않습니다(Wi-Fi에서 요청마다 데이터가 한꺼번에 늘어남. 출처에서도 기본 꺼짐).
  - 부르는 것은 콜백 스레드가 아니라 이 부분의 스레드(`nx4kor-cp-keyframe`)입니다. 콜백은 화면 스트림을 읽는 스레드일 수 있어 막지 않습니다. 이 스레드는 두 지점이 처음 불릴 때 띄웁니다(아무 일이 없는 주행에는 없음).
  - 먼저 세 지점(`forceKeyFrame()`과 두 콜백)이 이 차의 map에 있는지 모두 찾고, 하나라도 없으면 아무것도 걸지 않습니다(오류 한 줄). 한 지점만 걸린 채 "didn't start" 줄이 남지 않게 합니다(PR #144 리뷰 2).
  - `kor_tbt`와 상관없이 돕니다(그림이지 길안내가 아님). DiPO 부분(`KorTbt`, 앱 파트)에 넣지 않은 까닭은 DiPO의 클래스가 필요 없어서입니다(서비스는 콜백과 함께 옴). 설정 `cp_key_frame`(기본 켬)을 끄면 아무것도 하지 않습니다. HMG-API 앱에서 모드를 끄면 HMG-API가 훅을 건너뛰고, 이미 대기열에 있던 요청도 부르지 않습니다.
- **공식 모드가 같은 일을 하게 되면:** 공식 무선 모드에 같은 일을 넣는 PR([Open-HMG/hmgapi-wireless-cp-aa#16](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/pull/16), 2026-12-04 열린 초안)이 합쳐져 그 판을 쓰면 두 모드가 한 번씩 요청하게 됩니다. 그때 HMG-API 앱에서 `cp_key_frame`을 끕니다. 두 훅은 모두 `observe`라 함께 켜지는 데는 문제가 없습니다. 그 판을 테스트 픽스처(`tests/fixtures/wireless-carplay-aa-*-hooks.json`)로 올리면 `tests/mod/engine.sh`의 HMG-API 훅 계획 검사(DiPO 디코더 실패·화면 시간 초과는 이 모드만)가 깨져 알려 줍니다. 그때 `cp_key_frame`의 기본값을 끌지, 공식 모드가 같은 지점을 선언하면 이 모드가 스스로 비킬지 정합니다([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)에 적어 둠, PR #144 리뷰 3).
- **기록:** HMG-API 기록에 `[nx4-kor] CarPlay picture (NX4 KOR, #122): …`로 남습니다(진단 기록의 `logs/hmgapi-log.log`). 세 지점은 이 차에서 걸거나 불러 본 적이 없어(`docs/hook-map.md`), 두 지점이 불릴 때마다 한 줄씩 남겨 차에서 확인합니다.
  - 시작(DiPO가 뜰 때 한 줄): `asks the iPhone for a key frame after a decoder failure or a screen timeout (2 s apart at most, none on a timer); a line for each call of the two, 100 lines a process`. 설정을 끄면 `off (setting cp_key_frame): …`, 세 지점 중 하나가 map에 없거나 훅이 거절되면 `asking for a key frame didn't start` 오류 줄입니다.
  - 요청: `decode_failure(2, sequence header) called: key frame asked (the last 5300 ms ago), forceKeyFrame() returned …`, `screen_timeout called: key frame asked (the first in this process), …`. `forceKeyFrame()`이 던지면 `forceKeyFrame() threw <순정 예외>`입니다.
  - 2초 안: `screen_timeout called: inside the 2 s gap (asked 640 ms ago), not asked again`. 종류 0·모르는 종류: `decode_failure(0, reset) called: not a failure, nothing asked`.
  - 줄 끝에 그 프로세스의 횟수(실패·시간 초과·요청·2초 안·초기화)를 붙입니다. 프로세스마다 100줄까지이고, 그중 실패가 아닌 것(종류 0·모르는 종류)은 10줄까지입니다. 100줄 뒤에도 요청은 계속하고 줄만 남기지 않습니다(마지막 줄 끝에 `(100 lines: no more in this process)`).
- **성능:** 두 콜백(멈출 때만 옴)마다 HMG-API 훅 디스패치와, 락 안의 정수 비교 몇 번이 더해집니다. 문자열과 대기열 일은 줄이나 요청이 있을 때만 만들고, 줄 한도가 찬 뒤 2초 안의 호출이나 종류 0이 잦아도 아무것도 만들지 않습니다(같은 `NONE` 객체). `forceKeyFrame()`은 2초에 한 번까지 이 부분의 스레드에서 부르고, 스레드는 처음 불릴 때 하나만 띄웁니다. 주기 요청이 없어 평소에는 아무 일도 하지 않습니다.
- **테스트:** `tests/tools/keyframe/CpKeyFrameTest`(`static` 영역 `tests/mod/static.sh`가 돌림). TrapBar 테스트 틀(가짜 시계·대기열·`ModContext`, 가짜 `Points.call`이 테스트로 감, 가짜 `Points.method`)에서 진입 클래스부터 돌립니다. 거는 곳(DiPO만, `kor_tbt`를 꺼도, 한 번), 설정을 끔, 세 지점(`forceKeyFrame()`과 두 콜백) 중 하나가 없을 때(아무것도 걸지 않음, PR #144 리뷰 2·6), 콜백 스레드에서 부르지 않음, 2초 경계(1999·2000 ms), 주기 요청 없음, 종류 0·모르는 종류, 예외, 모드 끔, 인자·결과 그대로, 줄 한도와 그 뒤의 요청, 스레드 하나, `KeyFrameGate`만 따로 봅니다.
- **출처:** 판단(종류 1~3, 2초 간격)은 lemoyneiv/gen5w-suite `d7fb3da`의 `patches/wireless-picture/Keyframes.java`(AGPL-3.0), 배선은 그것을 공식 무선 모드에 넣는 위 PR #16의 `Dipo.picture()`(AGPL-3.0)를 따랐습니다(`NOTICE.md`).
- **한계(차에서 확인):** 두 지점이 이 차에서 걸리는지(HMG-API가 거절하지 않는지), 실제로 불리는지, `forceKeyFrame()`이 무엇을 돌려주고 그 뒤 그림이 돌아오는지는 차에서 봅니다(아래 "차에서 확인할 것"). 디코더가 아무것도 알리지 않고 멈추면 이 보정은 돌지 않습니다(출처는 그때를 위해 주기 요청을 두었지만 기본 꺼짐이고, 2시간 주행에서 그것 없이 멈춤이 없었음).

### 뒷좌석 벨트 조회 기록 (`hooks/`, #126)

- **하는 일(2026-12-03 사용자 요청):** 국내 NX4에서 누가 언제 뒷좌석 안전벨트 버클이나 SBR 매트(착석 감지) 값을 묻는지 HMG-API 기록에 남깁니다. 뒷좌석 벨트 경고음이 울린 시각과 맞춰 보려는 것입니다([#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126)). 값을 바꾸지 않습니다. 경고를 끄는 훅은 [#127](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/127)에서 다룹니다.
- **대상 메서드:** 순정 HSCAN 서비스 `ITM_HSCANService`(map `framework.hscan_service`)의 메서드 중 이름에 벨트(`Blt`·`belt`)나 `SBR`가 들고, `getRr`로 시작하거나 get·is로 시작하며 `rear`가 든 것입니다(`BeltLog.rear`).
  - 다른 Gen5W 차의 Tilepad 리포트에 나온 이름은 `getRrLfgStBltSwSta`·`getRrCtrStBltSwSta`·`getRrRtStBltSwSta`(좌·중·우 버클)와 `getRrLftSBRMATSwSta`·`getRrRhtSBRMATSwSta`(좌·우 매트)입니다.
  - NX4 map 393점에는 이 메서드가 없어 이름으로 겁니다(`points`에 없음).
- **거는 곳:** HSCAN을 쓰는 앱 프로세스마다, 그 앱의 클래스로더로 찾아 한 번 겁니다(`Nx4KorHooks.appLoaded` → `RearBelt.app`).
  - **까닭(PR #129 리뷰 1):** `ITM_HSCANService`는 `/system/framework/com.hkmc.ext.hcan.jar`에 있습니다. 이 jar는 boot classpath가 아니라 공유 라이브러리(`uses-library`)라, 쓰는 앱마다 자기 클래스로더에 따로 읽습니다.
    - 근거: 차의 `/system/etc/permissions/com.hkmc.ext.hcan.xml`(진단 기록 `permissions-ls.txt`), HMG-API `MapCheck`("the framework jars the map lists that aren't on it (com.hkmc.ext.hcan …)"), HSCAN을 부를 때 이 jar로 `PathClassLoader`를 따로 만드는 HMG-API `Hub`.
    - 그래서 zygote의 boot 클래스로더(`Points.cls(null, …)`)로는 찾지 못합니다. zygote에서 jar를 따로 읽어 걸어도, 앱이 다시 읽은 다른 클래스에는 훅이 걸리지 않습니다.
  - **zygote:** boot 클래스로더로 한 번 찾아 봅니다(`Nx4KorHooks.zygoteInit` → `RearBelt.zygote`). boot classpath에 HSCAN이 있는 펌웨어면 여기서 모든 앱에 한 번에 걸고, 앱에서는 다시 찾지 않습니다.
  - **앱:** HSCAN 라이브러리가 없는 앱(대부분)은 클래스를 못 찾고 줄 없이 지나갑니다. 프로세스마다 한 번만 찾습니다.
  - **서비스 쪽:** `ITM_HSCANService$Stub.onTransact`. 위 메서드의 `TRANSACTION_*` 번호일 때만 기록하고, 다른 HSCAN 호출은 번호를 비교하고 지나갑니다. 부른 쪽은 Binder의 pid·uid라 네이티브 호출도 잡힙니다. 값은 응답(Parcel)에서 다시 읽고 응답의 위치를 되돌립니다. 같은 바인더 스레드에서 다른 호출이 안에 끼어도(서비스가 밖을 불렀다가 되불림) 응답이 같은 호출만 기록합니다(리뷰 5).
  - **부르는 쪽:** `ITM_HSCANService$Stub$Proxy`의 그 메서드들. HSCAN을 쓰는 앱 프로세스의 자바 호출이 잡힙니다.
  - **읽기만 합니다.** 인자와 결과를 바꾸지 않고, HMG-API 앱에서 모드를 끄면 기록하지 않습니다. `kor_tbt`와는 상관없습니다.
- **기록:** HMG-API 기록에 `[nx4-kor] rear belt (NX4 KOR, #126): …`로 남고, 진단 기록에서는 `logs/hmgapi-log.log`에 있습니다.
  - **zygote 줄:** 부팅마다 한 줄입니다.
    - boot classpath에 없으면 `ITM_HSCANService not found with the boot class loader (<까닭>): looking it up in each app's class loader`입니다. NX4에서는 이 줄이 맞습니다.
    - `<까닭>`이 `class not found: …`이면 boot classpath에 없는 것이고, `no hook point framework.hscan_service in this car's map`이면 map에 지점이 없는 것입니다. 지점이 없으면 앱에서도 걸리지 않습니다.
  - **앱 줄:** HSCAN을 쓰는 앱 프로세스마다 한 줄입니다(boot classpath에 있는 펌웨어면 zygote에서 한 줄, `in zygote`).
    - 대상이 있으면 `logging queries of <이름:형>, … (in <프로세스>; service side 5/5, caller side 5/5; other belt-like: …)`입니다. `other belt-like`는 앞좌석처럼 뒷좌석이 아닌 벨트 이름입니다.
    - 뒷좌석 조회가 없는 펌웨어면 `no rear belt or SBR query in ITM_HSCANService (in <프로세스>; N methods; other belt-like: …)`입니다. NX4에 어떤 벨트 이름이 있는지 이 줄로 압니다.
  - **조회:** 서비스 쪽은 `getRrLfgStBltSwSta = 1 (served in <서비스 프로세스> to pid P <부른 프로세스> uid U; first query)`입니다. 부르는 쪽은 `(asked in <프로세스>; …)`입니다. 값을 읽지 못하면(예외 응답) `null`입니다.
  - **줄을 남기는 때**(`BeltLog.note`):
    - 메서드와 부른 쪽마다 처음 조회할 때
    - 값이 바뀔 때. 이전 값과 그사이 조회 수를 함께 남깁니다.
    - 같은 값이면 1분에 한 줄. 그사이 조회 수를 남깁니다.
    - 프로세스마다 200줄, 메서드-부른 쪽 64쌍까지입니다.
- **진단 기록에 더한 것(2026-12-03 사용자 결정, #126 선택지 A·B):** 훅과 따로, USB 진단을 누를 때 한 번 모읍니다(아래 "진단 기록" 표).
  - **A. 순정 차량 서비스 덤프(`micom-dumpsys.txt`):** Tilepad 리포트와 같은 순정 서비스 4개(`com.hkmc.micom.usm`·`bcm`·`datc`·`hev`)를 `dumpsys`로 덤프합니다. 그 시각의 경고 음량(`ASSISTANCE_WARNINGVOLUME`)과 벨트 관련 설정·상태를 봅니다. 경고음이 울렸는지는 알려 주지 않습니다. 숫자로 된 식별자가 공개 기록에 들지 않게 10진 10자리·16진 9자리 이상인 값은 빼고, 멈춘 서비스가 진단 전체를 붙잡지 않게 10초만 기다리며, 끝나지 않은 서비스는 같은 부팅의 다음 진단에서 건너뜁니다(PR #129 리뷰 8·9·11).
  - **B. 순정 인터페이스 선언(`framework/`):** `ITM_HSCANService`가 든 `com.hkmc.ext.hcan.odex`와, 계기판 리스너 `INavigationClusterListener$Stub`의 타입 이름이 든 framework odex를 복사합니다. PC에서 풀어 NX4에 뒷좌석 버클 조회 메서드와 벨트 관련 콜백(`TRANSACTION_*`)이 있는지 직접 가립니다. 위 앱 줄은 벨트 이름만 남기지만, 이것은 선언 전체와 번호를 봅니다.
- **성능:**
  - 앱이 뜰 때 한 번, 그 앱의 클래스로더로 HSCAN 클래스를 찾습니다. 없는 앱(대부분)은 찾지 못한 예외 하나로 끝납니다.
  - `onTransact`에 훅이 걸리면, 서비스 프로세스의 다른 HSCAN 호출도 HMG-API 훅 디스패치를 지납니다. 인자 배열·박싱·`Param` 같은 작은 할당 몇 개와 번호 비교 다섯 번이 더해집니다(리뷰 6).
  - 뒷좌석 조회는 해시 찾기 한 번이고, 문자열은 줄을 쓸 때만 만듭니다. 0.1초마다 묻는 쪽이 있어도 1분에 한 줄입니다.
  - 프로세스 이름(`/proc/<pid>/cmdline`)도 줄을 쓸 때만 읽습니다.
- **테스트:**
  - `tests/tools/BeltLogTest`: 대상 이름 고르기와 줄을 남기는 때.
  - `tests/tools/rearbelt/RearBeltTest`: TrapBar 테스트 틀의 가짜 HMG-API·안드로이드에 Binder·Parcel·Process를 더하고, AIDL 모양의 가짜 HSCAN으로 돌립니다.
    - 가짜 `Points`는 HSCAN 클래스를 정한 클래스로더에만 줍니다(`Points.ONLY`). 그래서 NX4처럼 boot에 없는 경우와 boot에 있는 경우를 나눠 봅니다.
    - zygote 줄(지점 없음·클래스 없음), 라이브러리가 없는 앱과 있는 앱, 같은 프로세스에서 다시 불릴 때를 봅니다.
    - 서비스 쪽(응답 위치·내용 그대로, 중첩 호출), 부르는 쪽(순정 결과 그대로), 모드 끔을 봅니다.
- **한계:**
  - HMG-API는 `appLoaded`를 앱의 `Application.onCreate` 뒤에 부릅니다. 그래서 그 전의 조회는 잡히지 않습니다.
  - HSCAN 서비스가 앱 프로세스가 아니면(system_server나 네이티브 서비스) `appLoaded`가 오지 않아 서비스 쪽은 잡히지 않습니다. 자바로 부르는 앱 쪽만 남습니다.
  - 서비스 프로세스 안에서 구현을 바로 부르면 바인더를 거치지 않아 잡히지 않습니다.
  - 계기판이 CAN으로 직접 받는 경고는 이 기록에 나오지 않습니다. 줄이 없으면 "HSCAN으로 묻는 쪽이 없음"이지 "경고가 없음"은 아닙니다.

## 관리 앱

- 앱이 열릴 때 `hmgapid service-start launch`를 부르고(hmgapid는 이 모드의 앱일 때만 받음), 상태 파일이 새로 쓰이면 다시 그립니다. `launch`는 `status.sh`를 한 번 돌리고 끝납니다.
- **열 때의 부하**([#82](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/82), 2026-12-03 결정): 화면을 열 때 도는 것을 줄였습니다. 화면 모양은 그대로입니다.
  - **감시자 없음:** [지금 재부팅]·[동글 켜기]는 누를 때 앱이 요청 파일을 쓰고 `hmgapid service-start req`로 서비스 `req`(`svc/req.sh` → `status.sh --take`)를 부릅니다. `--take`는 있는 요청을 한 번씩 받고 끝납니다. 예전 감시자(`status.sh --watch`)는 화면을 열 때마다 10분 동안 1초마다 깨어(`sleep` 약 600번) 화면을 닫아도 돌았습니다.
  - **순정 기능 목록은 앱이 넘김:** 앱이 `getSystemAvailableFeatures()`를 앱 개인 폴더 `files/features.txt`에 부팅마다 한 번 씁니다(첫 줄 `boot=<boot_id>`, 다음 줄마다 `feature:<이름>`, `launch`를 부르기 앞). `status.sh`는 이것이 이번 부팅 것이면 쓰고 `pm list features`(Dalvik VM을 새로 띄움)를 부르지 않습니다. 없거나 지난 부팅 것이면 예전처럼 `pm`으로 봅니다. 400줄을 넘으면 잘린 목록으로 판정하지 않게 `pm`으로 봅니다(기능 차례는 정해져 있지 않음). 어느 쪽을 썼는지는 상태 파일 `feat_src`(`app`·`pm`)에 남습니다.
  - **판정 한 번에 `ps`는 한 번**(`lib.sh` `ps_snap`, AP·다른 `hostapd`·Wi-Fi 클라이언트가 같은 사본을 봄). HMG-API 기록(두 파일 합쳐 최대 512KB)은 `grep -E`로 `mods:`·`hook map:` 줄만 골라 awk에 넘기고, 설치 진행 기록은 셸 `read`로 한 번 읽습니다.
  - **측정**(PC, 준비된 차 꼴, HMG-API 기록 512KB, 프로세스 150개, `pm`·`ps`는 가짜): `status.sh` 한 번에 차에서 띄우는 명령이 54번(`pm` 1, `ps` 5, busybox 45)에서 29번(`pm` 0, `ps` 1, busybox 21)이 됩니다. PC 시간(20번 평균)은 865ms에서 506ms입니다(앱 목록이 없어 `pm`으로 볼 때 527ms. PC의 가짜 `pm`은 가볍고 차의 `pm`은 Dalvik VM을 띄우므로, 차에서 줄어드는 시간은 이보다 큽니다). 상태 파일은 `feat_src` 한 줄 말고는 같습니다.
  - **한계:** 서비스 `req`를 다시 부르면 hmgapid는 돌던 것을 프로세스 그룹째 멈추고 다시 띄웁니다. 그래서 [동글 켜기]의 `dongle.sh --now`는 `setsid`로 따로 띄웁니다. [지금 재부팅]의 재부팅 명령이 돌아오지 않아 `--take`가 기다리는 동안(최대 30초) [동글 켜기]를 누르면 그 기다림이 끊기고, 앱은 답을 받지 못해 80초 뒤 RESET 안내를 보입니다(이미 `sys.powerctl`을 쓴 재부팅은 그대로 진행). 앱이 서비스를 부르지 못하면(hmgapid가 받지 않음) 답을 기다리지 않고 바로 RESET 안내(재부팅)·결과를 받지 못함 안내(동글)를 보입니다.
- 판정(`verdict`·`verdict_lv`·`verdict_msg`)은 `bin/status.sh`의 `st_verdict` 한 곳에서 정하고 앱은 그대로 보입니다. 앱은 오른쪽 칸의 판정·요약 3줄과 왼쪽 칸의 "자세히" 표를 상태 파일에서 그립니다. 화면 배치·디자인은 2.0.x와 같습니다(사용자 결정).
- 설치 진행(막대·단계·경과)은 USB 설치기가 쓰는 진행 기록 `/data/local/tmp/nx4-kor-progress.txt`(`pct state stage start t boot step ust ut`)를 2.0.x와 같은 방식으로 읽습니다.
- **판정**은 "HMG-API + 공식 무선 모드 + 이 모드" 구조를 봅니다. 읽기만 하고 아무것도 바꾸지 않습니다. 앞에서부터 처음 맞는 것이 판정입니다.

  | 차례 | 판정(`verdict`) | 보는 것 |
  |---|---|---|
  | 1 | `bootguard` | HMG-API 부팅 보호(rc.6 이후 규칙). 이번 부팅 커널 로그의 zygote 줄을 따르고, 그 줄이 없으면 `hook/starts`·`hook/boot`로 봄. 다음 재부팅에 훅이 다시 켜지면(`starts` 6 미만) 재부팅을 안내하고 또 생기면 마지막으로 넣거나 바꾼 모드를 끄라고 함(노랑), 아니면 다시 설치를 안내(빨강) |
  | 2 | `installing` | 이번 부팅 진행 기록 `state=run` |
  | 3 | `nocar`(지우는 법 함께) | 투싼 NX4 한국 260902가 아님 |
  | 4 | `nohmgapi`, `oldhmgapi` | HMG-API(`installed.txt`)가 없거나 1.1.0보다 낮음(2.2.0부터. 2.1.1~2.1.2는 rc.10, 2.1.0은 rc.8). 판 비교는 HMG-API `Version`·USB 설치기와 같은 규칙(rc 꼬리까지) |
  | 5 | `reboot`, `failed` | 이번 부팅 진행 기록 `state=reboot`, `state=fail`(설치기가 `stage`에 쓴 이유 문장을 그대로 보임) |
  | 6 | `nowireless`, `wirelessoff`, `oldwireless` | 공식 무선 모드 `wireless-carplay-aa`가 없음, HMG-API 앱에서 꺼 둠(`.disabled`), 2.2.0보다 낮음(2.2.0-rc.9 포함) |
  | 7 | `hooksoff` | HMG-API 훅이 꺼짐(마지막 `hook map: …, hooks off` 줄). map 상태(`none`·`mismatch`·`mapped`)에 따라 안내가 다름 |
  | 8 | `wmhooksoff` | 공식 모드의 훅이 안 켜짐(HMG-API 로그 `mods: wireless-carplay-aa not loaded: …`). 같은 지점을 `replace`하는 다른 모드와 겹치면(`conflict`, #17) 겹치는 모드를 끄라고 안내 |
  | 9 | `bridgeoff` | 공식 모드 설정의 Wireless CarPlay(`bridge`)가 꺼짐 |
  | 10 | `nofeat` | 무선 카플레이 기능(`com.hkmc.software.connectivity.carplay_wireless`)이 아직 꺼짐 |
  | 11 | `noproj` | HMG-API에 공식 모드의 프로젝션 AP 요청이 없음(`state/wifi.txt`의 `projection wireless-carplay-aa` 줄) |
  | 12 | `connected` | 무선 카플레이 연결(로컬 포트 7000의 ESTABLISHED, Wi-Fi 쪽 주소) |
  | 13 | `otherwifi` | 순정(netd)이 아닌 `hostapd`(다른 무선 패키지, USB 동글 패키지 등) |
  | 14 | `aphotspot` | AP가 일반 핫스팟 SSID(softap.conf의 S1)로 떠 있음 |
  | 15 | `ready` | AP가 떠 있음(프로젝션 AP는 카플레이 SSID S2) |
  | 16 | `wificlient` | AP 없이 Wi-Fi 클라이언트(`wpa_supplicant`, HMG-API 집 Wi-Fi 포함)가 돎. HMG-API는 이때 라디오를 건드리지 않음 |
  | 17 | `dongleoff` | **USB Wi-Fi 동글이 꽂혔지만 켜지 않음**(2.2.0, #60): 묶음에 동글 드라이버가 있고 칩이 없는 내비(`dongle_btn=yes`)에 우리 드라이버가 받는 동글이 꽂혔는데, 그 드라이버가 순정 자리에 걸리지 않았음(부팅 뒤에 꽂음). [동글 켜기]를 안내합니다(PR #100 리뷰 4) |
  | 18 | `donglegone` | **USB Wi-Fi 동글이 빠짐**(2026-12-03 차): 묶음에 동글 드라이버가 있고 칩이 없는 내비(`dongle_btn=yes`)에서 동글을 쓰는데(`dongle_used=yes`: 지금 순정 자리에 우리 드라이버가 걸려 있음, 또는 `svc/dongle.sh`의 기록 `nx4-kor-dongle.txt`가 있음) 지금 우리 드라이버가 받는 동글이 꽂혀 있지 않음(`dongle=none`). "USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요)."(노랑). 진단 USB를 꽂으려고 동글을 뺀 경우 등입니다. 예전에는 19·22 `nowifipart`("부품 없음")나 `apoff`가 나왔습니다. 순정 자리에 건 것은 동글을 빼도 재부팅 전까지 남고, 기록은 동글 없이 부팅한 경우를 잡습니다. 순정 자리가 비어 있고 기록만 있으면 부팅 뒤 30초(`svc/dongle.sh`가 동글을 찾는 시간, 데이터 포트 장치는 부팅 뒤 약 12초에야 보임)가 지난 뒤에만 이 판정을 내고, 그 전에는 아래 판정(보통 21 `apwait`)으로 갑니다(PR #132 리뷰 1). 단 순정 드라이버가 칩 켜기를 포기했고 동글일 수 있는 USB 장치가 안 보이면(`nochip=yes`, 포기 줄은 약 18초로 데이터 포트 장치가 보이는 때보다 늦음) 30초 전에도 이 판정입니다. 이 예외가 없으면 18~30초에 19 `nowifipart`로 떨어집니다(리뷰 4). 다시 꽂아 켜져도 상태 파일은 화면을 열 때 새로 쓰므로 문구에 "화면을 다시 열어"를 넣었습니다(리뷰 2). 다른 모드가 자리에 건 것(`dongle_on=other`)이면 이 모드가 켜지 않으므로 보지 않습니다(17과 같은 규칙). 순정이 포트 전원을 껐다 켜는 3~4초(꽂은 채 부팅 약 40초, 꽂은 뒤 약 8초) 사이에 화면을 열면 잠깐 이 판정이 나올 수 있습니다(예전에는 그때 `nowifipart`) |
  | 19 | `nowifipart` | **이번 부팅에 칩이 없음**(`nochip`): `nochip` 서비스의 기록이 이번 부팅 것이거나 지금 커널 기록으로 그렇게 보이고(위 "Wi-Fi 칩이 없는 차"), 순정 핫스팟 기능이 켜짐. 그 부팅에는 칩이 올라오지 않으므로 부팅 뒤 5분(`apwait`)을 기다리지 않습니다(2.1.2-beta.4). 동글을 쓰는 차는 18에서 끝나므로, 여기는 동글을 건 적이 없는 차입니다 |
  | 20 | `apoff` | 이번 부팅에 떴다가 지금 꺼짐(`wifi/ap.boot`). `nochip` 서비스가 쓴 `ap.boot`(`nochip_mark`)는 뜬 것이 아니므로 빼고 봅니다 |
  | 21 | `apwait` | 부팅 뒤 5분 전이고 AP가 아직 없음(`wifi/ap.fail`이 있어도). HMG-API 지기는 첫 시도가 실패하면 바로 `ap.fail`을 쓰고 다시 시도하며, 칩이 SDIO에 늦게 올라오는 첫 부팅도 있어 이 사이에는 "부품 없음"·"못 켬"으로 굳히지 않습니다. 문구는 켜는 것이 HMG-API임을 밝힙니다 |
  | 22 | `nowifipart` | **Wi-Fi 부품이 없는 차**(19를 못 본 경우: 커널 줄이 밀려남 등): 부팅 뒤 5분이 지났고, 순정 핫스팟 기능(칩 전원)은 켜졌는데 칩이 SDIO에 한 번도 안 보였고(HMG-API `public/wifi-chip`도 없음), `wlan0`이 없고, HMG-API가 이번 부팅에 AP를 띄우지 못함(`wifi/ap.fail`만). 2026-11-23 NX4HEV 260902가 이랬습니다. 유선 카플레이·안드로이드 오토와 계기판 길안내는 그대로라 "안 됨"으로 끝내지 않고(노랑), 무선은 USB Wi-Fi 동글([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48))을 기다립니다 |
  | 23 | `apfail` | 부팅 뒤 5분이 지나도 AP를 띄우지 못함(`wifi/ap.fail`, 또는 기록 없음). USB 동글처럼 `wlan0`이 있는 차도 여기로 옵니다 |

  - 부팅 보호의 근거는 HMG-API rc.6 이후 `core/zygote/zygote.c`입니다([#18](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/18)). 2.1.0은 HMG-API 1.1.0-rc.8 이상만 받으므로 rc.4의 규칙(`starts` 3에서 끔)은 두지 않습니다.
    - zygote가 시작할 때마다 `hook/starts`(120초를 버티지 못한 시작이 재부팅을 넘어 이어진 횟수)와 `hook/boot`(`<boot_id> <이번 커널 부팅 안의 횟수>`)를 1씩 올립니다. 올리기 전 값으로 이번 부팅 횟수가 3 이상이거나 `starts`가 6 이상이면 그 시작의 훅을 끕니다. 훅이 켜진 시작이 120초를 버티면 두 값을 지웁니다(HMG-API 설치도 지움). boot_id가 없으면 모든 시작을 한 부팅으로 셉니다.
    - 관리 앱이 읽는 값은 이번 시작이 올린 뒤 값입니다. 커널 줄이 없으면 이번 부팅 횟수 4 이상, 또는 이번 부팅에 센 기록이 있고 `starts` 7 이상일 때 꺼진 것으로 봅니다. `hook/boot`가 다른 부팅 것이거나 없으면 `starts`는 지난 값이라 그것만으로 보지 않습니다.
    - 재부팅은 새 커널 부팅이라 다음 시작은 `starts`만 봅니다. 그래서 노랑·빨강을 `starts` 6에서 나눕니다.
  - HMG-API의 프로젝션 AP 기록은 HMG-API Wi-Fi 지기(rc.8 `engine/HomeWifi.java`, 서비스 `hmgapi wifi`)의 것입니다. 부팅마다 Android Wi-Fi 서비스가 뜨자마자 한 번 띄우고, 이번 부팅 id를 `wifi/ap.boot`(떴거나 이미 떠 있었음, Wi-Fi 클라이언트가 켜져 있어 두었음)나 `wifi/ap.fail`(다시 시도 중)에 씁니다. 그 줄은 `/data/hmgapi/logs/hmgapi/wifi.log`에 남습니다. 차가 나중에 끈 AP는 지기가 다시 켜지 않고, 폰이 붙을 때 공식 모드가 다시 켭니다(rc.8 `hmgapi.hook.Wifi.projectionAp`). 칩이 없는 부팅이면 이 모드의 `nochip` 서비스가 `ap.boot`를 써서 지기의 다시 시도를 멈춥니다(위).
  - 상태 파일 키: `wm`·`wm_ver`·`wm_on`·`wm_hooks`·`bridge`(공식 모드), `hooks`·`hookmap`(HMG-API 훅), `kor_hooks`·`kor_hooks_why`·`kor_tbt`·`kor_tbt_log`(이 모드의 한국 카플레이 길안내, 아래), `feat_carplay`·`feat_aa`·`feat_hotspot`·`feat_wifi`(순정 기능)·`feat_src`(그 목록을 어디서 읽었나: 관리 앱이 넘긴 `app`, `pm list features`의 `pm`, #82), `chip`·`wlan0`(Wi-Fi 칩·장치), `dongle_drivers`·`dongle`·`dongle_on`·`dongle_btn`·`dongle_used`(USB Wi-Fi 동글: 묶음의 드라이버, 꽂힌 동글, 순정 자리에 건 것, [동글 켜기], 동글을 쓰는 차인가), `nochip`·`nochip_mark`(이번 부팅에 칩이 없음, `nochip` 서비스가 `ap.boot`를 씀. 그때 `ap_boot`·`ap_fail`은 `no`로 내보냄), `proj`·`ap_boot`·`ap_fail`·`ap`·`ap_mode`·`other_ap`·`wpa`(프로젝션 AP), `cp_conn`, `state`. 이름·버전·예/아니요·개수만 넣고 SSID·비밀번호·휴대폰 이름·MAC·IP는 넣지 않습니다.
  - **한국 카플레이 길안내 줄**([#71](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/71), 2026-11-26): "자세히" 표의 "한국 카플레이 길안내" 칸에 HMG-API가 이 모드의 훅(#67)을 올렸는지 보입니다. DiPO 안에서 길안내를 시작했는지는 아닙니다(stepofspec 999 이상, 계기판 서비스 없음, 앱 부분 실패면 "켜짐"이어도 돌지 않음. HMG-API 앱 Logs 탭의 `CarPlay (NX4 KOR): … stays off`·`didn't start` 줄로 봄, PR #83 리뷰 4).
    - `kor_hooks`는 공식 모드의 `wm_hooks`와 같은 HMG-API 기록 줄(`mods: loaded nx4-kor …` / `mods: nx4-kor not loaded: <이유>`)에서, 같은 한 번의 읽기로 정합니다. 이유는 HMG-API 영문 그대로(지점·모드 이름뿐) `kor_hooks_why`에 200자까지 둡니다. rc.10의 지점 이유는 `hook point <지점> isn't mapped on this car (…)`, `… is mapped on this car only, which is enough for observe hooks: a change hook needs it …`(이 모드의 계기판 지점 8곳은 `change`), `… isn't one HMG-API has …`입니다(`engine/HookPlan.java`, PR #83 리뷰 1).
    - 부팅마다 그 부팅의 `hook map:` 줄이 `mods:` 줄보다 먼저 옵니다. 훅이 꺼진 부팅은 `mods:` 줄이 없으므로 `hook map:` 줄에서 두 모드의 값을 비웁니다(지난 부팅의 "loaded"가 남지 않음). 관리 앱은 HMG-API 훅이 꺼졌으면 이 칸을 "안 돎 (HMG-API 훅 꺼짐)"으로 보입니다(PR #83 리뷰 3).
    - `kor_tbt`·`kor_tbt_log`는 HMG-API에 저장된 소유자 값(`/data/hmgapi/settings/nx4-kor.json`)을 보고, 없으면 `mod/settings.json` 기본(켬·끔, mod-test가 같은지 봄)입니다. 저장된 값이므로, HMG-API 앱에서 바꾼 뒤 다시 시작하기 전에는 실제 동작과 다를 수 있습니다(`"apply": "restart"`, PR #83 리뷰 5·6).
    - 칸: "안 돎 (HMG-API 훅 꺼짐)", "꺼 둠 (설정, 공식 모드 길안내로 동작)"(`kor_tbt` 끔), "훅이 안 켜짐 (공식 모드 길안내로 동작: <이유>)", "켜짐", "켜짐 (진단 기록 켬)"(`kor_tbt_log` 켬), 기록이 없으면 "-".
    - 판정은 바꾸지 않습니다. 이 모드의 훅이 없어도 공식 모드의 카플레이 길안내는 돌기 때문입니다(관리 앱 UI는 그대로 두고 표에 줄 하나만 더함).
    - 길안내를 실제로 받고 있는지(`route guidance reaches this listener` 줄)는 보이지 않습니다. 그 줄은 HMG-API 앱 Logs 탭에서 봅니다.
  - 2.0.x 서비스가 쓰던 상태 안내 `/data/local/tmp/nx4-kor-hint.txt`(아이폰·AA 안내)는 2.1.0에 쓰는 곳이 없습니다. 앱은 그대로 읽지만 보통 아무것도 보이지 않습니다.
- [지금 재부팅]은 앱이 개인 폴더에 `reboot.req`를 쓰고 서비스 `req`를 부르면 `status.sh --take`가 받습니다(위 "열 때의 부하"). 설치 중(진행 기록 `run`), `/system`을 바꾸는 작업 중(HMG-API 적용·remount 등), HMG-API 부팅 보호에 걸릴 때는 거절합니다.
  - 부팅 보호 거절은 `hook/starts`가 5·6이고, 이번 시작의 watcher가 돌기 전("hooks on" 줄 시각 + 135초, 그 줄이 없으면 부팅 뒤 300초)일 때입니다. 재부팅은 새 커널 부팅이라 다음 시작의 이번 부팅 횟수는 0부터이고, `starts`가 6이면 다음 시작에, 5면 그다음 시작에 훅이 꺼지기 때문입니다. 이번 시작이 이미 꺼졌으면(커널 줄 guard, 또는 파일로 보아 꺼짐) 막지 않습니다. 앱은 "HMG-API는 내비가 켜지고 2분 안의 재부팅이 6번 이어지면 무선 기능을 끕니다."와 그 아래 줄 "3~5분 뒤에 다시 눌러 주세요."를 보입니다.
- **[동글 켜기]**([#60](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/60), 2.2.0): 부팅 뒤 꽂은 USB Wi-Fi 동글을 재부팅 없이 켭니다. 상태 파일의 `dongle_btn=yes`(묶음에 동글 드라이버가 있고 칩이 없는 내비)일 때만 [지금 재부팅] 위에 보조 버튼으로 보입니다. 확인 창("USB Wi-Fi 동글을 꽂은 뒤 누르세요…") 뒤 앱 개인 폴더에 `dongle.req`(꼴은 `reboot.req`와 같음)를 쓰고 서비스 `req`를 부르면, `status.sh --take`가 받아 `svc/dongle.sh --now <요청 id>`를 따로(`setsid`) 띄우고 끝납니다(위 "[USB Wi-Fi 동글](#usb-wi-fi-동글-드라이버-걸기-svcdonglesh-4880)"의 2~5를 한 번). 1~2분 걸리는 동안에도 [지금 재부팅]은 서비스 `req`를 다시 불러 받고, 두 번째 누름은 `dongle.pid`로 `busy`가 됩니다(PR #100 리뷰 2).
  - 상태 파일 판정: 칩이 없는 내비에 동글이 꽂혔는데 그 드라이버가 순정 자리에 걸리지 않았으면 `dongleoff`("USB Wi-Fi 동글이 꽂혀 있지만 아직 켜지 않았습니다. 오른쪽 아래 [동글 켜기]를 눌러 주세요.")입니다(리뷰 4). 다른 모드가 자리에 건 것(`dongle_on=other`)이면 [동글 켜기]도 건드리지 않고 `other`로 끝나므로 `dongleoff`로 보지 않습니다(리뷰 7). 동글을 쓰는 차에서 동글이 빠져 있으면 `donglegone`("USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요).")입니다(위 판정 표 18). 그때도 버튼은 그대로 보입니다.
  - 부팅 서비스와 다른 점: 찾기는 지금부터 15초입니다. 포트 끄고 켜기는 그 장치가 붙은 지(커널 줄 시각) 20초가 안 됐을 때만 기다립니다(부팅 뒤 꽂으면 약 8초 뒤 순정이 껐다 켬). AP가 떠 있지 않으면 HMG-API 지기의 기록과 상관없이 `ApTool`로 한 번 껐다 켭니다(그때 HAL이 우리 드라이버를 올림). 순정 `bcmdhd`는 포기한 커널 줄이 링 버퍼에서 밀려났어도 nochip의 이번 부팅 칩 없음 기록이 있으면 내립니다.
  - 결과는 `/data/local/tmp/nx4-kor-dongle-result.txt`(644: id·boot·code·usb·drv)입니다. 앱은 최대 180초 기다리며 code에 맞는 안내를 버튼 위에 보입니다. 기다림은 앱 개인 폴더의 `dongle.wait`(root가 지우지 않음)로 이어 가므로, 기다리는 동안 화면이 가려졌다 돌아오거나 다시 열어도 끊기지 않습니다(리뷰 1). 좋은 소식(ok)은 표시만, 그 밖(아직 AP 없음, 동글 없음, 다른 것이 자리에 걸림, 실패, 오래된 요청 등)은 노란 띠입니다. root(`dongle.sh --now`)가 결과를 쓰기 바로 앞에 상태 파일을 새로 쓰고, 앱은 결과를 받으면 그것을 다시 읽어 판정 띠와 표의 동글·Wi-Fi 칸을 그린 뒤 결과 안내를 다시 올립니다(켠 뒤에도 `dongleoff`·`apoff` 띠가 남지 않게, 리뷰 6·[#111](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/111). 예전에는 결과를 받은 뒤 `launch` 서비스로 새로 쓰게 하고 바뀌기를 기다렸는데, 2.2.0-beta.1 차에서 안내는 "떴습니다"인데 띠는 "꺼져 있습니다"로 남았음). 답이 없으면(시간 초과) 지금처럼 `launch`로 새로 쓰게 합니다. 그사이 [지금 재부팅]을 눌렀으면 root가 `reboot.req`를 이미 지웠어도 화면이 기억한 재부팅 기다림을 이어 가고, 동글 안내로 덮지 않습니다(리뷰 8). 재부팅 답(거절 등)이 다시 그리기보다 먼저 왔으면 다시 그린 화면에도 그 답을 올립니다(늦게 온 안내가 이김, 리뷰 9). 부팅 서비스가 도는 중이면(같은 부팅의 `dongle.pid`) `busy`로 답합니다.
  - 누르기 전·뒤를 `/data/local/tmp/nx4-kor/dongle-before.txt`·`dongle-after.txt`에 남깁니다(2026-11-26 결정). USB 장치와 붙은 드라이버·순정 자리·`bcmdhd`·`wlan.driver.status`·`/proc/modules`·`wlan0`·`hostapd`·지기와 nochip 기록·커널 줄 일부입니다. 커널 줄은 일련번호 줄을 빼고 MAC 꼴 값을 가립니다(busybox 1.8.1에도 되게 awk로, 리뷰 3). USB 진단 [모으기]가 `logs/`로 모읍니다. 줄은 `ap.log`에 남습니다.
  - "자세히" 표에는 묶음에 드라이버가 있을 때 "USB Wi-Fi 동글" 줄이 생깁니다("RTL8831BU (0bda:b831), 드라이버 걸림"·"… 안 걸림"·"안 꽂힘").
  - 하지 않는 것: AOA 가드(#60 계획 1)와 USB 다시 연결(계획 3)은 차 확인(가드 없이 꽂았을 때 동글이 먹통이 되는지) 뒤에 정합니다.
- 관리 앱 결과 화면의 [USB 진단 기록 모으기]로 수집을 시작합니다.
  - 누르면 설치 진행 화면과 같은 화면 전체(`DiagActivity`)가 열립니다(2026-12-03 사용자 결정. 그전에는 문구 한 줄과 [닫기]만 있는 창이었음). 제목 "USB 진단 기록 모으는 중", 단계(`단계 N/8 · <하는 일>`), 시안 막대, %, 경과 시간, 회색 안내("끝날 때까지 USB를 빼지 마세요. 보통 1분 안에 끝나고, 화면을 닫아도 계속 모읍니다.")와 맨 아래 [닫기] 블록입니다. 1초마다 결과 파일을 읽어 고칩니다(아래 "진단 기록"의 결과 파일).
  - 끝나면 제목이 "USB 진단 기록"이 되고 막대가 100%로 찹니다. 단계 자리에 "진단 기록을 모두 모았습니다."(일부만 모았으면 "모으지 못한 기록이 있습니다."), 그 아래 시안 표시 줄 "USB에 저장했습니다. 이제 USB를 빼도 됩니다."(일부만이면 노란 띠 "일부 기록만 USB에 저장했습니다. 이제 USB를 빼도 됩니다."와 `collection-errors.txt` 안내), 저장한 폴더, 걸린 시간을 둡니다. 멈췄으면 "단계 N/8에서 멈췄습니다."와 빨간 띠로 이유를 보이고 막대는 멈춘 %에 둡니다. 회색 안내는 끝나면 거둡니다.
  - 모으는 동안 [닫기]를 눌러도 서비스는 계속 모읍니다. 결과 화면으로 돌아오면 버튼 안내 위(버튼 위)에 띠가 붙어 "USB 진단 기록 모으는 중 N%. 끝날 때까지 USB를 빼지 마세요."를 1초마다 고치고, 끝나면 "USB 진단 기록을 저장했습니다. 이제 USB를 빼도 됩니다."(일부만이면 노란 띠, 멈췄으면 빨간 띠와 이유)로 바꿉니다. 띠는 재부팅·동글 안내와 따로 두어 서로 덮지 않습니다. 이 화면에서 진단을 열었거나 이번 부팅의 진단이 도는 동안만 보이고, 관리 앱을 새로 열면 지난 결과 띠는 없습니다(아직 도는 진단은 다시 붙음). 진단 서비스를 띄우지 못하면(`hmgapid service-start diag` 실패) 진단 화면이 요청(`diag.req`)을 거두므로 띠도 붙지 않습니다.
  - 관리 앱을 열 때 띄우는 `launch` 서비스가 상태 파일을 새로 쓰면 결과 화면을 다시 그립니다. 그때 진단을 지켜보던 중이면 1초 갱신을 다시 걸어, 띠가 그 자리의 %에 멈추지 않게 합니다(PR #134 리뷰 1). 띠는 결과 화면이 보일 때만 고칩니다. 진단 화면이 앞에 있거나 지도로 나가 가려진 동안에는 읽지 않고, 돌아오면 다시 붙입니다(리뷰 6).
  - 끝 화면이나 결과 화면의 띠로 결과를 본 요청은 "본 요청"으로 남깁니다. 그 뒤 버튼을 다시 누르면 지난 끝 화면이 아니라 새로 모읍니다(PR #134 리뷰 2). 둘 다 화면이 보일 때만 남기므로(리뷰 6), 진단 화면에서 지도로 나간 사이 끝난 요청은 버튼을 누르면 그 끝 화면을 먼저 보입니다.
- **모양**은 투싼 NX4 순정 내비(표준형 5세대 와이드)의 타입1(어두운 화면)에 맞춥니다([#28](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/28)).
  - 색·글자 크기·여백은 `app/java/.../Ui.java` 한 곳에 둡니다. 값은 현대 국내형 Gen5W 웹 매뉴얼 그림에서 잰 근사값입니다. 크기는 1920x720 기준 px로 적고 화면 폭에 맞춰 늘이거나 줄입니다.
  - 결과 화면(본보기: 순정 설정 상세):
    - 위 제목 줄: 가운데 제목만 둡니다. 닫기는 차 화면 맨 위 시스템 줄의 `<`(뒤로)로 합니다. 앱 안 왼쪽 위에 있던 `<`는 바로 위 시스템 줄의 `<`와 겹쳐 뺐습니다(2026-11-27 사용자 결정).
    - 왼쪽 칸(1280): 요약 3줄을 흰 제목·회색 값의 목록 줄로, 그 아래 "자세히" 표, 맨 아래 확인 시각·앱 판·화면 크기 줄을 둡니다.
    - 오른쪽 칸(640, 분할 화면 자리): 판정, 지우는 법, 상태 안내, 알림을 두고, 맨 아래에 [지금 재부팅] 주 버튼 블록을 둡니다. 동글을 쓸 수 있는 내비면 그 위에 [동글 켜기] 보조 버튼이 있습니다. 버튼 안내(보냄·거절·실패·동글 결과)는 버튼 바로 위에 나옵니다.
  - 설치 진행 화면(본보기: 순정 안내 화면): 가운데에 제목·단계·시안 막대·%·경과 시간·알림·안내를 두고, 맨 아래에 [닫기] 블록을 둡니다. USB 진단 기록 화면도 같은 틀(`Ui.progress`)이고, 알림 자리에 끝난 뒤의 결과를 둡니다.
  - 색 띠는 문제일 때만 씁니다(2026-11-20 결정).
    - 정상인 판정과 좋은 소식 안내는 순정처럼 시안 세로 표시와 글자만 씁니다.
    - 확인 필요(노랑)·문제(빨강) 판정, 할 일이 있는 안내(노랑), 알림(연노랑)은 운전 중 한눈에 보이게 색을 채운 띠로 둡니다.
  - 글꼴은 시스템 기본 글꼴입니다. 독점 글꼴 파일은 넣지 않습니다.
  - 재부팅 확인 창은 순정 팝업 모양을 몰라 Holo `AlertDialog` 그대로입니다.
- 앱 메뉴 타일(`provides.launcher`)은 HMG-API가 이 모드를 올릴 때 런처 훅으로 넣습니다(rc.10 `hook/Mods.java` `loadOne`). HMG-API 훅이 꺼진 동안(이 차의 map이 없거나 부팅 보호)에는 타일이 없습니다(앱·서비스는 그대로). 그때는 같은 USB로 Update OTA를 다시 누르면 관리 앱이 열립니다.
  - 2.1.0까지는 이 모드에 자기 훅이 없어 HMG-API 훅만 켜지면 타일이 생겼습니다. #67로 훅이 생긴 뒤로는 **HMG-API가 이 모드의 훅을 거절하면(지점이 이 차의 map에 없음, 이 차에서만 찾은 지점이라 `change`를 걸 수 없음, HMG-API가 모르는 지점, 다른 모드와 겹침) 타일도 없습니다.** HMG-API는 거절한 모드를 기록만 하고 건너뛰어 타일을 넣지 않기 때문입니다(`Mods.load`, PR #83 리뷰 2). 앱·서비스와 공식 모드의 무선·길안내는 그대로이고, 관리 앱은 같은 USB로 Update OTA를 다시 눌러 엽니다("한국 카플레이 길안내" 줄에 이유가 보임). 이 차의 map에는 이 모드의 지점 15곳이 모두 있습니다(`tests/fixtures/nx4-map-points.txt`). 그대로 둘지는 [#71](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/71)에 적었습니다.

## 설치·업데이트·지우기 (`usb/troubleShooter`)

**2.1.0 구조입니다.** Engineering Mode → USB Copy → DSP → Update OTA가 `ota_package.tar`의 `troubleShooter`를 root로 돌립니다(HMG-API USB 설치기와 같은 길). HMG-API 쪽 일은 모두 이 설치기가 합니다. 예전(2.0.x)에는 모드 서비스(`setup_hmgapi`)가 부팅 뒤 map 만들기·확인과 적용을 했습니다.

스틱의 `NX4` 폴더:

| 경로 | 내용 |
|---|---|
| `install/hmgapi-nx4-kor.zip`, `install/payload/` | nx4-kor 모드(서명됨)와 그것을 푼 것(판 확인, 모드가 이미 지워졌을 때의 되돌리기) |
| `wireless/wireless-carplay-aa.zip`, `wireless/mod.json` | 공식 무선 모드(공식 릴리스 파일 그대로, `scripts/fetch-wireless.sh`)와 그 zip의 `mod.json`(판·HMG-API 최소 판을 zip을 풀지 않고 읽음) |
| `legacy-2.0/` | 옛 2.0.x의 되돌리기 스크립트(태그 `v2.0.4-beta.1`에서 그대로, `scripts/build.sh`). 2.0.x를 HMG-API 앱에서 지운 차를 되돌림 |
| `hmgapi/troubleShooter` | 같은 스틱에 함께 푼 HMG-API USB 묶음의 설치기 |
| `UNINSTALL`, `UNINSTALL-ALL`, `REINSTALL` | 아래 "지우기", "같은 판" |

**HMG-API 확인**(아무것도 바꾸기 전)
- **HMG-API 기다리기**(2026-11-25, 부팅이 끝나면 바로 눌러도 되게): HMG-API(`hmgapid`와 `/data/hmgapi` 모두)가 있으면 `hmgapid ping`에 답할 때까지 기다립니다. HMG-API가 없는 차(설치 갈래가 "HMG-API 없음"으로 보는 차와 같음)는 기다리지 않습니다.
  - 차례(PR #61 리뷰 1): HMG-API가 필요 없는 시작 전 확인(아래 0의 스틱 묶음·옛 2.0.x 꼴 payload·NEMESIS·Korea Projection 패키지) 뒤, HMG-API 판 확인 앞입니다. 잘못된 스틱이나 NEMESIS·Korea Projection 패키지가 있는 차는 부팅 직후에도 기다리지 않고 바로 그 문구로 멈춥니다. 지우기 갈래는 그런 확인이 없어 갈래에 들어가자마자 기다립니다.
  - 근거(HMG-API 1.1.0-rc.8): `hmgapid daemon`은 zygote가 시작할 때마다 zygote 래퍼가 띄우고(`core/zygote/zygote.c` `start_hmgapid`), 부팅 훅(`hmgapid boot`)도 없으면 띄웁니다. 소켓을 열기 전에는 "not running"이고, 일꾼 8개(`MAX_WORKERS`)가 차면 75(busy)로 바로 끊습니다(`core/hmgapid/hmgapid.c`). 부팅 뒤에는 `boot.sh`(`install/common/boot.sh`)가 binds·앱 설치·`engine recover`를 바로, `map-car --local`을 90초 뒤, 앱 목록 동기화를 120초 뒤에 돌립니다.
  - 시간: 3초마다 다시 묻고, 부팅 뒤 300초까지 기다립니다(관리 앱의 Wi-Fi 기다림 `AP_WAIT`, 재부팅 거절의 줄 없을 때 끝과 같은 300초). 늦게 눌렀어도 30초는 다시 묻습니다. 그래서 최대 약 5분입니다. 기다리는 동안 토스트("HMG-API가 준비되기를 기다리는 중입니다(최대 N분). USB를 빼지 마세요.")를 처음과 1분마다 띄웁니다. 끝까지 답이 없으면 지금처럼 "기다려도 HMG-API가 응답하지 않습니다. … 재부팅하고 다시"로 멈춥니다(아무것도 바꾸지 않음). 지우기도 같습니다.
  - HMG-API 부팅 작업은 기다리지 않습니다. 설치기가 부르는 engine 명령은 모두 `state/engine.lock`을 잡고 하나씩 돌기 때문입니다(`core/runtime/java/hmgapi/engine/Engine.java` `lock`, 최대 15분 기다림). `engine recover`가 돌면 설치기의 첫 engine 명령(시작 전 계획)이 기다리고, recover가 재부팅하면 아무것도 바꾸기 전에 끊깁니다. `map-car --local --if-needed`는 HMG-API에 이 차의 map이 있을 때만 점을 더하는데 rc.8에는 NX4 map이 없어 아무것도 쓰지 않습니다(`engine/MapProbe.java` `run`). 나중에 NX4 map이 들어와도 설치기의 `map-car --write`는 "not written"으로 끝나고, `--local`이 쓰는 점은 HMG-API가 스스로 확인한 뒤 다음 시작부터 씁니다.
- **재부팅 안내 전 부팅 보호 기다리기**: 무엇이 바뀌어 재부팅을 안내하기 직전(지우기는 스스로 재부팅하기 직전)에, 이번 zygote 시작이 HMG-API 부팅 보호에 아직 확인되지 않았으면(`hook/starts` ≥ 1) 확인 시각까지 기다립니다. 훅이 켜진 시작이 120초(`GUARD_DELAY`)를 버티면 watcher가 `starts`를 0으로 씁니다. 그 전에 재부팅하면 `starts`가 쌓이고 6번 이어지면 다음 시작의 훅이 꺼지기 때문입니다(`core/zygote/zygote.c`).
  - 확인 시각은 관리 앱의 [지금 재부팅] 거절(`mod/bin/status.sh` `take_rbreq`)과 같습니다: 이번 부팅 커널 로그의 마지막 "hooks on" 줄 시각 + 120 + 15초, 그 줄이 없으면 부팅 뒤 300초. `take_rbreq`는 `starts`가 5·6일 때만 막지만, 설치기는 RESET으로 하는 재부팅을 막을 수 없으므로 1부터 기다립니다. `starts`가 0이 되면 바로 멈춥니다.
  - 기다리지 않는 때(`status.sh` `take_rbreq`와 같은 규칙): HMG-API 판(`installed.txt`)이 없음, `starts`를 못 읽음·0, 이번 부팅 줄이 off·guard(watcher가 없음), 줄이 없고 `hook/enable`이 없거나 `hook/disable`이 있거나 파일로 보아 이번 시작이 이미 부팅 보호로 꺼짐(`guard_files`: 이번 부팅 횟수 ≥ 4, 또는 이번 부팅에 센 기록이 있고 `starts` ≥ 7).
  - 기다리는 동안 진행 기록은 `state=run`("재부팅해도 되는 때를 기다리는 중입니다")이라 [지금 재부팅]도 받지 않고, 토스트를 한 번 띄웁니다. map 만들기(1~2분)가 끼면 보통 이미 지나 있습니다.
  - `status.sh`는 busybox awk를 쓰고 설치기는 툴박스·mksh만 쓰므로 같은 계산을 mksh로 옮겨 두었습니다(`zygote_info`·`zyg_scan`·`guard_files`). `tests/mod-test.sh`가 `zyg_scan`을 차의 셸 계열(mksh·ksh·dash 중 있는 것)마다 돌려 `status.sh` `zygote_info`와 답을 맞춥니다. 바꾸면 둘을 함께 봅니다.
- HMG-API가 없으면 같은 스틱의 HMG-API 설치기로 넘기거나 멈춥니다.
- 최소 판은 설치기의 `HMG_MIN`(`1.1.0`, 2.2.0부터. 2.1.1~2.1.2는 rc.10, 2.1.0은 rc.8)과 스틱의 두 모드 `mod.json` `hmgapi`(`>=…`) 중 가장 높은 것입니다. 설치된 판(`installed.txt`의 `version`)이 낮으면 같은 스틱의 HMG-API 설치기가 그 판 이상(`HMGAPI/install/payload/VERSION`)일 때 그것으로 넘기고(업데이트 뒤 재부팅, Update OTA를 한 번 더), 아니면 "HMG-API <최소 판> 이상으로 먼저 올려 주세요"로 멈춥니다.
  - 공식 무선 모드 2.2.0(2.2.0-beta.4부터 스틱에 들어감)은 꼬리 없는 `>=1.1.0`을 요구합니다. HMG-API 엔진은 이 요구를 꼬리를 떼고 보므로(rc.8~rc.10도 채움) 엔진의 규칙만 따르면 올릴 판이 가려지지 않습니다. 그래서 설치기는 `hmg_ok`로 바닥 `HMG_MIN`(`1.1.0`)을 꼬리까지 엄격히 따로 봅니다. 설치된 HMG-API와 스틱의 HMG-API 둘 다에 적용하므로 rc.8·rc.9(#397)와 rc.10은 스틱의 정식판으로 올리고, 스틱의 HMG-API가 바닥보다 낮으면 그것으로 올리지 않고 멈춥니다.
- 판 비교는 HMG-API `Version`과 같은 규칙(semver, `-rc.N`까지)입니다. 최소 판에 꼬리가 없으면 그 판의 rc도 채웁니다(`meetsHmgapi`). 판을 읽지 못하거나 비교할 수 없는 꼬리면 기록만 하고 지나갑니다(엔진이 설치할 때 다시 봄).

**설치·업데이트 순서**(같은 판도 같은 순서로 돌고, 이미 된 단계는 건너뜁니다)
0. **스틱 확인**: 스틱의 nx4-kor(`payload/mod.json`)가 아직 옛 2.0.x 꼴(`conflicts`에 `wireless-carplay-aa`)이면 아무것도 바꾸지 않고 멈춥니다. HMG-API는 설치 때 `conflicts`를 보지 않아 설치는 되지만, 끝 계획이 conflict 문제로 막혀 2.0.x를 되돌린 뒤 아무것도 적용하지 못한 채 끝나기 때문입니다(PR #52 리뷰 2). 그래서 nx4-kor 2.1.0(PR #50)이 합쳐진 뒤에 만든 묶음만 씁니다. release 워크플로도 묶음의 `payload/mod.json`을 확인합니다.
   - **NEMESIS**([#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75), 2026-11-26 사용자 결정): NEMESIS의 실행 파일(`/system/xbin/nemesis`, HMG-API `engine/NemesisSync.java`가 NEMESIS가 있다고 보는 기준과 같음)이 있으면 아무것도 바꾸지 않고 멈춥니다(`NMS_MSG`: "NEMESIS가 깔린 차에는 NX4 KOR를 설치하지 않습니다. NEMESIS를 지우기 전에 USB의 README.txt를 꼭 읽어 주세요."). 이 모드는 순정 시스템에 KP 모드보다 부하를 덜 주는 것을 목표로 하므로 NEMESIS와 함께 쓰지 않습니다.
     - 새 설치·업데이트·같은 판 다시 설치(`REINSTALL` 포함)를 모두 거절하고, HMG-API도 설치·업데이트하지 않습니다. 지우기(`UNINSTALL`·`UNINSTALL-ALL`)는 막지 않습니다.
     - USB 설치기만 봅니다(사용자 결정). HMG-API 앱으로 모드 zip을 직접 넣었거나 이미 NEMESIS와 함께 쓰던 차에서 관리 앱과 길안내 훅은 그대로 돕니다.
     - NEMESIS 1.17 차에서 HMG-API를 rc.10으로 올리거나 지운 뒤 다시 설치하는 길(#397)은 이 USB가 아니라 HMG-API 릴리스의 USB·update zip으로 안내합니다(README "HMG-API를 지울 때", `usb/README.txt` "NEMESIS가 깔린 차"). NEMESIS를 지우는 차례도 그 안내를 따릅니다. HMG-API를 둔 채 NEMESIS를 지우고, 그 HMG-API가 rc.10보다 낮으면 먼저 HMG-API 릴리스로 rc.10 이상으로 올립니다(`FORCE` 차는 반드시, HMG-API 1.1.0-rc.10 릴리스 노트, PR #76 리뷰 3).
     - 확인 순서는 아래 Korea Projection 패키지와 같고, 그보다 앞에서 봅니다.
   - **Korea Projection 패키지**([#13](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/13), 2026-11-24 사용자 결정): NEMESIS의 Korea Projection 패키지 폴더(`/data/nemesis/apps/korea.projection`, KP 1.8.0 `NEMESIS.data`의 `id=korea.projection`)가 있으면 아무것도 바꾸지 않고 멈춥니다(`KORPROJ_MSG`: "NEMESIS에 Korea Projection이 설치되어 있어 설치하지 않았습니다. NEMESIS에서 Korea Projection을 지우고 내비를 재부팅한 뒤 다시 해 주세요."). 그 패키지의 `hostapd`가 HMG-API 프로젝션 AP와 Wi-Fi를 다투기 때문입니다.
     - 재부팅까지 안내하는 것은 패키지 폴더가 재부팅 때 없어지거나 그 `hostapd`가 재부팅 전까지 남는 차가 있을 수 있어서입니다(PR #57 리뷰 1). 토스트, README, `usb/README.txt`, `docs/troubleshooting.md`의 안내가 모두 같은 뜻입니다.
     - 그 패키지 폴더만 봅니다. NEMESIS 자체는 위 NEMESIS 확인이 먼저 막으므로, 이 확인은 NEMESIS 실행 파일 없이 폴더만 남은 차에서 멈춥니다. 다른 NEMESIS 패키지 폴더(`wireless.projection` 등)만으로는 막지 않습니다. 지우기(`UNINSTALL`·`UNINSTALL-ALL`)도 막지 않습니다.
     - HMG-API에 든 한국 차 빌드 무선 모드(같은 id `wireless-carplay-aa`, 이름 "Korea Projection…")는 이것과 따로, 아래 3에서 공식판으로 바꿉니다.
     - 차례: HMG-API 기다리기보다 앞이라 부팅 직후에도 기다리지 않고 바로 멈춥니다. 스틱 확인 뒤, 위 "HMG-API 확인" 앞에서 봅니다. HMG-API가 없거나 낮으면 HMG-API 확인이 같은 스틱의 HMG-API 설치기로 넘겨 HMG-API를 설치·업데이트하고 재부팅하므로, 그 전에 멈춰야 아무것도 바꾸지 않습니다. 그래서 같은 판이어도 관리 앱은 열지 않고 토스트로만 알립니다.
   - 같은 판(다시 설치하지 않음)이고 관리 앱이 있으면 여기서 관리 앱을 먼저 엽니다. 아래 단계에서 멈춰도 화면이 열립니다.
1. **시작 전 계획**(`engine plan`): 다음이면 아무것도 바꾸지 않고 멈춥니다. 끝에서 적용할 수 없기 때문입니다.
   - 다른 모드의 적용하지 않은 변경(`change`·`update`·`setting`·`bind`)이나 HMG-API 밖에서 바뀐 파일(`rebase`)
   - 되돌리기 줄(`restore … (stock)`, `setting … back to stock`, `unbind`)이 있는데 이번에 지울 모드(옛 2.0.x, 2.0.x의 기록만 남은 것, 한국 차 빌드)가 없음. 되돌리기 줄에는 모드 이름이 없어, 이때는 앞서 다른 모드를 지우고 적용하지 않은 것입니다(PR #52 리뷰 1)
   - `engine plan`의 종료 코드가 0(계획)이나 3(문제 목록)이 아님. 예: rc.8의 "an earlier apply isn't finished or is a trial"(종료 1). 종료 코드는 `install.log`의 `--- engine plan (<꼴>, 종료 코드 <n>)` 줄에 남깁니다(`PLANFAIL_MSG`). 옛 2.0.x를 뺀 뒤의 계획이나 지우기 길에서 그러면 같은 문구로 끝납니다
   - 문제(`problem`, `nothing changed: N problem(s)`)는 시작 전에 거르지 않습니다. 어느 모드의 문제인지 줄로 가르기 어렵고, 옛 2.0.x와 한국 차 빌드의 conflict처럼 이번 실행이 푸는 문제도 있기 때문입니다. 그래서 다른 모드의 문제가 늘 남은 차는 설치·map 만들기를 다 한 뒤 끝 계획에서 `HOOKS_MSG`로 막힙니다(PR #52 리뷰 8). 그런 차는 HMG-API가 원래 아무것도 적용하지 못하는 상태이고, 끝 문구가 HMG-API 앱에서 보라고 안내합니다
2. **옛 NX4 KOR 2.0.x 되돌리기**(`old_revert`): 설치된 nx4-kor의 `mod.json` `conflicts`에 `wireless-carplay-aa`가 있으면 2.0.x로 봅니다(판 번호로 가르지 않음. `develop`의 판은 `release/`에서만 바뀜). 공식 모드와 함께 설 수 없으므로 끝까지 되돌린 뒤에만 새로 설치합니다.
   - 설치된 모드 폴더를 작업 폴더로 복사 → `engine remove nx4-kor` → 계획이 되돌리기와 우리 두 모드의 것뿐이면 `engine apply` → 옛 판의 `bin/uninstall.sh`를 사본으로 돌림.
   - 까닭: 2.0.x의 `preun.sh`는 HMG-API rc.7부터 계획에 늘 나오는 설명 줄(`home Wi-Fi`, `network`)을 변경으로 봐 적용하지 않고, 그러면 무선 권한 파일 되돌리기(`perms_revert`)도 건너뜁니다. 설치기가 먼저 빼고 적용하면 `preun.sh`는 "HMG-API에 이 모드가 없음"으로 보고 이 모드가 직접 바꾼 것(무선 권한 파일, Wi-Fi 잠금, 순정 AP 저장값)을 되돌리고 기록(`/data/nx4-kor`)을 지웁니다.
   - 뺀 뒤의 계획에 다른 모드의 변경이 있으면 적용하지 않고 멈춥니다("HMG-API 앱에서 적용").
   - 2.0.x의 기록(`/data/nx4-kor/backup`, 2.1.0은 쓰지 않음)이 남은 차는 스틱의 `NX4/legacy-2.0`으로 같은 차례로 되돌립니다(2026-11-23 사용자 결정). nx4-kor가 없는 차(HMG-API 앱에서 2.0.x를 지움)와, 2.0.x 위에 2.1.0 이후가 들어간 차(adb·HMG-API 앱으로 넣음. 2.1.0의 `uninstall.sh`는 이 기록을 남김) 모두입니다. 2.1.0 이후가 있으면 먼저 HMG-API에서 빼고(`engine remove`) 적용한 뒤 되돌리고, nx4-kor를 다시 설치합니다(관리 앱은 그 뒤에 엶, PR #52 리뷰 7). 그 폴더는 `scripts/build.sh`가 태그 `v2.0.4-beta.1`에서 그 판의 `bin/uninstall.sh`·`scripts/preun.sh`·`svc/env.sh`·`svc/hotspot.sh`·`mod.json`을 고치지 않고 꺼내 넣은 것입니다(`SOURCE`에 태그와 커밋). busybox는 설치기가 payload의 것을 사본에 넣습니다. 모드 폴더가 없으니 `engine remove`는 하지 않고, 앱 삭제가 적용되지 않아 계획에 남은 되돌리기 줄을 받아 적용한 뒤 그 `uninstall.sh`를 돌립니다.
     - 까닭: 2.1.0의 `bin/uninstall.sh`는 2.0.x가 바꾼 것을 되돌리지 못합니다(그 기록 폴더만 남김). 2.1.0을 둔 채 옛 `uninstall.sh`만 돌리면 옛 `preun.sh`가 2.1.0을 빼면서 rc.7부터의 설명 줄 때문에 적용과 권한 파일 되돌리기를 건너뜁니다. 그래서 설치기가 먼저 빼고 적용합니다.
     - `legacy-2.0`이 없는 스틱(직접 만든 묶음 등)이면 아무것도 바꾸지 않고 멈추고 2.0.x 릴리스 USB의 `NX4/UNINSTALL`로 안내합니다(`OLDLEFT_MSG`).
   - 2.1.0 이후의 기록만 남은 차는 스틱의 사본(`payload/bin/uninstall.sh`)으로 정리합니다. 실패해도 설치는 계속합니다.
3. **공식 무선 모드**(`wireless-carplay-aa`): 없거나 스틱의 판보다 낮으면 `hmgapid engine install <zip> --any-car`. NX4는 공식 모드의 `system` 목록에 없습니다. HMG-API는 `--any-car`를 `hmgapi.json` `overrides.ignore_system`에 남기고, 그 뒤 계획마다 `WARNING: wireless-carplay-aa: …`를 냅니다.
   - 차주가 넣은 것이라도 같거나 높은 판이면 그대로 둡니다(HMG-API는 낮은 판을 `--force` 없이 받지 않음). 판을 비교할 수 없으면 그대로 둡니다. `NX4/REINSTALL`이면 같은 판을 다시 설치합니다.
   - `mod.json` `name`에 "Korea Projection"이 든 것(한국 차 빌드 2.4.x, 같은 id)은 공식판이 아니고 작성자 키가 달라 그 위에 설치할 수 없습니다. 지우고(`engine remove`) 공식판을 설치합니다. 지우기는 2(옛 2.0.x 되돌리기)보다 먼저 합니다. 그래야 2의 적용에 한국 차 빌드의 적용하지 않은 변경이 섞이지 않습니다.
   - 꺼 둔 것(`.disabled`)은 켭니다(`hmgapid enable`).
4. **nx4-kor**: 같은 판이면 건너뜁니다(`NX4/REINSTALL`이면 다시). 업데이트면 돌던 서비스를 적어 두고 `bin/uninstall.sh --update` → `engine install` → 그 서비스를 다시 띄웁니다. 거절되면 예전 판의 서비스를 다시 띄우고 실패로 끝냅니다. 그다음 관리 앱을 엽니다.
5. **map**(2.0.x `hotspot.sh` `setup_hmgapi`와 같은 규칙): 이 차의 map(`state/local-map.json`)이 없으면 `engine map-car --write`(1~2분)로 만듭니다. "not written: HMG-API has a map"이면 HMG-API의 map을 씁니다. 그다음 늘 `engine verify-map`으로 확인합니다(확인을 통과해야 다음 시작부터 훅이 켜짐, `state/map-check.json`). 확인에 실패하면 이번에 만든 map만 지웁니다(`map-car --forget`). 이미 있던 map은 지우지 않습니다. 어느 쪽이든 적용하지 않고 실패로 끝냅니다.
6. **적용**: 계획(`plan_check final`)이 우리 두 모드(`[nx4-kor]`, `[wireless-carplay-aa]`, 둘이 함께인 `[nx4-kor, wireless-carplay-aa]`)의 변경과, 이번에 지우거나 판을 바꿔 설치한 모드의 되돌리기(`restore … (stock)`, `setting … back to stock`, `unbind`)뿐이고, 훅이 켜질 때(`hooks are off`·`hooks <id> won't load` 없음)만 `engine apply`를 합니다. `problem` 줄이나 모르는 줄이 있어도 적용하지 않습니다.
   - 설명 줄은 변경이 아닙니다: `app`·`service`·`usb`, `event`·`vehicle`·`driving`·`panel`·`button`, `home Wi-Fi`·`wifi`·`network`·`projection`, `note`·`probe`·`override`·`skip`·`WARNING`, `hooks … share it`, `<id>: part … left out`(HMG-API rc.4·rc.8 소스에서 확인). `mod-test.sh`가 HMG-API 엔진(PC)의 실제 계획으로도 봅니다.
7. 무엇이 바뀌었으면(옛 판 정리, 모드 설치·켜기, 처음 통과한 map 확인, 적용) 진행 기록을 "재부팅 필요"로 끝내고 관리 앱의 [지금 재부팅]을 안내합니다. 바뀐 것이 없으면 "설정이 끝나 있습니다"입니다. 설치기는 재부팅하지 않습니다.

**진행 기록**: `/data/local/tmp/nx4-kor-progress.txt`를 2.0.x 서비스(`hotspot.sh` `prog`)와 같은 꼴로 씁니다. 관리 앱(`Report.java`)이 그대로 읽어 막대를 보입니다.
- 줄 차례: `pct`, `state`(`run`·`done`·`reboot`·`fail`), `stage`(한국어 문구), `start`, `t`, `boot`(이번 부팅 id), `step`(진행 중일 때 `<단계>/6`), `ust`, `ut`. 644로 씁니다.
- 단계: 1 시작, 2 옛 판 정리, 3 공식 무선 모드, 4 NX4 KOR, 5 map 만들기·확인, 6 적용. 건너뛰는 단계가 있습니다.
- 무엇을 바꾸기 시작한 뒤(시작 전 계획 확인 뒤)에만 씁니다. 그 전에 멈추면(NEMESIS, Korea Projection 패키지, HMG-API 없음·낮음, 다른 모드의 변경) 쓰지 않습니다.
- 끝의 `stage` 문구는 설치기 머리말의 `*_MSG` 값입니다. 상태 판정(`bin/status.sh`)이 이 문장으로 판정 코드를 가르므로 바꾸면 함께 봅니다. `OTHERPLAN_MSG`·`APPLYFAIL_MSG`·`DONE_REBOOT_MSG`·`DONE_MSG`는 2.0.x 서비스와 같은 문장입니다.

**같은 판**: 관리 앱을 맨 앞(위 0)에서 엽니다. 그래서 뒤 단계에서 멈춰도 화면이 열리고, 타일이 없을 때 관리 앱을 여는 길로도 씁니다(NEMESIS나 Korea Projection 패키지가 있거나 HMG-API가 없거나 응답하지 않으면 그 전에 멈춥니다). nx4-kor는 다시 설치하지 않고, 공식 무선 모드는 스틱보다 낮을 때만 올리며, map은 없을 때만 만듭니다. 그다음 map 확인과 계획을 봅니다.

**지우기**
- `NX4/UNINSTALL`: nx4-kor만 지웁니다. HMG-API, 공식 무선 모드, 이 차의 map은 남깁니다.
  - 설치된 모드의 `bin/uninstall.sh` → `scripts/preun.sh`(관리 앱 작업 파일 지우기 → HMG-API에서 이 모드를 뺌. 2.1.0은 시스템 파일을 바꾸지 않아 적용할 것이 없음) → 기록 지우기 → 재부팅.
  - 옛 2.0.x면 위 2와 같이 설치기가 먼저 빼고 되돌리기만 적용한 뒤(`plan_check revert`) 옛 판의 `uninstall.sh`를 사본으로 돌립니다.
  - HMG-API를 먼저 지웠어도 남은 모드 폴더나 스틱의 사본으로 되돌립니다. 이때 `/system`은 DSP OTA 프로세스에서 순정 `mount`로 엽니다.
  - 2.1.0 이후의 `uninstall.sh`는 2.0.x의 기록(`/data/nx4-kor/backup`)을 되돌리지 못해 그 폴더만 남깁니다(2.0.x 위에 adb·HMG-API 앱으로 2.1.0을 넣은 차, PR #50). 그러면 설치기가 스틱의 `NX4/legacy-2.0`으로 마저 되돌립니다.
  - 모드 폴더 없이 2.0.x의 기록(`/data/nx4-kor/backup`)만 남았으면 스틱의 `NX4/legacy-2.0`으로 되돌립니다(위 2와 같음). HMG-API도 없으면 계획·적용 없이 그 사본의 `uninstall.sh`만 돌립니다. `legacy-2.0`이 없는 스틱이면 지우지 않고 멈춥니다.
- `NX4/UNINSTALL-ALL`: 위와 같고, 그 뒤 공식 무선 모드도 `engine remove`하고 계획이 되돌리기뿐이면 적용합니다. 공식 무선 모드만 남은 차에서도 됩니다(그때 결과 문구는 "공식 무선 모드를 지웠습니다"). 계획에 다른 변경이 있으면 적용하지 않고 "HMG-API 앱에서 변경 사항을 적용해 주세요(무선 모드 삭제)"로 알립니다. HMG-API와 map은 남깁니다(2026-11-23 사용자 결정).
- 설치기는 HMG-API를 지우지 않습니다(`UNINSTALL`·`UNINSTALL-ALL` 모두). HMG-API를 지우라고 하는 안내에는 모두 NEMESIS 1.17 경고를 둡니다: README "HMG-API를 지울 때", `troubleshooting.md` "되돌리기" 2, USB `README.txt` "지우기".
  - HMG-API 1.1.0-rc.8 이하를 NEMESIS 1.17에서 지우면 재부팅 한두 번 뒤 Android가 뜨지 않습니다([Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397)).
  - 지울 때 도는 것은 그 판을 설치할 때 저장한 삭제입니다. 그래서 먼저 rc.10 이상으로 올린 뒤 지우라고 안내합니다. 2.1.2부터 이 USB는 NEMESIS가 깔린 차에서 HMG-API를 올리지 않으므로(#75) 올리는 길은 HMG-API 릴리스(NEMESIS Manager용 `hmgapi-<판>-nemesis.zip`, USB 묶음, update zip)로 안내합니다. 2.1.1 이전의 이 USB는 HMG-API를 올린 뒤 NX4 KOR까지 설치하므로 NEMESIS가 깔린 차에는 안내하지 않습니다(PR #76 리뷰 1).
  - `FORCE`로 설치한 NEMESIS 1.17 차는 rc.9로 올리기만 해도 Android가 뜨지 않으므로, rc.9로 올리지 말라는 것도 함께 적습니다.
  - #397의 비상 USB 복구는 차에서 된 적이 없다는 것도 함께 적습니다.
- 관리 앱에는 지우기 버튼을 두지 않습니다(2026-11-24 사용자 결정, [#44](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/44)).
  - 2.1.0의 nx4-kor는 시스템 파일·Wi-Fi 설정을 바꾸지 않습니다. 그래서 HMG-API 앱에서 지워도 HMG-API가 앱·서비스·타일을 내리고, 기록 파일(`/data/nx4-kor`, `/data/local/tmp/nx4-kor*`)만 남습니다.
  - 남은 기록은 `NX4/UNINSTALL`로 정리합니다. 설치기 자신의 기록(`nx4-kor-usb.log`, 차에서는 `nx4-kor-ota-finish.sh`도)은 남깁니다. `/data/nx4-kor` 없이 `/data/local/tmp/nx4-kor*`만 남은 차에서는 "설치되어 있지 않습니다"로 끝나고 지우지 않습니다(설치기는 모드 폴더, 2.0.x 기록, `/data/nx4-kor` 중 하나가 있어야 지움). 남은 것은 해가 없는 작은 파일입니다.
  - 그래서 앱이 자기 자신을 지우는 흐름(root 쪽이 지우기 스크립트를 임시 폴더로 옮겨 돌림)은 만들지 않습니다.
- 기록: 스틱의 `NX4/install.log`에 이어 씁니다. 시작할 때 스틱의 앞 기록을 내비 쪽 기록(`/data/local/tmp/nx4-kor-usb.log`)으로 옮겨 두고, 끝날 때 그 전체를 스틱에 씁니다. 그래서 여러 번 눌러도 앞의 시도가 남고(빈 줄로 나뉨), 한 번 누른 기록은 한 번만 들어갑니다. 비우려면 스틱에서 그 파일을 지웁니다.
- 진단 기록(`diag`): 공식 무선 모드를 이 차에서 시험하기 전에 알아 둘 것([#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38))을 adb 없이 가져오려고 둡니다.
  - 관리 앱의 [USB 진단 기록 모으기]가 HMG-API의 수동 서비스 `diag`를 시작합니다. 앱은 진행 화면(위 "관리 앱")에 단계·%·경과 시간을 보이고, USB 저장이 끝나면 `NX4/diag/<시각>/` 경로와 걸린 시간을 보여 줍니다.
  - 요청과 결과: 앱이 개인 폴더의 `diag.req`에 요청 번호와 이번 부팅 id·누른 때(부팅 뒤 ms)를 쓰고 서비스를 띄웁니다. 서비스는 `/data/hmgapi/public/nx4-kor-diag.txt`(644)를 단계마다 통째로 새로 씁니다(임시 파일에 쓰고 `mv`). 첫 줄은 전과 같은 `<요청 번호> running|done|partial|error <문구>`이고, 그 아래에 `pct=<0~100>`, `step=<N>/8`, `took=<시작부터 초>`를 더합니다(2026-12-03). 앱은 첫 줄의 요청 번호가 자기 것일 때만 읽고, 아래 줄은 이 세 이름만 받습니다. 시간은 벽시계가 아니라 부팅 뒤 초(`/proc/uptime`)로 잽니다.
  - 단계와 시작 %(어림값. 서비스 기록 `logs/service/diag.log`에 단계마다 `진단 단계 N/8(P%): <하는 일> (부팅 뒤 S초)`를 남겨 차의 기록으로 고칩니다):

    | 단계 | 시작 % | 하는 일 |
    |---|---|---|
    | 1 | 0 | USB를 확인하고 NX4/diag 폴더와 임시 사본 폴더를 만듦 |
    | 2 | 2 | 내비 상태: logcat 받아 두기, `info.txt`, `/system/lib` md5·목록, 기능·권한 |
    | 3 | 25 | 동글 준비 정보(`dongle/`) |
    | 4 | 35 | 순정 iAP2 파일과 기록(`iap2/`) |
    | 5 | 45 | 순정 차량 서비스 값(`micom-dumpsys.txt`, 길어야 10초) |
    | 6 | 55 | 순정 framework 파일(`framework/`) |
    | 7 | 65 | HMG-API 상태·Car Report와 기록(`logs/`) |
    | 8 | 75 | USB에 저장: 모은 것을 항목(파일·폴더)마다 복사하며 75→95%, `sync` 동안 96%("USB에 쓰기를 마무리하고 있습니다."), 이름 바꾸기와 작업 표시 지우기 뒤 한 번 더 `sync` |

  - 완료(`done`·`partial`, 100%)는 마지막 `sync` 뒤에야 씁니다. 관리 앱이 완료를 보이면 "이제 USB를 빼도 됩니다"라서, 그 뒤에는 USB에 쓰는 일이 남지 않게 합니다. 2026-12-03 08:41 차에서 저장 도중 USB를 빼자 마운트 줄은 남은 채 `cp`가 `Transport endpoint is not connected`로 멈춘 일이 있었습니다. 그래서 항목마다 복사하기 전과 `sync` 뒤에 마운트 줄과 함께 USB의 `NX4/diag` 폴더가 보이는지 보고, 안 보이면 "저장하는 도중에 USB가 빠졌습니다. USB를 다시 꽂고, 끝날 때까지 빼지 말고 다시 눌러 주세요."로 멈춥니다(폴더는 보이는데 쓰지 못하면 전처럼 "저장에 실패했습니다…"). 멈추면 진단 기록에 `진단 멈춤(단계 N/8): <이유>`를 남기고, 결과 파일에 멈춘 단계·%를 둡니다.
  - 성능: 단계마다 작은 결과 파일 한 개를 새로 쓰고, 8단계는 항목(10여 개)마다 한 번 더 씁니다. 단계 기록 줄은 9줄입니다. 복사 자체는 전처럼 `cp -R` 한 번씩이라 걸리는 시간은 거의 같습니다.
  - Car Report 등 일부 파일을 복사하지 못하면 수집한 나머지를 USB에 저장하고 앱에 부분 완료로 표시합니다. 같은 진단 폴더의 `collection-errors.txt`에서 파일과 사유를 확인할 수 있습니다. 전원이 끊긴 뒤 다시 모으면 이전 진단이 쓰던 임시 사본을 정리합니다.
  - 담는 것:

    | 파일 | 내용 |
    |---|---|
    | `info.txt` | 스틱·설치된 모드 판, HMG-API 판, `getprop` 몇 개(`ro.build.product` 등), `/system/bin/busybox` 유무, md5에 쓴 busybox, `settings get global wifi_on`·`wifi_ap_on` |
    | `system-lib-md5.txt` | `/system/lib` 아래(하위 폴더 포함) 모든 파일과 링크의 md5와 경로. 공식 모드의 네이티브 레시피(`libCarPlayCore.so`, `libiap2session.so` 등)가 이 차의 라이브러리에 맞는지 PC에서 견줍니다 |
    | `system-lib-ls.txt` | 같은 폴더의 `ls -lR`(이름·크기·링크 대상). busybox 없이 모읍니다 |
    | `features.txt`, `permissions-ls.txt`, `featurexml-<onebin>.cfg` | 지금 켜진 순정 기능(`pm list features`), `/system/etc/permissions` 목록, 기능을 지우는 순정 설정 사본. Wi-Fi 칩 전원이 달린 순정 핫스팟 기능이 켜졌는지 봅니다(2.0.x 자동 설정의 "핫스팟 기능을 먼저 켜는 갈래") |
    | `hmgapi-status.txt` | `hmgapid engine status`. HMG-API가 바꾼 파일마다 순정·기대·지금 md5가 있어, 모드가 적용된 뒤에도 순정 md5를 압니다 |
    | `car-report.txt`, `car-report-*.json`·`.md` | `hmgapid engine report`(HMG-API Car Report)의 출력과 보고서 파일. 이 차에서 찾은 훅 지점(`map_car`), map 확인, 기능, 모드, 오류가 들어 있습니다. HMG-API가 VIN·일련번호를 넣지 않고 기록 줄을 가립니다 |
    | `logs/` | 이 모드의 `ap.log`, 서비스 기록(`/data/hmgapi/logs/nx4-kor/`, `nochip.log` 포함), `/data/local/tmp/nx4-kor/*.txt`(map 만들기·확인·계획·적용 결과), `/data/local/tmp/nx4-kor-*.txt`(상태 파일, 칩 없음 기록), HMG-API 설치 기록, HMG-API Wi-Fi 지기 기록(`hmgapi-wifi.log`, 2.1.2-beta.4부터), HMG-API 기록(`/data/hmgapi/logs/hmgapi/log.log`와 넘긴 `log.log.1`을 `hmgapi-log.log`·`hmgapi-log.log.1`로, 2.2.0-beta.2부터). 마지막은 HMG-API 앱 Logs 탭과 같은 기록입니다. 이 모드의 `[nx4-kor]` 줄과 `kor_tbt_log`를 켰을 때의 `CarPlay diag: …` 줄(곧 회전 판단, 차선 안내 번호)이 여기 있어, 차에서 본 계기판 일(#89·#90·#96)을 사진 없이 볼 수 있습니다. 뒷좌석 벨트·SBR 조회 기록(`rear belt (NX4 KOR, #126): …`, 위 "뒷좌석 벨트 조회 기록")도 여기 있습니다. HMG-API가 가리지 않은 원본이라 길 이름·목적지 이름과 함께 블루투스·MAC 주소, VIN·일련번호, 전화번호, 이메일이 들 수 있습니다(HMG-API Car Report는 같은 줄에서 이 값들을 가림, `Report.java` `SECRETS`) |
    | `dongle/` | USB Wi-Fi 동글 드라이버를 이 차 커널에 맞춰 빌드하고 순정 HAL 자리에 잇는 데 필요한 것([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48) 1단계). 아래 표 |
    | `iap2/` | 순정 iAP2 파일 사본과 목록(진단 서비스 `diag_iap2`, 2026-11-27). 카플레이 차선 안내가 계기판에 오지 않는 원인([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90))을 PC에서 봅니다. 아이폰에 알리는 CarPlay 연결 정보(iAP2 identification)를 만드는 쪽입니다. 들어 있는 것: `/system/lib`의 `.so`와 `/system/app`의 apk·odex 중 이름에 iap2가 든 것(대소문자 가리지 않음). 공식 모드의 `carplay-identification-fc7` 패치가 고치려다 이 차에서 실패하는 네이티브 `libiap2session.so`와, Java 쪽 연결 정보 메시지(`Iap2ServerApp.odex`의 `Iap2InitInformationMsg`, HMG-API 훅 지점 `iap2.init_info`)가 여기 듭니다. `files.txt`는 `/system` 몇 폴더(두 단계까지)의 이름에 iap2·carplay가 든 파일 경로(이름만), `README.txt`는 공개하지 말라는 안내입니다. `logcat-iap2.txt`는 안드로이드 기록(`logcat -b main -b system -d`, 버퍼 크기 `-g`도 머리에) 중 iAP2·길안내·차선·identification 줄만 남긴 것입니다(진단 서비스 `diag_logcat`, 2026-12-03). 순정 iAP2가 아이폰에 차선 안내 항목을 알리는지 실제 기록으로 보려는 것입니다. 이 차의 logcat은 CAN 상태 줄로 차서 몇 초분만 남을 수 있어(HMG-API `LogKeeper`), 진단을 시작하자마자 다른 일보다 먼저 내비 안 임시 폴더에 받아 두고 나중에 거릅니다(거르지 않은 것은 USB에 남기지 않음, PR #129 리뷰 3). logcat이 버퍼마다 찍는 머리줄(`--------- beginning of …`)은 세지 않습니다. 일련번호·MAC 꼴(커널 로그와 같은 규칙)이 든 iAP2 줄은 내용을 빼고 시각·태그만 남깁니다. 16진 패킷 덤프도 이 규칙에 걸리므로, 차선 메시지 번호 `5204`가 든 줄이면 `5204가 듦`을 붙입니다(리뷰 4). 끝에 전체·남긴 줄 수, 그중 내용을 뺀 줄 수, 첫·끝 줄의 날짜·시각을 적습니다. 버퍼를 한 번 읽고 줄마다 셸 `case`로만 고르므로 따로 도는 프로그램이 없습니다. 복사하지 못한 파일은 지우고 `failed.txt`에 적고, 맞는 파일이 없으면 `none.txt`. **순정 바이너리이므로 이 폴더는 공개 이슈에 올리지 않습니다** |
    | `micom-dumpsys.txt` | 순정 차량 서비스 4개(`com.hkmc.micom.usm`·`bcm`·`datc`·`hev`, Tilepad 리포트와 같음)의 `dumpsys` 중 `이름: 숫자`·`이름 = 숫자`(-숫자, `0x`16진 포함) 꼴의 줄만(진단 서비스 `diag_micom`, [#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126) 선택지 A, 2026-12-03). 뒷좌석 벨트 경고음과 운전자 보조 경고 음량(`ASSISTANCE_WARNINGVOLUME`)을 살피려는 것이고, 그 시각의 설정·상태 값일 뿐 경고음이 울렸는지는 알려 주지 않습니다. 고르는 규칙은 Tilepad `CompatReport.numericLines`와 같습니다(이름은 글자로 시작하고 글자·숫자·`_`·`.`·`[`·`]`·빈칸만). 그래서 VIN 같은 글자 값, 전화번호 꼴, 기호가 든 이름의 줄은 남지 않습니다. 꼴이 맞아도 값이 10진 10자리·16진 9자리 이상이면(IMEI 15자리, 전화번호 11자리, MAC `0x`12자리 꼴) 빼고 그 줄 수만 적습니다(PR #129 리뷰 8). 서비스마다 `== <이름>: 전체 N줄 중 숫자 줄 M`(뺀 긴 값이 있으면 `, 긴 숫자 값 L줄은 뺌`)을 적고, 서비스가 없거나(`Can't find service`) 덤프가 비면 그렇다고 적습니다. Android 4.4 `dumpsys`는 시간 제한이 없어 서비스가 멈추면 끝나지 않으므로, 네 덤프를 한꺼번에 뒤에서 띄우고 10초만 기다립니다. 그때까지 끝나지 않은 덤프는 죽이고 `10초 안에 끝나지 않아 기다리지 않음. 받은 N줄 중 …`으로 받은 데까지만 거릅니다(리뷰 9). `dumpsys`를 죽여도 서비스 안에서 `dump()`를 돌던 바인더 스레드는 풀리지 않으므로, 끝나지 않은 서비스는 부팅 id와 함께 `/data/nx4-kor/diag-dumpsys-stuck`에 적어 두고 같은 부팅의 다음 진단에서는 그 서비스만 덤프하지 않습니다(`이번 부팅에서 전에 덤프가 끝나지 않아 건너뜀`, 리뷰 11). 진단을 누를 때마다 그 서비스의 스레드가 하나씩 묶이지 않게 하려는 것이고, 다른 서비스와 나머지 진단은 그대로 모으며 재부팅하면 다시 덤프합니다. 보통 1초 안팎, 길어야 10초 걸리고, 줄마다 셸 `case`·변수 자르기만 씁니다 |
    | `framework/` | 순정 인터페이스 선언을 PC에서 풀어 볼 framework odex 사본(진단 서비스 `diag_decl`, [#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126) 선택지 B, 2026-12-03). NX4에 뒷좌석 버클 조회 메서드(`ITM_HSCANService`)와 벨트 관련 계기판 콜백(`INavigationClusterListener$Stub`의 `TRANSACTION_*`)이 있는지 직접 가리려는 것입니다. `ITM_HSCANService`가 든 `com.hkmc.ext.hcan.odex`(HMG-API `Hub`의 `HCAN_JAR`)는 이름으로 고릅니다. 그 밖에는 `/system/framework`의 odex 중 두 클래스의 타입 이름(`Lcom/hkmc/telematics/hscan/tm_interface/ITM_HSCANService;`, `Lcom/hkmc/cluster/INavigationClusterListener$Stub;`)이 든 것을 busybox `grep`으로 골라 그대로 복사합니다. 그 클래스를 쓰기만 하는 파일도 걸립니다. `found.txt`는 고른 odex마다 그 까닭, `framework-ls.txt`는 `/system/framework`의 이름·크기(복사하지 않은 것도), `README.txt`는 공개하지 말라는 안내입니다. busybox `grep`이 없으면 `com.hkmc.ext.hcan.odex`만 복사하고 `no-grep.txt`에 적습니다. 복사하지 못한 파일은 지우고 `failed.txt`에 적습니다. odex마다 `grep` 두 번입니다. **순정 바이너리이므로 이 폴더는 공개 이슈에 올리지 않습니다** |

  - `dongle/`(진단 서비스 `diag_dongle`, 읽기만 함):

    | 파일 | 내용 |
    |---|---|
    | `kernel.txt`, `modules.txt` | 커널 판(`osrelease`, `/proc/version`), 모듈 적재 조건(`modules_disabled`, `sig_enforce`), `cfg80211`이 있는지, USB 포트 전원 매개변수(`/sys/module/*/parameters/vbus*`), `boot_id`(시동 끄고 켜기가 새 부팅인지 견줌), `wifi.interface`·`wlan.driver.status`, `/proc/modules` |
    | `config.gz`, `config.txt`, `config-sum.txt` | 차 커널 설정(`/proc/config.gz`)과 푼 것, gz의 md5와 푼 것의 md5·sha256. 드라이버 빌드의 커널 설정과 같은지 PC에서 견줍니다(`sh drivers/config-sum.sh config.txt`, `drivers/README.md` "커널 준비"). 없으면 그렇다고 적습니다 |
    | `system-wifi-ls.txt`, `system-wifi-md5.txt`, `ko-vermagic.txt` | `/system/wifi`(순정 `bcmdhd.ko` 등)의 목록·md5, `/system/wifi`·`/system/lib/modules`의 `.ko`마다 vermagic |
    | `wifi-strings.txt` | 순정 HAL(`libhardware_legacy.so`)·`hostapd`·`wpa_supplicant`·`netd`에서 드라이버 관련 문자열만(모듈 이름, insmod 인자 `iface_name` 등, `nl80211`, `add_ie`) |
    | `usb.txt`, `usb-ls.txt`, `usb-drivers.txt` | USB 장치의 ID·속도·전력·종류·제조사·제품 이름(일련번호는 넣지 않음), 버스·컨트롤러 경로, 드라이버에 붙은 인터페이스 |
    | `net-ls.txt`, `dmesg-usb-wifi.txt` | 네트워크 장치 이름과 경로(MAC은 넣지 않음), 커널 로그 중 USB·Wi-Fi 줄과 커널 오류 줄(`Unable to handle`·`Internal error`·`Oops`·`BUG:`·`WARNING:`·`Kernel panic`·`PC is at`·`Backtrace`·`Call trace`, 드라이버 함수 `phl_`·`nx4_`·`role-stop`, USB 허브 `khubd`·`hub_`, 호출 스택 프레임 `[<주소>] (함수) from [<주소>] (함수)` 통째로. 모듈 이름 `bcmdhd`는 위 `dhd`에 이미 걸림. 동글 드라이버가 분리 중에 죽었는지 보려는 것, #122). `SerialNumber` 줄과 MAC이 든 줄(`mac=`, `MAC Address`, `macaddr`, `hwaddr`, `xx:xx:xx:xx:xx:xx`·`xx-xx-…`·구분자 없는 12자리 꼴)은 뺌(PR #66 리뷰 1·3). 12자리 꼴은 같은 길이의 다른 16진수·숫자가 든 줄도 빼지만, 공개 이슈에 올릴 기록이라 덜 남기는 쪽을 골랐습니다 |
    | `mount.txt` | 두 동글 드라이버 중 하나를 순정 `bcmdhd.ko` 자리에 bind mount하는 안([#80](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/80))을 가르는 값. SELinux 모드(`getenforce`, `/sys/fs/selinux/enforce`), init·진단 서비스·`system_server`(Wi-Fi HAL이 insmod하는 곳)와 이름에 `hmgapi`가 든 프로세스 모두의 ppid·시작 시각(부팅 뒤 초, 순정 bcmdhd는 약 9.7초에 올라감)·mount 이름공간(`/proc/<pid>/ns/mnt`)·SELinux 도메인(`attr/current`). HMG-API 쪽은 데몬(comm `hmgapid`, ppid 1)에 "데몬"을 붙입니다. 부팅 서비스는 데몬이 띄우므로 데몬의 시작 시각을 봅니다. 요청 worker·클라이언트(`hmgapid`)와 차량 서비스(`hmgapi.vehicle`)도 함께 적힙니다. init과 mount 이름공간이 다른 프로세스 목록(앞 100줄), init·진단 서비스·`system_server`·데몬의 `/`·`/system`·`/data` mountinfo 줄(전파 표시 `shared`·`master`), 커널 기록의 `avc:` 줄(앞 50줄, MAC 꼴은 뺌). 이름공간 링크가 있는데 대상을 못 읽으면(거절, 차의 툴박스 `ls`는 이때 아무것도 찍지 않음) "링크는 있음"으로, 링크가 없으면 `ls`의 오류 문구로 적어 둘을 가릅니다. busybox 없이 `/proc`와 커널 기록만 읽습니다. `wifi-strings.txt`도 HAL의 모듈 확인 문자열(`module_info`·`module_version`·`/proc/modules`)을 찾습니다 |

    md5·압축 풀기·문자열은 busybox로 합니다. busybox가 없으면 `config.gz` 복사와 목록만 남기고 그렇다고 적습니다. 고른 busybox에 `gunzip`·`sha256sum`·`strings`(또는 `grep -m`·`-E`)가 없으면 빈 값 대신 그 까닭을 적고(`config-sum.txt`, `ko-vermagic.txt`, `wifi-strings.txt`, PR #66 리뷰 2), `config.gz`는 PC에서 풉니다. `config-sum.txt` 첫 줄에 쓴 busybox를 적습니다. 동글을 꽂은 채 모으면 그 동글의 ID와 경로도 담깁니다.

  - 라이브러리 해시, 커널 설정 압축 풀기, 동글 관련 문자열 추출에는 내비의 `/system/bin/busybox`, 설치된 모드의 `bin/busybox`, 설치 USB의 `NX4/install/payload/bin/busybox` 순으로 확인해 실행되는 첫 BusyBox를 씁니다. USB 파일은 내비 작업 폴더에 복사한 뒤 설치된 모드에 기록된 SHA-256과 일치할 때만 실행합니다. 쓸 수 있는 BusyBox가 없으면 사유를 적고 라이브러리 목록·크기, Car Report 등 기본 진단을 계속 모읍니다.
  - HMG-API 명령(`engine status`·`report`)은 HMG-API가 응답할 때만 부릅니다. 둘 다 읽기만 합니다(Car Report는 HMG-API 폴더의 `public/reports`에도 씀).
  - 비밀번호가 든 Wi-Fi 설정 파일(`softap.conf`, `hostapd-nx4.conf`, `wpa_supplicant.conf`)과 이 모드의 백업 폴더(`/data/nx4-kor/backup`)는 넣지 않습니다.
  - 선택 항목을 읽지 못하면 진단 서비스 기록에 사유를 남깁니다. USB 쓰기에 실패하거나 저장 도중 USB가 빠지면 관리 앱에 멈춘 단계와 이유를 표시합니다.

adb가 있으면(HMG-API를 USB로 설치한 뒤에는 hmgapid가 root를 줌):

```sh
adb push hmgapi-nx4-kor-2.0.0.zip /data/local/tmp/
adb shell hmgapid engine install /data/local/tmp/hmgapi-nx4-kor-2.0.0.zip
adb shell am start -n io.github.jayparklab.nx4kor/.StatusActivity
# 지우기
adb shell "hmgapid sh 'sh /data/hmgapi/mods/nx4-kor/bin/uninstall.sh'"
```

## 묶음과 라이선스 파일

`scripts/build.sh`가 HMG-API의 `tools/mkmodpkg.sh`로 서명한 모드 zip과 USB 묶음을 만듭니다. 라이선스 파일도 함께 들어갑니다(남에게 묶음을 줄 때 필요).
- `mkmodpkg.sh`는 `HMGAPI_SRC/out`의 고정 경로(`engine-host`, `packages/nx4-kor-<판>.zip`)에 씁니다. 같은 `HMGAPI_SRC`로 함께 도는 다른 빌드(손 빌드, 테스트)가 그 zip을 덮어 남의 묶음(테스트 키로 서명한 것 등)을 복사하지 않게, `build.sh`는 `mkmodpkg.sh`를 부르고 그 zip을 복사할 때까지 `HMGAPI_SRC/out/.nx4-kor-build.lock`을 잠급니다([#124](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/124)). 잠금에는 쥔 빌드의 pid와 명령줄을 적고, 그 pid의 지금 명령줄이 다르면(끝난 빌드) 치웁니다. `NX4_HMGAPI_LOCK_WAIT`초(기본 300) 안에 못 얻으면 어느 빌드가 쥐었는지 알리고 멈춥니다.
- 모드와 USB 맨 위: `LICENSE`(AGPL-3.0), `NOTICE.md`(원저작권과 이 저장소의 변경)
- busybox(BusyBox 1.36.1, Alpine 저장소에서 받아 `NOTICE.md`의 SHA-256과 맞을 때만. [`release.md`](release.md) "busybox")와 그 라이선스 안내(GPL-2.0, 대응 소스 위치): 모드의 `bin/busybox`·`bin/busybox-LICENSE.txt`, USB 맨 위 `BUSYBOX-LICENSE.txt`. 안내가 없으면 묶음을 만들지 않습니다.
- HMG-API USB 묶음을 함께 넣으면 그 판과 소스 위치: USB 맨 위 `HMGAPI-SOURCE.txt`
- USB Wi-Fi 동글 드라이버(GPL-2.0, `NX4_DRIVERS`로 줄 때): 모드의 `drivers/COPYING`(GPL-2.0 전문)과 `drivers/SOURCE.txt`(원본 드라이버 커밋, 이 저장소 `drivers/`의 커밋, 커널 소스 자산), 각 `.ko`의 빌드 정보 `bcmdhd.ko.txt`. 차에 넣을 `.ko`는 CI 빌드만 받습니다(빌드 정보에 에뮬레이션 표시가 있으면 묶음을 만들지 않음). 릴리스 워크플로가 같은 커밋에서 빌드해 넣습니다([`release.md`](release.md)).
- USB `README.txt`에 이 묶음을 만든 소스 커밋을 적습니다(커밋하지 않은 수정이 있으면 그렇다고 적음).

## 다른 패키지·모드와 함께 쓸 때

이 모드의 훅은 한국 카플레이 길안내, 카플레이 채널 넘기기 다시 부르기, 카플레이 차선(iAP2 라이브러리를 메모리에서 바꿈), 카플레이 그림 멈춤 복구, 읽기만 하는 뒷좌석 벨트 조회 기록뿐이고(위 "[한국 카플레이 길안내](#한국-카플레이-길안내-hooks-67)", "[카플레이 채널 넘기기 다시 부르기](#카플레이-채널-넘기기-다시-부르기-hooks-131)", "[카플레이 차선](#카플레이-차선-hooks-90)", "[카플레이 그림 멈춤 복구](#카플레이-그림-멈춤-복구-hooks-122)", "[뒷좌석 벨트 조회 기록](#뒷좌석-벨트-조회-기록-hooks-126)"), Wi-Fi를 직접 쓰지 않습니다. 부딪히는 것은 공식 무선 모드와 HMG-API 프로젝션 AP 쪽이고, 이 모드는 관리 앱으로 알리기만 합니다.
- DiPO 안 계기판 호출 8곳(`change`)과 길안내 멈춤(`observe`). `mod.json` `hooks.points`에 선언해 HMG-API 계획(충돌 검사)에 보입니다.
- 순정 내비 안 단속 정보 프레임 두 메서드(`NavigationCluster.updateTBTTrapInfo`·`updateTBTTrapInfoNew`). map에 없는 메서드라 이름으로 걸고 선언하지 않아, **HMG-API 계획에 보이지 않습니다**(#96). 막대 칸(`barGraphLevel`)만 바꿉니다. 같은 메서드를 바꾸는 다른 모드(Korea Projection의 `TrapBar` 등)가 있으면 그 칸이 겹칩니다. 공식 무선 모드는 이 프레임을 건드리지 않습니다.
- HSCAN을 쓰는 앱 프로세스마다 순정 HSCAN의 `ITM_HSCANService$Stub.onTransact`와 `$Stub$Proxy`의 뒷좌석 벨트·SBR 조회(#126). 이것도 이름으로 걸어 **HMG-API 계획에 보이지 않습니다**. 읽기만 하므로 같은 메서드에 거는 다른 모드의 값을 바꾸지 않습니다.
- DiPO 안 `dipo.carplay.decode_failure`·`screen_timeout`(`observe`, #122). `mod.json`에 선언해 HMG-API 계획에 보이고, 결과·예외·인자를 바꾸지 않습니다. 불리면 `dipo.carplay.force_key_frame`을 `Points.call`로 부릅니다(2초에 한 번까지). 공식 무선 모드가 같은 요청을 하게 되면 둘이 한 번씩 요청하니 `cp_key_frame`을 끕니다(위 "[카플레이 그림 멈춤 복구](#카플레이-그림-멈춤-복구-hooks-122)").
- 순정 iAP2 서버 안 `iap2.service.receive_connect`·`receive_disconnect`(`observe`, #131). `mod.json`에 선언해 HMG-API 계획에 보이고, 결과·예외·인자를 바꾸지 않습니다. 공식 무선 모드는 이 둘을 `Points.call`로 부르기만 하고 선언하지 않아 겹치지 않습니다. 다른 모드가 iAP2 서버에서 `receive_connect`나 `receive_disconnect(5)`를 부르면 남의 호출로 보고 다시 부르기를 그만둡니다.
- 순정 iAP2 서버 안 `framework.runtime.load`·`load_library`(`observe`, #90)와 그 프로세스 메모리의 `libiap2session.so` 여섯 곳. 훅 지점은 `mod.json`에 선언해 HMG-API 계획에 보이지만, 여섯 곳은 HMG-API 네이티브 패치 계획에 들지 않습니다. 다른 모드·패키지가 같은 바이트를 먼저 바꾸면 이 모드는 순정 바이트가 아니라 쓰지 않고(여섯 곳이 모두 같은 값이면 이미 된 것으로 봄), 이 모드가 먼저 바꾸면 그쪽 레시피가 순정 바이트를 찾지 못합니다. 라이브러리 파일을 바꾼 패키지가 있으면 md5가 달라 쓰지 않습니다. 공식 무선 모드의 `libiap2session.so` 레시피(0x129c6·0x1aa04)와는 겹치지 않습니다.

| 함께 있는 것 | 일어나는 일 | 관리 앱 판정 |
|---|---|---|
| NEMESIS 자체, NEMESIS로 설치한 무선·핫스팟 패키지(Korea Projection, 무선 패키지 등) | 2.1.2부터 USB 설치기는 NEMESIS가 깔린 차(`/system/xbin/nemesis`)에서 설치·업데이트를 하지 않고 멈춥니다([#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75), 2026-11-26 사용자 결정. 관리 앱·훅은 그대로). 무선·핫스팟 패키지는 그 `hostapd`가 HMG-API 프로젝션 AP와 Wi-Fi를 다툽니다. 그중 Korea Projection(`/data/nemesis/apps/korea.projection`)이 있으면 USB 설치기가 설치·업데이트를 하지 않고 멈춥니다(위 "설치·업데이트 순서" 0, [#13](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/13) 2026-11-24 사용자 결정). NEMESIS 실행 파일 없이 다른 NEMESIS 패키지 폴더만 남은 것과 지우기는 막지 않습니다 | 순정(netd)이 띄운 것이 아닌 `hostapd`가 돌고 연결이 없으면 `otherwifi`(그 패키지를 지우고 재부팅) |
| 공식 무선 모드와 같은 훅 지점에 `replace` 훅을 거는 다른 HMG-API 모드(한국 계기판 맞춤 등) | HMG-API는 모드를 id 순서(`requires`로 이어진 모드가 먼저, 그다음 id 이름순)로 올리고, 같은 지점을 `replace`하는 뒤쪽 모드의 훅을 통째로 끕니다(계획 `hooks <id> won't load: conflict: …`, HMG-API 로그 `mods: <id> not loaded: conflict: …`). `wireless-carplay-aa`보다 id가 앞인 모드와 겹치면 공식 모드가 꺼집니다([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)) | 공식 모드가 꺼진 쪽이면 `wmhooksoff`(HMG-API 앱의 Mods에서 겹치는 모드를 끔). 한국 맞춤은 이 저장소의 모드가 `change`·`observe`로만 겁니다(#67) |
| 공식 무선 모드를 꺼 두거나 지움 | 무선 카플레이·안드로이드 오토와 계기판 길안내가 없습니다. 이 모드는 `requires`로 걸지 않아 관리 앱은 그대로 열립니다 | `wirelessoff`, `nowireless` |
| HMG-API의 "집 Wi-Fi"(HMG-API 앱 설정 > Home Wi-Fi, 기본 꺼짐) | 차를 끈 지 30초 뒤나 주차하면 HMG-API가 프로젝션 AP를 끄고 내비의 Wi-Fi 클라이언트로 집 Wi-Fi에 붙고, 차가 켜지면 되돌립니다(rc.8 `engine/HomeWifi.java`). 둘 다 HMG-API가 하므로 2.0.x처럼 Wi-Fi 설정 잠금과 부딪히지 않습니다 | 클라이언트가 도는 동안 `wificlient` |
| NEMESIS 1.17(LivePatch) | NEMESIS가 `/system/bin/app_process`를 자기 스크립트로 바꾸고 `app_process.real`로 Android를 띄웁니다(부팅마다 다시 씀). HMG-API 1.1.0-rc.9부터 이것을 알아보고 래퍼를 `app_process.real`에 넣습니다. rc.8 이하는 이것을 모릅니다. 그래서 NEMESIS 1.17이 먼저 깔린 차에는 설치를 거절하고("isn't a known stock build"), 업데이트도 래퍼를 실제로 바꾸지 못하며, 지우면 재부팅 한두 번 뒤 Android가 뜨지 않습니다. 그 거절을 `FORCE`로 넘겨 설치한 차는 rc.9로 올리면 Android가 뜨지 않고, rc.10이 그런 차를 NEMESIS가 남긴 순정 파일로 다시 설치합니다([Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397), HMG-API 1.1.0-rc.10 릴리스 노트). 2.1.1부터 이 모드와 설치기의 최소 판을 rc.10으로 두어, 설치기가 낮은 HMG-API를 스틱의 rc.10으로 먼저 올립니다. 지우기 안내는 위 "지우기" | 관리 앱은 NEMESIS 판을 보지 않습니다. HMG-API가 rc.10보다 낮으면 `oldhmgapi` |
| 순정 일반 핫스팟을 켬(핫스팟 메뉴가 있는 차) | HMG-API 지기는 이미 떠 있는 AP를 그대로 둡니다. 일반 핫스팟 SSID로 떠 있으면 폰이 카플레이 Wi-Fi를 찾지 못할 수 있습니다 | `aphotspot`(순정 핫스팟을 끄고 재부팅) |

## 차에서 확인할 것

- **HMG-API가 NX4에서 map을 만들고(`map-car --write`) 확인(`verify-map`)을 통과하는지.** 실패하면 무선 기능을 적용하지 않습니다(`/data/local/tmp/nx4-kor/map-car.txt`, `verify-map.txt`). 2026-11-23 만들기, 11-25 확인 393/393으로 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **공식 무선 모드(2.2.0)의 훅 41개 지점이 NX4 map으로 켜지는지.** 하나라도 없으면 HMG-API가 그 모드의 훅을 끕니다(HMG-API 로그 `mods: wireless-carplay-aa not loaded: …`, 관리 앱 판정 `wmhooksoff`). 켜지면 `mods: loaded wireless-carplay-aa …`가 남고 관리 앱 상태표의 "공식 무선 모드"가 "…, 켜짐"입니다. 2026-11-25 2.1.0-beta.3에서 켜짐을 확인했습니다(`wm_hooks=on`, [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **공식 모드의 네이티브 레시피가 NX4 라이브러리에 맞는지**(`libCarPlayCore.so` 등). 맞지 않는 레시피는 아무것도 쓰지 않습니다. USB 진단 기록의 `system-lib-md5.txt`(순정 상태일 때)나 `hmgapi-status.txt`의 순정 md5로 레시피의 기대 md5와 견줍니다. 2026-11-25 진단 기록으로 견줘 5개 중 4개 라이브러리가 맞거나 고칠 것이 없었고, `libCarPlayAudio.so`만 판이 달라 무선 소리로 확인합니다([#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)).
- **USB 진단 기록이 모이는지.** 2026-11-25 확인 창에서 [모으기]를 골라 `NX4/diag/20261125-173958`이 모였습니다(Car Report 포함, [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)). USB `NX4/install.log`로 보면 [모으기](17:39:58)부터 다 모일 때(17:40:30)까지 약 30초 걸렸습니다.
  - 관리 앱 버튼을 누르면 진행 상태와 완료 경로가 표시되고, USB가 없으면 연결 안내가 나오는지.
  - 진단이 도는 중에 관리 앱을 다시 열어도 결과 화면 띠가 끝까지 따라가 "이제 USB를 빼도 됩니다"로 바뀌는지. 열 때 `launch` 서비스가 상태 파일을 새로 써 화면을 다시 그리는 길이라, `hmgapid`가 없는 에뮬레이터에서는 보지 못합니다(PR #134 리뷰 1). 관리 앱을 열자마자 버튼을 누르고 진단 화면에서 지도로 나갔다가, 끝난 뒤 관리 앱을 다시 열어 버튼을 누르면 그 끝 화면이 나오는지도 봅니다(리뷰 6).
  - [모으기] 뒤 `NX4/diag/<시각>/`가 생기고 `system-lib-md5.txt`에 md5가 있는지(`info.txt`의 `md5_busybox`가 무엇인지).
  - `car-report.txt`가 HMG-API의 "usage:"가 아니라 보고서인지(`engine report`가 없는 HMG-API 판이면 빠짐).
  - 모으는 데 얼마나 걸리는지. Car Report는 map 만들기와 같은 분석이라 1~2분을 어림합니다.
  - `dongle/`에 차 커널 설정(`config.gz`·`config.txt`)이 있는지, `config.txt`가 드라이버 빌드의 커널 설정과 같은지(`sh drivers/config-sum.sh config.txt`가 "같음"), `wifi-strings.txt`에 HAL이 올리는 모듈 이름·insmod 인자가 보이는지. `mount.txt`에서 `system_server`의 mount 이름공간이 HMG-API 데몬과 같은지(다르면 mountinfo의 `shared`·`master`로 bind mount가 전해지는지), init과 이름공간이 다른 프로세스가 있는지, SELinux 모드와 데몬·`system_server`의 도메인, `avc:` 줄, HMG-API 데몬이 순정 bcmdhd(약 9.7초)보다 늦게 뜨는지([#80](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/80)). DSP OTA 프로세스에서 `/proc/config.gz`·`/sys`를 읽을 수 있는지도 여기서 드러납니다. 결과는 [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)에 적습니다.
  - `iap2/`에 순정 `libiap2session.so`와 `Iap2ServerApp.odex`(또는 apk)가 있는지, 라이브러리의 md5가 `system-lib-md5.txt`의 값과 같은지, `files.txt`에 다른 iAP2·CarPlay 파일이 보이는지. PC에서 CarPlay 연결 정보에 차선 안내 항목이 있는지 읽고, 결과는 [#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90)에 적습니다.
  - `iap2/logcat-iap2.txt`에 순정 iAP2·길안내 줄이 있는지, 머리의 버퍼 크기와 첫·끝 줄 시각으로 버퍼가 몇 초분인지, 카플레이를 연결한 때가 버퍼 안에 드는지. 몇 초분뿐일 수 있으니 길안내 중 차선 안내가 나오는 곳에서 바로 [USB 진단 기록 모으기]를 누릅니다. 내용을 뺀 줄(`일련번호·MAC 꼴이 있어 내용을 뺌`)과 `5204가 듦`도 셉니다. 연결 때의 줄이 꼭 필요하면 HMG-API `LogKeeper`처럼 태그를 걸러 계속 받는 길이 있으나 상주 프로세스라 #90에서 따로 정합니다. 결과는 #90에 적습니다.
- **카플레이 차선 안내가 계기판에 나오는지**([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90), 위 "[카플레이 차선](#카플레이-차선-hooks-90)"). `kor_tbt_log`를 켜고 차선 안내가 있는 경로(TMAP, 네이버 지도, 카카오내비 각각)에서 USB 진단을 모읍니다. `CarPlay lane 122:`의 세션 요약은 수신 횟수, 빈 본문·그룹·목록, 하나 이상의 차선으로 출력을 요청한 횟수와 마지막 인덱스·차선 수, 바이트로 온 차선을 읽은 수(`bytesRead`)와 못 읽은 수(`bytesUnread`)를 남깁니다. 이 요약은 회전 상세 로그 300줄 한도와 독립적입니다. 회전 링크(item 12)는 타입 1·5를 모두 읽습니다.
  - iAP2 서버가 뜰 때 `iAP2 server (NX4 KOR, #90): the lane message (0x5204) is let through to DiPO (6 places written in memory)` 한 줄이 있는지. 다른 줄이면 그 까닭(md5, 순정 바이트 아님, 자리 없음, 못 씀)을 #90에 적습니다.
  - 차선이 나오는 교차로에서 `received`·`bytesRead`·`requested`가 늘고 `bytesUnread`가 0인지. `lane bytes unread`·`a lane's bytes didn't read (…)` 줄이 있으면 그 바이트를 #90에 적습니다(차선 꼴이 다름).
  - 계기판의 차선 수와 화살표, 갈 차선의 색(흰색·파란색, 갈 수 없는 차선은 회색)이 폰 화면과 맞는지. 특히 TMAP·카카오내비의 직진 차선과 "직진 + 우회전" 차선에 직진 화살표가 있는지. 다르면 그때의 `CarPlay diag: lane 122 bytes …`와 사진을 #90에 적습니다. 이 줄로 앱마다 차선을 어떻게 보내는지(경로 각도 규칙)도 이 차에서 처음 확인합니다.
  - 카플레이를 끊었다 붙이거나 앱을 바꿔도 차선이 계속 나오는지, 차선이 없는 구간에서 지난 차선이 남지 않는지.
- **뒷좌석 벨트·SBR을 누가 언제 묻는지**([#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126), 위 "[뒷좌석 벨트 조회 기록](#뒷좌석-벨트-조회-기록-hooks-126)"). 재부팅 뒤 USB 진단의 `logs/hmgapi-log.log`에서 `rear belt (NX4 KOR, #126)` 줄을 봅니다.
  - **zygote 줄:** `ITM_HSCANService not found with the boot class loader (IllegalArgumentException: class not found: …)`이면 예상대로입니다(boot classpath 밖). 까닭이 `no hook point …`이면 map에 지점이 없어 아무 데도 걸리지 않으니 #126에 적습니다.
  - **앱 줄:** `logging queries of … (in <프로세스>; …)`가 HSCAN을 쓰는 앱마다 있는지, 어느 프로세스인지 봅니다. `no rear belt or SBR query …`이면 뒷좌석 조회가 없고, 그 줄의 `other belt-like`가 NX4의 벨트 이름입니다. `service side`가 `no (…)`인 줄만 있으면 HSCAN 서비스는 앱 프로세스가 아닌 것입니다(위 "한계").
  - **조회 줄:** 정차 중 좌·중·우 버클을 하나씩 채우고 풀며 값이 바뀌는지 봅니다. 부른 프로세스 이름도 봅니다.
  - **경고음과 맞춰 보기:** 경고음이 난 시각을 적어 두고 조회 줄의 시각과 견줍니다.
  - **`micom-dumpsys.txt`(선택지 A):** 네 서비스가 모두 덤프되는지(`서비스가 없음`이면 이름이 다른 것), `ASSISTANCE_WARNINGVOLUME`과 벨트·좌석 이름의 줄이 있는지 봅니다. 경고 음량을 바꾸고 다시 모아 바뀐 줄을 찾습니다. `10초 안에 끝나지 않아`가 있으면 그 서비스의 덤프가 멈춘 것이니 #126에 적습니다. 같은 부팅에 다시 모으면 그 서비스는 `건너뜀`으로 나오고, 재부팅 뒤에 다시 덤프됩니다. 처음 모은 것은 올리기 전에 남은 숫자 값 중 식별자 꼴(9자리 이하라도 일련번호처럼 보이는 것)이 없는지 살펴봅니다. `긴 숫자 값 L줄은 뺌`이 벨트·경고 줄을 가리는 것 같으면 #126에 적습니다.
  - **`framework/`(선택지 B):** `found.txt`에 `com.hkmc.ext.hcan.odex`와 `INavigationClusterListener$Stub`가 든 odex가 있는지 봅니다(`no-grep.txt`이면 busybox `grep`이 없는 것). PC에서 풀어 `ITM_HSCANService`의 메서드 전체와 `INavigationClusterListener$Stub`의 `TRANSACTION_*`를 적습니다. `framework-ls.txt`에서 고른 odex의 크기를 봅니다. 사본은 USB로 옮기기 전에 내비의 `/data`(진단 작업 폴더)를 잠시 거치므로, 크면 odex만 USB로 바로 복사할지 #126에서 정합니다(PR #129 리뷰 10).
  - 결과는 #126에 적습니다. 앱 줄이 있는데 조회 줄이 하나도 없으면 HSCAN으로 묻는 쪽이 없다는 뜻이고, 계기판은 CAN으로 받는 것으로 봅니다. 앱 줄이 하나도 없으면 훅이 걸리지 않은 것이니 이렇게 판단하지 않습니다.
- **카플레이 채널 넘기기가 실패할 때 다시 불러 길안내가 돌아오는지**([#131](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/131), 위 "[카플레이 채널 넘기기 다시 부르기](#카플레이-채널-넘기기-다시-부르기-hooks-131)"). 결과는 #131에 적습니다. 실패는 드물어 일부러 만들 수 없으므로, 카플레이가 붙은 뒤 어느 순간부터 길안내·Now Playing이 세션 끝까지 오지 않은 때(#131 기록은 부팅 직후 무선 카플레이가 붙은 뒤 블루투스가 끊긴 때)의 USB 진단 `logs/hmgapi-log.log`로 봅니다. 넘기기는 블루투스가 끊길 때만이 아니라 카플레이 채널로 iAP2가 처음 들어올 때(기본)도 일어나므로 블루투스가 끊기지 않은 세션도 봅니다.
  - iAP2 서버가 뜰 때 `iAP2 server (NX4 KOR, #131): calls receive_connect(5) again if it throws …` 한 줄이 있는지(없으면 훅이 걸리지 않음).
  - 넘기기가 실패하면 `receive_connect(5) threw …: calling it again in 300 ms (#1 of 3)` 다음 `receive_connect(5) again #1 went through …`이 남고, 이어서 `iAP2 connected comp=5`·`connect success comp=5`가 나오는지. 그 뒤 계기판에 길안내가 다시 나오는지(공식 모드의 `RgWatch`가 1초 뒤 다시 요청).
  - `again #n threw`가 이어지거나 `giving up`이 남는지(그러면 다시 부르기로는 경합을 피하지 못한 것이라 DiPO 쪽 안을 따로 봄).
  - 정상 넘기기와 공식 다시 붙이기(`re-attach #n`)에는 이 모드의 줄이 남지 않는지.
- **카플레이 그림이 멈출 때 키 프레임 요청으로 돌아오는지**([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122), 위 "[카플레이 그림 멈춤 복구](#카플레이-그림-멈춤-복구-hooks-122)"). 세 지점은 이 차에서 걸어 본 적이 없습니다. 재부팅 뒤 USB 진단의 `logs/hmgapi-log.log`에서 `CarPlay picture (NX4 KOR, #122)` 줄을 봅니다. 결과는 #122에 적습니다.
  - DiPO가 뜰 때 시작 줄 `asks the iPhone for a key frame …`이 한 줄 있는지. 없고 `asking for a key frame didn't start` 오류 줄이 있으면 세 지점 중 하나를 찾지 못했거나 HMG-API가 훅을 거절한 것입니다(그 오류 줄의 까닭을 #122에 적음).
  - 무선 카플레이를 오래 쓰는 주행 뒤 `decode_failure(…) called`·`screen_timeout called` 줄이 있는지, 있다면 몇 번이고 어느 종류인지(줄 끝의 횟수). 하나도 없으면 그 주행에 멈춤이 없었거나 이 차의 라이브러리가 알리지 않는 것입니다.
  - `key frame asked …, forceKeyFrame() returned …`의 돌려준 값과, 그때 그림이 바로 돌아왔는지(그림이 멈췄던 시각을 적어 두고 줄의 시각과 견줌). `threw`이면 그 예외를 #122에 적습니다.
  - #122의 "카플레이 버튼을 누르면 검은 화면 뒤 메뉴로 돌아옴"이 다시 나면, 그 시각에 이 줄이 있는지(있으면 그림 쪽, 없고 세션이 끊긴 줄만 있으면 무선 다시 붙이기 쪽).
  - `decode_failure(0, reset)` 줄이 10줄을 금방 채우는지(종류 0이 얼마나 자주 오는지). 자주 오면 훅 디스패치 비용을 다시 봅니다.
- **DSP OTA 뒤 재부팅하지 않고 끝내도 되는지.** OTA 화면이 이상하게 남으면 관리 앱의 [지금 재부팅]이나 RESET을 쓰세요. 2026-11-25에 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **관리 앱의 버튼을 서비스 `req`가 받는지**([#82](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/82), 위 "관리 앱"의 "열 때의 부하"). [지금 재부팅]을 누르면 몇 초 안에 재부팅되는지(`/data/nx4-kor/logs/ap.log`에 "관리 앱에서 재부팅 요청"), [동글 켜기]가 예전처럼 1~2분 뒤 결과를 보이는지, `hmgapid service-log nx4-kor req`에 오류가 없는지 봅니다. 화면을 연 뒤 상태 파일의 `feat_src`가 `app`이고(관리 앱이 넘긴 순정 기능 목록을 씀) 판정·"순정 핫스팟 기능" 칸이 예전과 같은지, 화면을 닫은 뒤 `ps`에 `status.sh`가 남지 않는지(설치 중이면 `--wait` 하나는 남음)도 봅니다. 결과는 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)에 적습니다.
- **DSP OTA 화면 위로 관리 앱이 열리는지**(`am start`). 안 열리면 재부팅 뒤 같은 USB로 Update OTA를 다시 누릅니다. 2026-11-25에 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **HMG-API 설치기가 NX4의 `app_process`를 아는지.**
  - 하이브리드(NX4HEV) 260902는 확인했습니다. 2026-11-21에 `FORCE` 없이 설치됐고(`stock (Kia EV6 US 260507)`, md5 `33f79811…`, [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)), rc.10 `stock.txt`에도 같은 md5가 있습니다.
  - **가솔린·디젤 NX4(`NX4.KOR…260902`)는 아직 확인하지 않았습니다.** HMG-API rc.10 `stock.txt`는 HMC KOR 260902를 확인하지 않은 이미지로 적습니다. rc.10부터 `HMGAPI/FORCE`가 없어 모르는 판은 늘 거절합니다. 그런 차에서 `isn't a known stock build`가 나오면 그 줄로 HMG-API 이슈를 열어 판을 더해야 합니다. USB `HMGAPI/install.log`의 `app_process: stock (…)` 줄로 봅니다.
- **NEMESIS가 깔린 차에서 USB 설치가 실제로 멈추는지**([#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75), 2.1.2부터). Update OTA를 누르면 토스트 "NEMESIS가 깔린 차에는 NX4 KOR를 설치하지 않습니다…"로 멈추고, 아무것도 바뀌지 않는지(HMG-API 설치·업데이트 없음, 진행 기록 없음) 봅니다. USB의 `NX4/install.log`에 `…/system/xbin/nemesis 있음: 설치하지 않음`이 남아야 합니다. DSP OTA 프로세스가 `/system/xbin/nemesis`를 보지 못하면 조용히 지나가 예전처럼 설치합니다. 테스트 차는 NEMESIS가 없어, NEMESIS 차를 가진 사용자의 기록으로 확인합니다.
- **Korea Projection이 설치된 차에서 USB 설치가 실제로 멈추는지**([#13](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/13)). Update OTA를 누르면 토스트 "NEMESIS에 Korea Projection이 설치되어 있어 설치하지 않았습니다…"로 멈추고, 아무것도 바뀌지 않는지(HMG-API 설치·업데이트 없음, 진행 기록 없음) 봅니다. USB의 `NX4/install.log`에 `원본 Korea Projection 패키지가 있음(…)`이 남아야 합니다. 설치기가 그 폴더를 보지 못하면(경로가 다르거나 DSP OTA 프로세스에서 접근이 막힘) 조용히 지나가 예전처럼 설치합니다.
- **NEMESIS에서 Korea Projection을 지우고 재부팅하면 `/data/nemesis/apps/korea.projection` 폴더가 없어지는지**([#13](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/13)). 지운 직후(재부팅 전)에도 없어지는지 함께 봅니다. USB 설치기는 그 폴더만 보고 멈추므로, 재부팅한 뒤에도 폴더가 남으면 계속 "NEMESIS에 Korea Projection이 설치되어 있어…"로 멈춥니다.
- **Wi-Fi 부품이 없는 차에서 관리 앱이 "부품 없음"을 보이고 HMG-API의 다시 시도가 멈추는지**(2026-11-23 NX4HEV 260902, 2.0.4-beta.1에서 순정 핫스팟 기능을 켜도 칩이 올라오지 않음, #38. 다시 시도 멈추기는 2.1.2-beta.4부터).
  - 재부팅 뒤 USB 진단 기록 `logs/service/nochip.log`에 "Wi-Fi 칩 없음(순정 드라이버가 이번 부팅에 칩 켜기를 포기함): HMG-API의 프로젝션 AP 다시 시도를 이번 부팅에 멈춤"이 남고, `logs/nx4-kor-nochip.txt`가 그 부팅 id인지. 상태 파일은 `nochip=yes`, `nochip_mark=yes`
  - 관리 앱 판정이 부팅 직후부터 `nowifipart`(노랑, "Wi-Fi 부품이 없는 것으로 보여…")인지(5분 동안 "켜는 중"이 나오지 않아야 함). 표의 "Wi-Fi 칩"이 "안 보임", "순정 핫스팟 기능"이 "예"인지
  - 다시 시도가 멈췄는지는 기록으로 직접 볼 수 없습니다. rc.10 지기는 `projection AP: not up yet, trying again (…)`을 부팅마다 처음 실패할 때 한 줄만 남기고 그 뒤 시도는 남기지 않습니다(고치기 전에도 한 줄, PR #86 리뷰 2). 그래서 `nochip.log`의 줄과 `nochip_mark=yes`, adb가 있으면 `/data/hmgapi/wifi/ap.boot`가 그 부팅 id인지로 봅니다(지기는 그 파일이 이번 부팅 것이면 시도하지 않음). 상태 파일의 `ap_boot`·`ap_fail`은 이때 `no`입니다
  - 차를 1분 넘게 껐다가 QuickBoot로 다시 켰을 때 `hmgapi-wifi.log`에 `back from a suspend`, `nochip.log`에 "HMG-API가 ap.boot를 지움(QuickBoot에서 깨어남): 다시 씀"이 한 줄씩 남는지
  - 유선 카플레이·안드로이드 오토와 계기판 길안내(공식 모드)가 그대로인지
  - 2026-11-25 2.1.0-beta.3과 11-26 2.1.2-beta.3에서는 부팅 뒤 5분 동안 `apwait`였다가 `nowifipart`로 바뀌었습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23), 11-26 진단 기록 `launch.log`). 결과와 유선 연결·계기판 길안내는 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64), 동글로 무선을 보는 일은 [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)에 적습니다.
- **함께 넣은 busybox가 NX4에서 도는지.** NX4 내비에 `/system/bin/busybox`가 없으면 관리 앱이 부르는 스크립트는 모드의 `bin/busybox`(`/data/hmgapi/mods/nx4-kor/bin/busybox`)만 쓸 수 있습니다. 관리 앱이 "이 내비에서는 동작하지 않습니다(busybox를 실행하지 못함)"를 보이지 않아야 합니다. 2026-11-25 진단 기록 `info.txt`가 `system_busybox: no`, `md5_busybox: /data/hmgapi/mods/nx4-kor/bin/busybox`였고(내비에 busybox가 없어 모드의 것을 씀), 관리 앱이 이 문구 없이 판정을 보여 확인한 것으로 봅니다.
- **HMG-API가 없는 차에서 릴리스 USB 하나로 설치되는지.** 첫 Update OTA에서 NX4 KOR 설치기가 스틱의 HMG-API 설치기(`NX4/hmgapi/troubleShooter`)로 넘겨 HMG-API가 설치되고 재부팅되는지, 두 번째 Update OTA에서 NX4 KOR가 설치되는지(USB의 `HMGAPI/install.log`, `NX4/install.log`). 2026-11-21에 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **HMG-API가 이 모드의 최소 판(1.1.0, 2.1.1~2.1.2는 rc.10, 2.1.0은 rc.8)보다 낮은 차에서 HMG-API를 먼저 올리는지.** 첫 Update OTA가 따로 설치한 무선 모드(`wireless-carplay-aa`)를 지우지 않고 HMG-API 설치기의 업데이트 갈래로 HMG-API를 올린 뒤 재부팅하는지, 두 번째에 NX4 KOR가 설치되는지. HMG-API 설치기를 `/storage/upgrade`가 아니라 스틱의 `NX4/hmgapi`에서 `exec`로 돌리는 길은 차에서 처음 돕니다. NEMESIS로 설치한 HMG-API라면 NEMESIS 목록의 판도 함께 봅니다. 2026-11-25 rc.7에서 rc.8로 올리고 재부팅한 뒤 두 번째에 설치되는 것을 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
  - 2.1.1: 2.1.0을 쓰던 차(rc.8)가 rc.10으로 올라가는지. rc.10은 HMG-API도 차에서 아직 확인하지 않은 판입니다(HMG-API 1.1.0-rc.10 릴리스 노트). 올린 뒤 관리 앱의 HMG-API 칸이 `1.1.0-rc.10`이고 훅이 켜지는지 봅니다.
  - NEMESIS 1.17 차라면 올린 뒤 재부팅을 두 번 해도 Android가 뜨는지, `/data/hmgapi/install.log`에 `app_process.real`이 적히는지도 봅니다(HMG-API 1.1.0-rc.10 릴리스 노트 "What to test").
- **USB 설치기가 HMG-API가 준비될 때까지 기다리는지**(PR #61). HMG-API를 올린 재부팅이 끝나자마자 바로 Update OTA를 누르면 "HMG-API가 준비되기를 기다리는 중" 토스트가 뜨고, 준비되면 이어서 설치하는지(최대 약 5분, USB `NX4/install.log`). 2026-11-25에는 재부팅 약 3분 뒤에 눌러 HMG-API가 이미 준비돼 있었고, 기다리는 갈래는 아직 보지 못했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)). 결과는 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)에 적습니다.
- **USB Wi-Fi 동글(2.2.0, [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)·[#80](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/80)).** 동글을 꽂은 채 시동을 켠 뒤 USB 진단 기록으로 봅니다. 결과는 #48에 적습니다.
  - `logs/service/dongle.log`에 "…드라이버를 /system/wifi/bcmdhd.ko에 걺(부팅 뒤 N초)"가 동글이 보인 뒤(약 12초) 남는지, `nx4-kor-dongle.txt`가 그 부팅 id인지
  - `system_server`가 그 파일을 보는지: dmesg에 우리 드라이버의 줄(`rtl88x2bu`·`rtl8851bu`·`nx4-hal`)과 `wlan0`이 생기고, `bcmdhd: unknown parameter 'clm_path' ignored` 말고 `Unknown symbol`이 없는지
  - HAL이 우리 `.ko`를 받는지(`mac_address_read`가 없어도), HMG-API `wifi.log`에 `projection AP: up in mode 2`가 남는지, 5GHz 149번 채널인지
  - 순정이 포트 전원을 껐다 켠 뒤(꽂은 채 부팅 약 40초): `dongle.log`의 "동글이 다시 붙음(… 장치 번호 a → b)"과 그 뒤 줄. b가 빈 값이 아닌지, 그 사이 "동글이 빠짐: 끝냄"이 없는지([#149](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/149)). AP가 스스로 다시 서면 "AP 떠 있음", 아니면 "AP를 껐다 켬"과 그 결과(지기가 아직 띄우지 못했어도 껐다 켬, #107). 폰의 무선 카플레이가 다시 붙는지와 걸린 시간
    - 그 사이의 갈래 줄: "우리 드라이버가 아직 올라오지 않음: wlan0을 기다리지 않음"이면 "AP를 껐다 켬"이 기다림 없이 곧바로 이어지고 AP가 선 때(부팅 뒤 초)가 12-03 기록(약 68초)보다 약 20초 앞서는지. "우리 드라이버가 올라 있음: wlan0을 기다림"이면 그 뒤 `wlan0`이 생겼는지(생겼다면 기다림이 쓸모 있는 경우, 안 생겼다면 "wlan0이 생기지 않음"과 껐다 켬)
  - 동글을 꽂은 채 시동을 켰을 때 [동글 켜기] 없이 무선 카플레이가 붙는지(#107 증상 1). 새 부팅인지 QuickBoot에서 깨어난 것인지(`dongle/kernel.txt`의 `boot_id`, `dongle.log`에 그 부팅의 줄이 있는지, HMG-API `wifi.log`의 `back from a suspend`)
  - 부팅 뒤 동글을 뺐다 다시 꽂았을 때 버튼 없이 다시 붙는지(#107 증상 2): `dongle.log`의 "동글 …가 새로 붙음(…): 켬", "[다시 붙음] 켜기 시작"과 그 뒤 줄. 유선 카플레이로 폰을 꽂았다 뺀 뒤 동글을 다시 꽂아도 같은지
  - RTL8831BU 분리 경고([#117](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/117), `drivers/README.md` "RTL8831BU 분리 경고 (#117)"): 동글 뽑기·다시 꽂기, 순정의 포트 전원 끄고 켜기, 꽂은 채 모듈 내리기에서 `dongle/dmesg-usb-wifi.txt`에 `rtw_phl_wifi_role_free`의 `WARNING`과 `hal_bcn_deinit`의 `dump_stack`이 다시 나는지, `rtl8831bu: role-stop` 줄. 뽑았을 때는 `stage=skipped phl=-1 usb=0`이 한 줄 남고 경고·스택이 없어야 합니다. 모듈 내리기에서 경고가 나면 그 줄의 `stage`·`phl`·`unloading`을 적습니다. 그 뒤 AP와 무선 카플레이가 돌아오는지. 결과는 #117에 적습니다
  - `dongle.log`에 "먼저 올라 있던 bcmdhd(stock)를 내림(부팅 뒤 N초)"이 순정이 포기한 뒤(약 18초) 남고, 그 뒤 HAL이 우리 드라이버를 올리는지(순정 HAL이 실패한 뒤 스스로 내렸으면 "이미 내려감")
  - 동글 없이 시동을 켰을 때(아무것도 걸지 않고 지켜보기만), 칩이 있는 차에서 아무것도 하지 않는지(지켜보지도 않음)
  - 동글이 빠졌을 때 관리 앱: 동글로 AP를 띄운 뒤 동글을 빼고 화면을 열었을 때, 그리고 동글 대신 진단 USB를 꽂은 채 시동을 켰을 때 판정이 `donglegone`("USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요).")이고 `nowifipart`("부품 없음")가 아닌지, 왼쪽 칸 무선 Wi-Fi "동글 빠짐", 표의 USB Wi-Fi 동글 "안 꽂힘". 진단 기록의 `nx4-kor-status.txt`에 `dongle_used=yes`가 있는지. 다시 꽂으면 판정이 바뀌는지(2026-12-03 차는 두 경우 모두 `nowifipart`였음)
  - 관리 앱 [동글 켜기]: 부팅 뒤 동글을 꽂고 눌렀을 때 안내가 "동글(…)을 켰습니다"인지, 그 뒤 판정 띠가 `dongleoff`에서 바뀌고 안내가 버튼 위에 남는지(리뷰 6), 그동안 `ap.log`의 줄(순정 내리기, 포트 끄고 켜기 기다림, AP 껐다 켜기)과 진단 기록의 `dongle-before.txt`·`dongle-after.txt`. 가드 없이 꽂아도 동글이 먹통이 되지 않는지(#60 차 확인 4)
  - USB `UNINSTALL`로 지운 뒤 재부팅 전에 `/system/wifi/bcmdhd.ko`가 순정으로 돌아왔는지(`system_server` 쪽 `/proc/<pid>/mountinfo`에 그 줄이 없는지)
- **칩이 있는 차(또는 동글 뒤)에서 HMG-API 프로젝션 AP를 관리 앱이 바르게 읽는지.**
  - 부팅 뒤 `wifi.log`에 `projection AP: up in mode 2 (requested by wireless-carplay-aa)`(또는 `already up`)가 남고, 관리 앱 판정이 `ready`, 표의 "무선 연결용 Wi-Fi"가 "켜짐"인지. 이 판정은 netd가 띄운 `hostapd` 설정의 `ssid=`가 softap.conf의 카플레이 SSID(S2)인지로 합니다(`svc/lib.sh` `ap_ssid`). 순정 일반 핫스팟 SSID(S1)면 `aphotspot`입니다.
  - 폰을 무선으로 붙이면 `connected`와 "카플레이 N대 연결됨"이 나오는지(로컬 포트 7000, Wi-Fi 쪽 주소)
  - 순정 무선 카플레이가 있는 트림에서도 같은지
  - 이 갈래들은 `tests/mod-test.sh`가 가짜 `ps`·`/proc`·softap.conf로 봅니다. 실제 `hostapd`의 부모·설정 경로·SSID가 그 꼴인지는 차에서만 확인됩니다.
- **HMG-API 부팅 보호의 기록이 rc.8 소스와 같은 꼴인지**([#18](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/18)). adb로 `dmesg`의 zygote 줄이 `hmgapi-hook: zygote, hooks on, start N (this boot M)`인지, `/data/hmgapi/hook/boot`가 `<boot_id> <횟수>`인지 봅니다. 관리 앱을 열 무렵 그 줄이 `dmesg`에 남아 있는지도 봅니다(없으면 관리 앱은 `hook/starts`·`hook/boot`로 판정합니다).
- **부팅 보호 때 관리 앱 "자세히" 표의 훅 줄(HMG-API 훅, 공식 무선 모드의 훅)이 무엇으로 보이는지.** 판정은 "훅 꺼짐(부팅 보호)"이지만, `status.sh`(`hmg_hooks_load`)는 이 줄들을 HMG-API 기록의 마지막 `hook map: …, hooks on|off`·`mods: loaded …` 줄에서 읽습니다. 부팅 보호로 꺼진 시작에는 이 줄을 쓰는 훅 런타임이 올라오지 않아 앞 시작의 "켜짐"이 남을 것으로 봅니다(rc.8 소스로 추론, `tests/emu/scen.sh` `bootguard`도 그렇게 넣음). 상태 파일의 `hooks`·`wm_hooks`·`kor_hooks`(함께 `ap`·`ap_boot`)를 적고, 엇갈림을 고칠지는 그 뒤에 정합니다. (HMG-API 훅이 꺼졌다는 `hook map:` 줄이 이번 부팅에 남으면 `wm_hooks`·`kor_hooks`는 빈 값이 되고 "한국 카플레이 길안내" 칸은 "안 돎"입니다. 부팅 보호는 그 줄도 남기지 않는 것으로 봐서 이 경우에 들지 않습니다, PR #83 리뷰 3)
- **HMG-API rc.8에서 이 모드의 `launch` 서비스가 도는지.** rc.5부터 `hmgapid`는 모드 서비스를 실효 그룹 2950(`MOD_GID`)과 `ANDROID_DNS_MODE=local`로 돌립니다. 관리 앱을 열면 상태 파일이 새로 쓰이고(화면 아래 "확인 …" 시각이 바뀜), [지금 재부팅]이 받아지면 확인한 것으로 봅니다. 2026-11-25에 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
- **한국 카플레이 길안내가 도는지**([#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67), 위 "[한국 카플레이 길안내](#한국-카플레이-길안내-hooks-67)"). 결과는 #67에 적습니다. 확인할 때는 HMG-API 앱의 NX4 KOR 설정에서 `kor_tbt_log`를 켜고 다시 시작합니다(2.1.2-beta.2부터 기본 끔, #77. 곧 회전 판단과 보낸 값의 `CarPlay diag: …` 줄, HUD 목록 줄은 켜야 남음).
  - HMG-API 기록(Everything)에 `nx4-kor`의 `CarPlay (NX4 KOR): Iap2SvcInit(NX4KOR_RG, 0x1000) = true`, 길안내를 시작하면 `route guidance reaches this listener`가 남는지(리스너 둘이 함께 받는지). 공식 모드의 `CarPlay: hud list type …` 줄도 함께 늘어나는지
  - 2026-11-25 19:35처럼 공식 모드만으로 멈추던 곳에서 계기판이 0 m에 멈추지 않는지. 멈추면 그때의 `CarPlay: maneuver type … side … junction … exit …` 줄(이 모드의 기록)을 적습니다
  - 길안내 중 `guidance on: the official mod's cluster calls get ours`, 끝나면 `guidance off` 줄이 나오는지. 카플레이를 끊거나 길안내를 끝낸 뒤 2초쯤 안에 계기판의 화살표가 지워지는지
  - 길안내 앱을 바꾸거나(애플 지도 ↔ 네이버 지도) 애플 지도로 갈 때 계기판이 비었다 돌아오는 깜빡임이 없는지(남의 멈춤 2초 미루기)
  - `giving way until it hears again` 줄이 나오는지(나오면 이 모드의 리스너만 끊긴 것: 그 앞뒤 기록을 #67에)
  - 길안내를 시작하거나 앱을 바꾼 직후 계기판에 공식 모드의 그림(곧 회전 큰 그림 대신 작은 화살표 등)이 잠깐 나왔다 바뀌지 않는지(2.1.2-beta.4, 위 "공식 호출 잠깐 붙잡기"). `kor_tbt_log`를 켜면 `… from the official mod held N ms, carries ours`(붙잡아 우리 값을 실음)·`…, passed as it was`(기다렸지만 공식 값 그대로) 줄로 붙잡은 결과가 보입니다. `passed as it was`가 시작 때 자주 나오면 그 N과 앞뒤 기록을 #67에 적습니다(250·50ms가 짧은지 봄). 그래도 공식 그림이 몇 초씩 나오면 그때 `maneuver N unknown … asked again`·`giving way` 줄이 있는지 함께 #67에 적습니다
  - 차선 정보를 보내는 앱(애플 지도, TMAP, 네이버 지도, 카카오내비)으로 차선 안내가 나오는 교차로에서 차선 그림이 나오는지(#90 뒤로. 그 전에는 순정 iAP2 서버가 차선 안내를 버림)
  - 일반 도로 곧 회전 거리 600 m(2.1.2-beta.4부터, 그 전은 350 m). `kor_tbt_log`를 켜면 `CarPlay diag: … d 600 -> near (in-d)`로 보입니다.
    - 떨어진 회전: 회전 약 600 m 전부터 큰 도로 그림과 거리 막대가 나오고, 막대가 60 m마다 한 칸씩 끝까지 자연스럽게 줄어드는지. 나갈 때는 650 m를 넘어야 먼 회전으로 돌아갑니다
    - **새로 생기는 동작:** 앞 회전을 지나자마자 다음 회전이 350~600 m 앞이면, 이제 바로 큰 그림(막대 90)으로 시작합니다(그 전에는 350 m까지 먼 회전 칸). 자연스러운지 봅니다
    - **전부터 있던 동작이 600 m까지 넓어짐:** 네이버 지도에서 두 곧 회전 사이에 미루기(`put-off`, 새 회전의 첫 거리를 앞 회전 값으로 보고 한 번 미룸)로 먼 회전 칸이 약 1초 끼는 일이, 전에는 다음 회전이 350 m 안일 때만이었고 이제 600 m 안이면 생깁니다. 자주 보이면 `CarPlay diag: … -> far (put-off)` 줄을 #67에 적습니다
    - 가까운 두 회전이 이어질 때 그림이 번갈아 바뀌지 않는지(위 네이버 지도의 약 1초 먼 회전 칸 말고)
    - 600 m 확인 결과(2.1.2-beta.5, 2026-11-27, #64): 600 m에서 바로 큰 그림, 앞 회전 직후에도 바로 큰 그림. 막대는 로그에서 60 m마다 한 칸씩 줄었지만 계기판 게이지는 늘 비어 있었습니다(아래 "곧 회전 게이지", #96). 회전이 바뀔 때 잠깐 깜빡임이 보여 아래 "먼 회전도 큰 그림"으로 이어졌습니다
  - **곧 회전 게이지**(#96, 위 "곧 회전 게이지"). 결과는 #96에 적습니다.
    - 곧 회전 큰 그림 옆 거리 게이지가 거리에 따라 차고 줄어드는지(600 m에서 가득, 60 m마다 한 칸). 먼 회전 큰 그림(#89)에서는 가득 찬 채인지
    - 길안내 중 단속 카메라·제한속도 표시가 그대로인지
    - 단속 카메라를 지나 경고가 사라진 뒤, 곧 회전 막대가 바뀔 때 그 카메라 경고·제한속도가 다시 뜨지 않는지(다시 보내기는 순정이 마지막으로 보낸 단속 정보 프레임을 막대만 바꿔 보냄, PR #98 리뷰 6)
    - 내비를 켠 직후 단속 카메라가 없는 길에서 카플레이 안내를 시작해도 게이지가 차는지. 순정 단속 정보 프레임을 한 번도 못 봤으면 보내지 않으므로, 비어 있으면 `first phone turn bar heard (…), stock trap frame seen: no` 줄이 있는지 봅니다(PR #98 리뷰 4)
    - 카플레이를 끊거나 안내를 끝내면 순정 막대로 돌아오는지. HMG-API 앱에서 NX4 KOR를 끄거나 `giving way` 줄이 나올 때도 돌아오는지
    - HMG-API 앱 Logs 탭에 `navigation (NX4 KOR): phone turn bar goes into the stock trap frame (N hooks)`가 나오는지(N이 0이면 이 차에 그 메서드가 없음)
  - **먼 회전도 큰 그림**(`kor_tbt_far_big` 켬, [#89](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/89)). 결과는 #89에 적습니다. 위 600 m 항목의 "먼 회전"·"먼 회전 칸"은 이 설정을 끈 때의 일입니다.
    - 600 m(고속도로 출구 1,050 m)보다 먼 회전에 네모 칸 아이콘 대신 큰 도로 그림이 나오는지. 그 그림에서 거리가 km 단위("2.4 km")로 맞게 보이는지. 진단 줄은 `-> near (far-big)`입니다
    - 막대가 가득 찬 채로 있다가 600 m부터 한 칸씩 줄어드는지
    - 회전이 바뀔 때 네모 칸 아이콘이 잠깐 끼던 깜빡임이 없어졌는지(`-> held (put-off)`, `-> near (stale-dist)` 줄). 그 순간 HUD 화살표가 약 1초 앞 회전으로 남는 것이 거슬리지 않는지
    - 먼 직진·길 따라가기(고속도로의 긴 구간 등)도 큰 직진 그림이 되는데, 그것이 자연스러운지
    - 먼 회전에서도 계기판에 회전 뒤 도로 이름이 나오는지, 맞는 이름인지
    - 회전교차로(32)·지하차도(46)·고가(44) 그림이 먼 거리에서도 맞게 나오는지
    - 목적지·경유지에서는 아이콘 그대로인지
    - TMAP이 회전 없음(종류 0)에 각도를 실어 보내는 회전(`CarPlay: maneuver type 0 … exit N`, N이 0이 아님)에서 아이콘 칸 대신 그 방향의 큰 그림과 줄어드는 막대가 나오는지(#136). 진단 줄은 `-> near (in-d)`·`(far-big)`이고, 각도가 없는 종류 0은 전처럼 `-> far (type)`입니다. 결과는 #136에 적습니다
    - 설정을 끄고 다시 시작하면 예전처럼 먼 회전 칸이 나오는지
  - KP 2.4.10에서 더해진 곧 회전 그림(2.1.2-beta.2부터): 회전교차로 앞에서 순정 회전교차로 큰 그림(32)이, 지하차도로 들어가는 회전에서 지하차도 그림(46)이, 왼쪽으로 올라가는 고가에서 고가 그림(44)이 나오는지. 각도를 주지 않는 앱(애플 지도·네이버 지도)에서 고속도로 진입로가 직진 대신 오른쪽 갈림 모양으로 나오는지. 다르게 나오면 그때의 `CarPlay: maneuver type …`·`CarPlay: near layout display …` 줄을 #67에 적습니다. 아래는 바뀌지 않는 것이 맞습니다:
    - 회전교차로에 들어갈 때(종류 6)나 폰이 출구 각도를 주지 않을 때: 출구 아이콘 그대로
    - 왼쪽 진입 램프: 오른쪽 갈림 모양(폰이 램프 쪽을 주지 않음)
    - 시설 이름에 "방면·옆길·측도·사거리·교차로·입구·앞" 같은 낱말이 붙었을 때(예: "해찬나래지하차도 방면")와 오른쪽 고가: 보통 회전 그림
  - HMG-API 앱에서 `kor_tbt`를 끄고 다시 시작하면 공식 모드 그대로 돌아가는지(`Korean turn-by-turn off` 줄). HMG-API 앱의 Mods에서 NX4 KOR를 재시작 없이 끄면 길안내 중 계기판이 공식 모드 것으로 바뀌고 두 값이 번갈아 나오지 않는지(`mod turned off` 줄). 다시 켜면 `mod turned on again: route guidance asked again` 뒤 한국 길안내로 돌아오는지(HUD가 1초 안팎 비는 것은 알려진 일)
  - 안드로이드 오토 계기판 길안내가 그대로인지(공식 모드가 함)
- **다른 차에서 본 값으로 정한 길안내 값이 이 차에서도 맞는지**([#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146), 위 "아이콘·HUD 목록·다시 보내기·차선 그림을 새로 씀"). 결과는 #146에 적습니다. `kor_tbt_log`를 켜고, 맞지 않으면 그때의 `CarPlay diag: …`·`CarPlay: hud list …` 줄과 계기판·HUD 사진을 함께 적습니다.
  1. 차선 그림 번호와 칸 순서(`LaneArrows.COMBOS` 26가지): 여러 방향 차선(직진 + 우회전, 좌회전 + 직진 + 우회전, 유턴 + 좌회전 등)이 폰 화면과 같은 모양·순서로 나오는지
  2. 한 방향 차선 그림 1~8(직진, 약간·보통·급 우회전, 유턴, 급·보통·약간 좌회전)이 맞는 방향인지
  3. 칸 색 2비트(00 안 그림, 01 흰색, 10 파란색, 11 회색): 갈 차선이 파란색(또는 흰색), 경로 밖 화살표와 갈 수 없는 차선이 회색인지
  4. 화살표 없음 8(`TurnArrow.NONE`): 출발 등 화살표가 없는 안내에서 계기판이 빈 칸인지(다른 그림이 나오지 않는지)
  5. HUD 빈 목록 {0xF2, 0}: 화살표가 없는 안내로 바뀔 때 HUD의 앞 화살표가 지워지는지
  6. HUD 목록 2초 다시 보내기(`HudList.RESEND_MS`): 같은 회전이 이어지는 동안 HUD 화살표가 깜빡이지 않는지
  7. HUD 작은 아이콘 66·68·69·71(약간·급 우회전, 급·약간 좌회전): 다가오는 회전 칸에 맞는 방향으로 나오는지
  8. `D_GENERAL`의 근거(다른 차의 순정 창 150~600 m): 이 차의 순정 내비로 길안내할 때 곧 회전 화면이 몇 m부터 열리는지(시내·고속도로)
- **관리 앱 결과 화면이 차 화면 맨 위 시스템 줄의 `<`(뒤로)로 닫히는지**(2026-11-27 앱 안 `<`를 뺌, PR #88). 앱 안 닫기가 없어 결과 화면을 닫는 길은 이것뿐입니다. 안 닫혀도 홈·지도 키로는 벗어날 수 있습니다. 결과는 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)에 적습니다.
- **관리 앱 모양이 차에서 맞게 보이는지**(#28 순정 5W 모양). 2026-11-25에 화면 크기·밀도(1920x720, 1.5)와 상태 줄이 앱 위를 덮지 않는 것을 확인했고, 나머지(순정 화면 비교, 확인 창 색, 주간·야간)는 확인하지 않기로 했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).
  - 화면 아래 정보 줄의 화면 크기와 밀도. 크기는 화면 폭에 맞춰 늘이고 줄이므로 1920 폭이 아니면 글자가 함께 커지거나 작아집니다.
  - 시스템 상태 줄(시각 등)이 앱 위를 덮는지. 덮으면 제목이 가려지니 제목 줄 높이를 고칩니다(#28 "정할 것" 4).
  - 순정 설정 화면과 나란히 보고 색·글자 크기·줄 높이가 맞는지. 다르면 `Ui.java` 값을 고칩니다.
  - 재부팅 확인 창(Holo)의 모양, 버튼을 누를 때의 색, 주간·야간 밝기에서 띠와 시안 글자가 잘 보이는지.
- **앱 메뉴 타일과 앱 아이콘이 맞게 보이는지**([#47](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/47)). 2026-11-25 앱 메뉴에 NX4 KOR 타일이 보이는 것은 확인했습니다([#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)). 아래 나머지를 보면 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64)에 적습니다.
  - 낮·밤 테마에서 NX4 KOR 타일이 순정 타일 사이에 어울리는지(크기, 위치, 그라데이션).
    - 크기가 순정과 다르면 화면 밀도도 함께 적습니다. HMG-API(rc.4 `HmgApi.icon()`)는 모드 그림을 밀도 보정 없이 99 px 그대로 쓰고, 순정 `hom_*_66`은 `drawable-hdpi` 자원이라 화면 밀도에 맞춰 바뀝니다. 그래서 밀도가 240이 아니면 크기가 다를 수 있습니다(코드를 읽고 추론).
  - HMG-API 앱에서 NX4 KOR를 껐을 때 타일이 회색(꺼짐) 그림으로 바뀌는지, 낮·밤 모두.
  - 설정 앱의 앱 목록에 NX4 KOR 앱 아이콘이 새 그림으로 보이는지.

확인하다 설치가 막히거나 관리 앱이 빨강·노랑이면 [`troubleshooting.md`](troubleshooting.md)를 봅니다.

정하지 않은 것은 [GitHub 이슈](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues?q=is%3Aissue+label%3A%22%EA%B2%B0%EC%A0%95+%ED%95%84%EC%9A%94%22)(라벨 `결정 필요`)에서 관리합니다. 차에서 확인한 결과는 그 항목을 맡은 이슈(무선·동글은 [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48), 그 밖은 [#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64))에 적습니다. 2.1.0의 첫 차 확인 기록은 [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)(닫음)에 있습니다.
