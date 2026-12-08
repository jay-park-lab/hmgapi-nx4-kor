# NX4 훅 맵

투싼 NX4 하이브리드 국내 내비(`NX4HEV.KOR.0000.V039.001.260902`)의 HMG-API 훅 맵(map)이 무엇으로 이뤄졌는지, 그중 어디에 훅을 걸 수 있는지 정리합니다. 새 훅을 걸 자리를 찾거나(예: [#127](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/127)) 다른 모드와 겹치는지 볼 때 씁니다.

- 기준: HMG-API 1.1.0 소스, 2026-11-30 진단 기록의 HMG-API Car Report(`verify-map` 393/393 통과), 공식 무선 모드 2.2.0과 이 모드(`mod/mod.json`)의 훅 선언입니다.
- 지점 id 목록은 [`tests/fixtures/nx4-map-points.txt`](../tests/fixtures/nx4-map-points.txt)에 있습니다.
- 아래 표의 `aQ`, `K` 같은 짧은 이름은 이 펌웨어의 난독화된 이름입니다. 펌웨어가 바뀌면 달라질 수 있으니 Car Report로 다시 맞춥니다.

## 구성

NX4 map은 HMG-API에 없습니다. HMG-API가 이 차의 파일로 만든 map(`engine map-car --write`, `state/local-map.json`의 `whole`)을 쓰고, 차에서 확인(`verify-map`)한 뒤 훅이 켜집니다([`docs/design.md`](design.md) "설치·업데이트·지우기", [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23)).

- HMG-API 1.1.0 카탈로그의 393점을 이 차에서 모두 찾았습니다(Car Report `map_car`: found 393, not_found 0, differs_from_map 0).
- 그중 13점은 카탈로그가 이름 없이 코드 모양(smali 패턴)으로만 찾는 지점이라, 다른 차 map에 적힌 코드 서명과 이름을 참고해 찾았습니다(`by_reference`, HMG-API `MapProbe`). 이름이 난독화된 클래스나 메서드입니다.

| 종류 | 수 | 훅 | 모드가 쓰는 법 |
|---|---|---|---|
| 클래스 | 102 | 걸 수 없음 | `Points.cls`로 클래스를 얻습니다. 메서드·생성자·필드 지점의 주인입니다 |
| 메서드 | 201 | 추상 메서드가 아니면 걸 수 있음 | 훅, `Points.method`, `Points.call` |
| 생성자 | 10 | 걸 수 있음 | 훅, `Points.ctor`, `Points.newInstance` |
| 필드 | 80 | 걸 수 없음 | `Points.field`, `Points.get`으로 읽거나 바꿉니다 |

영역별로는 framework 241, dipo 32, buttonsettings 31, gpm 28, iap2 19, panel 13, themesettings 8, homesetting 7, launcher 7, btsettings 5, settings 2입니다(지점 id의 첫 부분).

## 훅을 걸 수 있는 것

- **메서드와 생성자만 걸 수 있습니다.** HMG-API는 그 밖의 것과 추상 메서드를 거절합니다(`Bridge.hookMethod`: "only methods and constructors can be hooked", "abstract methods can't be hooked").
  - 그래서 AIDL 인터페이스(`ITM_HSCANService`, `IBCMService` 등)의 메서드 지점 54곳은 map에 있어도 훅을 걸 수 없습니다. 이 지점들은 `Points.call`로 부르는 데 씁니다.
  - 인터페이스가 돌려주는 값을 바꾸려면 구현 쪽에 걸어야 합니다. 서비스 프로세스의 구현 클래스, 그 `$Stub.onTransact`, 또는 부르는 쪽의 `$Stub$Proxy` 메서드입니다. 이 map에 `$Stub$Proxy` 메서드 지점은 `dipo.iap2_proxy.stop_route_guidance` 하나뿐이고, 나머지 자리는 map 밖이라 이름으로 걸어야 합니다.
- **모드는 `mod.json`의 `hooks.points`에 지점마다 모드를 적고, `ModContext.hook(<클래스로더>, "<지점 id>", ...)`으로 겁니다**(이 모드: `hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java`). 모드는 셋입니다(`HookPlan`).
  - `observe`: 인자와 결과를 읽기만 합니다.
  - `change`: 인자(원래 메서드 전)나 결과(뒤)를 바꿉니다.
  - `replace`: 원래 메서드를 건너뛸 수 있습니다(돌기 전에 결과를 정함).
- **NX4 map에는 `observe`로만 제한되는 지점이 없습니다.** 걸 수 있는 메서드·생성자에는 세 모드를 다 쓸 수 있습니다. HMG-API는 이 차에서만 찾아 HMG-API map의 빈자리를 메운 지점(`local-map.json`의 `points`)에 `observe`만 허락합니다(`CarMap.localOnly`, `HookPlan.pointProblem`). NX4 map은 통째로 차에서 만든 `whole`이라 그런 지점이 없습니다(Car Report `mapped_here` 0).
- **map 밖의 메서드는 이름으로 겁니다**(`Hooks.findAndHookMethod`). 이 모드는 `NavigationCluster.updateTBTTrapInfo`, `updateTBTTrapInfoNew`를 이렇게 겁니다([#96](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/96), `hooks/src/io/github/jayparklab/nx4kor/hook/TrapBar.java`). HSCAN을 쓰는 앱 프로세스마다 `ITM_HSCANService$Stub.onTransact`와 `$Stub$Proxy`의 뒷좌석 벨트·SBR 조회 메서드에 기록하는 훅을 이렇게 겁니다. 이 훅은 읽기만 하고, 관리 앱에서 뒷좌석 버클 테스트 값을 켰을 때만 `$Stub$Proxy`의 버클 3개 결과를 바꿉니다([#126](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/126)·[#127](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/127), `hooks/src/io/github/jayparklab/nx4kor/hook/RearBelt.java`, [`docs/design.md`](design.md) "뒷좌석 벨트 조회 기록").
  - `ITM_HSCANService`가 든 `com.hkmc.ext.hcan.jar`는 boot classpath 밖의 공유 라이브러리입니다. 그래서 zygote에서 `Points.cls(null, …)`로는 찾지 못하고, `appLoaded`에서 그 앱의 클래스로더(`Points.cls(app.classLoader, …)`)로 찾아야 합니다(PR #129 리뷰 1). map의 `framework` 지점 중 `automotive-service` 쪽(system_server 전용)도 boot classpath 밖입니다(HMG-API `MapCheck`). `HookPlan`이 보지 않으므로 다른 모드와 겹치는지는 직접 따져야 합니다.

## 한 메서드에 여러 훅이 걸릴 때

- **같은 메서드에서는 원래 메서드 앞(before)에서 `observe`·`change` 훅이 모두 `replace` 훅보다 먼저 돕니다**(`HookPlan` 머리 주석, `Bridge.hookMethod`, `MethodHook` priority: HMG-API와 `observe`·`change` 0, `replace` 1). `replace`가 다른 모드의 훅을 가리지 않게 하려는 규칙입니다.
  - 원래 메서드 뒤(after)는 거꾸로 돕니다: `replace` 훅이 먼저, `observe`·`change` 훅이 나중입니다(`Bridge.handleHookedMethod`). `replace`가 before에서 결과를 정해 원래 메서드를 건너뛰어도, 앞서 before가 돈 `observe`·`change` 훅의 after는 돌고 그 결과를 봅니다. 그래서 after에서 결과를 바꾸는 `change` 훅의 값이 마지막에 남습니다.
- 모드를 올리는 차례는 `requires`로 가리킨 모드가 먼저, 그 밖에는 id 차례입니다. **두 모드가 같은 지점에 `replace`를 걸면 뒤의 모드는 올라오지 않습니다**([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)). 이 판단은 `mod.json`의 선언으로 하므로, 두 모드가 다른 프로세스에서 걸어도 같습니다(`HookPlan`).
  - 이 모드가 공식 모드와 같은 길안내 지점 8곳에 `change`로 거는 까닭입니다. 두 훅은 다른 프로세스에 걸려 같은 호출에서 만나지 않습니다([`docs/design.md`](design.md) "한국 카플레이 길안내").
    - 공식 모드의 `replace`: 순정 내비 프로세스(`com.mnsoft.navi`)에서 폰이 길안내하는 동안 순정 내비의 계기판 호출을 건너뛰어, 순정 내비가 계기판에 끼어드는 것을 막습니다(공식 모드 `Wireless.navigation`).
    - 이 모드의 `change`: DiPO 프로세스(`com.daudio.app.dipo`)에서 공식 모드의 스레드가 부르는 계기판 호출의 인자를 이 모드의 값으로 바꿉니다. DiPO에서는 이 8곳에 공식 모드의 `replace`가 걸리지 않습니다(공식 모드는 `framework.navigation_cluster.*`를 순정 내비에서만 겁니다).
  - 공식 모드는 DiPO의 다른 지점 6곳(`dipo.iap2_listener.connected`·`disconnected`·`notify`, `dipo.carplay.disable_bluetooth`, `dipo.utils.is_support_wireless_carplay`, `dipo.bt.set_carplay_bt_address`)은 `replace`로 겁니다. 이 지점들도 이 모드는 `replace`로 걸 수 없습니다.

## 지금 걸린 지점

- **공식 무선 모드 2.2.0: 41곳**(`replace` 21, `change` 6, `observe` 14). 39곳은 메서드이고, 2곳은 필드(`iap2.init_info.use_vehicle_information`, `iap2.init_info.use_vehicle_status`, `change`)입니다.
- **이 모드: 15곳.** 공식 모드가 순정 내비에서 `replace`하는 길안내 8곳에 DiPO에서 `change`(`framework.navigation_cluster`의 `update_tbt_info`, `update_tbt_sub_info_b`, `update_tbt_sub_info_2c`, `update_tp_turn_list_new`, `update_lane_info`, `update_tp_destination_name`, `update_tp_crossroad_name`, `update_tp_turn_list`), `dipo.iap2_proxy.stop_route_guidance`에 `observe`(공식 모드도 `observe`), 그리고 순정 iAP2 서버의 `iap2.service.receive_connect`·`receive_disconnect`에 `observe`(카플레이 채널 넘기기 다시 부르기, [#131](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/131). 공식 모드는 이 둘을 `Points.call`로 부르기만 하고 훅으로 걸지 않음), 같은 프로세스의 `framework.runtime.load`·`load_library`에 `observe`(차선 안내가 든 `libiap2session.so`가 올라오는 때를 보고 그 메모리를 바꿈, [#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90). HMG-API도 이 둘에 네이티브 패치용 훅을 검), DiPO의 `dipo.carplay.decode_failure`·`screen_timeout`에 `observe`입니다(카플레이 그림 멈춤 복구, [#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122). 불리면 `dipo.carplay.force_key_frame`을 `Points.call`로 부르기만 하고 그 지점에는 걸지 않음. 공식 모드 2.2.0은 셋 다 쓰지 않음). 그 밖에 map 밖의 이름 훅이 순정 내비에 2개, HSCAN을 쓰는 앱 프로세스마다 HSCAN의 `$Stub.onTransact` 1개와 `$Stub$Proxy`의 뒷좌석 조회 메서드(찾은 수만큼, 읽기만, #126)가 있습니다(위).
- **HMG-API 자체: 메서드 33곳**(1.1.0 소스의 `Points.hook` 호출에서 찾음). 앱 메뉴 타일, 스플릿 화면, 별(★) 키, 프로젝션 AP, 카플레이·안드로이드 오토 세션 등에 씁니다. 그중 5곳은 공식 모드도 `observe`로 겁니다.
- 2026-11-30 차 기록에서 훅이 켜진 것을 볼 수 있습니다: `zygote: hooked ActivityThread.handleBindApplication`, `launcher: hooked menu list and entry resources`, `[nx4-kor] navigation (NX4 KOR): phone turn bar goes into the stock trap frame (2 hooks)`, `[wireless-carplay-aa] Phone Projection menu hook in com.android.btsettings`, `mods: 2 launcher entries, 1 star key actions, 2 with hooks`.

## 직접 훅 대상

메서드 201곳과 생성자 10곳(211곳)을 근거에 따라 나눴습니다. **근거가 있는 곳만 직접 훅 대상으로 셉니다.** 근거는 다음과 같습니다.

- **실차 기록:** 이 펌웨어에서 그 훅이 실제로 불린 기록입니다([#67 차 확인, 2026-11-26](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67#issuecomment-7187536306)).
- **공개 소스:** 공개된 코드가 그 지점에 훅을 겁니다. HMG-API 1.1.0 코어, 공식 무선 모드 v2.2.0([Open-HMG/hmgapi-wireless-cp-aa](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/tree/v2.2.0)), 이 저장소의 코드입니다. 셋 다 이 차에 깔려 훅을 켠 채 돌고 있습니다(위 "지금 걸린 지점"). 다만 조건에 따라 거는 훅도 있어, 지점마다 이 차에서 불린 기록이 있는 것은 아닙니다.
- **생성자는 규칙으로 셉니다.** HMG-API는 생성자를 받고(`Bridge.hookMethod`), 생성자는 추상일 수 없습니다.

| 묶음 | 수 | 판정 |
|---|---|---|
| 가. 공개 소스나 실차 기록이 훅을 거는 메서드 | 71 | 직접 훅 대상 |
| 나. 생성자 | 10 | 직접 훅 대상 |
| 다. 정적 메서드 | 26 | 추가 확인 |
| 라. 인터페이스가 아닌 클래스의 인스턴스 메서드 | 50 | 추가 확인 |
| 마. AIDL 인터페이스의 메서드 | 54 | 걸 수 없음 |

- **직접 훅 대상은 81곳입니다.**
  - 가를 거는 곳: HMG-API만 26, HMG-API와 공식 모드 5, HMG-API와 이 모드 2, 공식 모드만 25, 공식 모드와 이 모드 9, 이 모드만 4입니다.
  - 실차 기록이 있는 곳은 4곳입니다: `framework.navigation_cluster`의 `update_tbt_info`, `update_tbt_sub_info_b`, `update_tbt_sub_info_2c`, `update_tp_crossroad_name`. 2026-11-26 Logs 탭에 공식 모드의 값을 이 모드가 바꿨다는 줄이 남았습니다.
  - `dipo.carplay.decode_failure`·`screen_timeout`은 2026-12-04에 이 모드가 걸기 시작해(#122) 라에서 가로 옮겼습니다. 이 차에서 걸리는지(HMG-API가 거절하지 않는지)와 불리는지는 아직 모릅니다. 이 모드가 불릴 때마다 한 줄씩 남기므로 차 기록으로 봅니다([`docs/design.md`](design.md) "카플레이 그림 멈춤 복구").
- **추가 확인 76곳은 걸어 본 공개 코드도 실차 기록도 없는 곳입니다.** 처음 쓸 때는 테스트 훅으로, HMG-API가 거절하지 않는지와 그 메서드가 실제로 불리는지를 봅니다.
  - 다(정적 메서드)는 추상일 수 없어 HMG-API가 거절하지 않습니다. 그래도 불리는지는 걸어 봐야 압니다.
  - 라는 Car Report가 추상인지 적지 않으므로, 걸어 보기 전에는 거절될지도 모릅니다.
- 마는 13개 인터페이스의 메서드입니다: `IBCMService`, `IClusterService`, `IDATCService`, `IHEVService`, `IMicomDataService`, `IMicomFactoryService`, `IMicomPowerService`, `IPgsService`, `IRegulationManager`, `ISystemService`, `ITM_HSCANService`, `IUSMService`, `IVRService`. 모두 이름이 `I`로 시작하고, 같은 이름의 `$Stub` 클래스 지점이 함께 있습니다.
- 메서드 칸은 `주인 클래스.이름(인자)`입니다. 주인 클래스 이름이 난독화돼 카탈로그가 이름으로 찾지 않는 곳은 그 클래스의 지점 id를 괄호로 적었습니다(예: `(dipo.iap2)`).

### 가. 직접 훅 대상: 공개 소스나 실차 기록이 훅을 거는 메서드 (71)

| 지점 | 메서드 | 거는 곳 | 근거 |
|---|---|---|---|
| `btsettings.projection_helper.open_wireless_page` | `static (btsettings.projection_helper).aQ(Context)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L396) |
| `buttonsettings.head_screen.init_custom_key` | `CustomButtonSetting.initCustomKey()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/StarKey.java#L187) |
| `buttonsettings.head_screen.init_list` | `CustomButtonSetting.initList()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/StarKey.java#L137) |
| `buttonsettings.wheel_screen.init_custom_key` | `CustomButtonSettingSWRC.initCustomKey()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/StarKey.java#L187) |
| `buttonsettings.wheel_screen.init_list` | `CustomButtonSettingSWRC.initList()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/StarKey.java#L137) |
| `dipo.bt.set_carplay_bt_address` | `(dipo.bt).o(String)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L531) |
| `dipo.btcm.register_listener` | `HfDeviceBTCMManager.registerHfDeviceStatusListener(HfDeviceStatusListener)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L248) |
| `dipo.carplay.decode_failure` | `CarPlayService.onNotifyDecodeFailure(int)` | 이 모드 observe(차 기록 없음, #122) | [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/CpKeyFrame.java#L66) |
| `dipo.carplay.disable_bluetooth` | `CarPlayService.onDisableBluetooth(String)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L286) |
| `dipo.carplay.iap_message` | `CarPlayService.oniAPSendMessage(byte[], int)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L274) |
| `dipo.carplay.screen_timeout` | `CarPlayService.onScreenTimeout()` | 이 모드 observe(차 기록 없음, #122) | [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/CpKeyFrame.java#L74) |
| `dipo.carplay.session_created` | `CarPlayService.onSessionCreated()` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L255) |
| `dipo.carplay.session_finalized` | `CarPlayService.onSessionFinalized(int)` | HMG-API, 공식 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L64), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L268) |
| `dipo.carplay.session_started` | `CarPlayService.onSessionStarted(int)` | HMG-API, 공식 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L58), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L262) |
| `dipo.iap2.bt_address` | `(dipo.iap2).K()` | 공식 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L521) |
| `dipo.iap2_listener.connected` | `(dipo.iap2_listener).connected(int, String)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L307) |
| `dipo.iap2_listener.disconnected` | `(dipo.iap2_listener).disconnected(int)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L322) |
| `dipo.iap2_listener.notify` | `(dipo.iap2_listener).notify(int, int, int, Iap2NotiMsg)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L332) |
| `dipo.iap2_proxy.stop_route_guidance` | `IIap2Service$Stub$Proxy.Iap2SvcStopRouteGuidanceUpdate(String[])` | 공식 모드 observe, 이 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L152), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L182) |
| `dipo.session_listener.session_details` | `(dipo.session_listener).a(String, String, String, String)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L509) |
| `dipo.utils.is_support_wireless_carplay` | `(dipo.utils).isSupportWirelessCarPlay()` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/dipo/Dipo.java#L298) |
| `framework.activity.start_activity_for_result` | `Activity.startActivityForResult(Intent, int, Bundle)` | 공식 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L379) |
| `framework.activity_thread.handle_bind_application` | `ActivityThread.handleBindApplication(ActivityThread$AppBindData)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/HmgApi.java#L86) |
| `framework.context_impl.start_service` | `ContextImpl.startService(Intent)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L352) |
| `framework.hkmc_loader.automotive_service` | `static Loader.getAutomotiveServiceJar(Context)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Input.java#L98) |
| `framework.io_bridge.connect` | `static IoBridge.connect(FileDescriptor, InetAddress, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Updates.java#L95) |
| `framework.io_bridge.connect_timeout` | `static IoBridge.connect(FileDescriptor, InetAddress, int, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Updates.java#L96) |
| `framework.navigation_cluster.update_lane_info` | `NavigationCluster.updateLaneInfo(byte[])` | 공식 모드 replace, 이 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_remain_dis` | `NavigationCluster.updateRemainDis(int, int, int, int)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144) |
| `framework.navigation_cluster.update_tbt_info` | `NavigationCluster.updateTBTInfo(int, int, float, float, int, int, int, int, int)` | 공식 모드 replace, 이 모드 change | [실차 기록](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67#issuecomment-7187536306), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tbt_sub_info` | `NavigationCluster.updateTBTSubInfo(float, int, int, int, int, int, int, float, int)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144) |
| `framework.navigation_cluster.update_tbt_sub_info2` | `NavigationCluster.updateTBTSubInfo2(float, int, float, int, float, int, int)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144) |
| `framework.navigation_cluster.update_tbt_sub_info2_b` | `NavigationCluster.updateTBTSubInfo2(float, int, int, float, int, int, float, int, int)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144) |
| `framework.navigation_cluster.update_tbt_sub_info_2c` | `NavigationCluster.updateTBTSubInfo2C(int, int, int, int, int, int, int, int, int)` | 공식 모드 replace, 이 모드 change | [실차 기록](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67#issuecomment-7187536306), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tbt_sub_info_b` | `NavigationCluster.updateTBTSubInfo(float, int, int, int, int, int, int, float, int, int)` | 공식 모드 replace, 이 모드 change | [실차 기록](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67#issuecomment-7187536306), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tp_crossroad_name` | `NavigationCluster.updateTPCrossroadName(NavigationCluster$CrossroadName)` | 공식 모드 replace, 이 모드 change | [실차 기록](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67#issuecomment-7187536306), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tp_destination_name` | `NavigationCluster.updateTPFlexibleDestinationName(NavigationCluster$DestinationName)` | 공식 모드 replace, 이 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tp_lane_info` | `NavigationCluster.updateTPLaneInfo(NavigationCluster$LaneInformation)` | 공식 모드 replace | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144) |
| `framework.navigation_cluster.update_tp_turn_list` | `NavigationCluster.updateTPTurnList(NavigationCluster$TurnList[])` | 공식 모드 replace, 이 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.navigation_cluster.update_tp_turn_list_new` | `NavigationCluster.updateTPTurnListNew(byte[])` | 공식 모드 replace, 이 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L144), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/dipo/KorTbt.java#L227) |
| `framework.network_management_service.start_access_point` | `NetworkManagementService.startAccessPoint(WifiConfiguration, String)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionAp.java#L40) |
| `framework.resources.get_drawable` | `Resources.getDrawable(int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/HmgApi.java#L376) |
| `framework.resources.get_text` | `Resources.getText(int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/HmgApi.java#L393) |
| `framework.runtime.load` | `Runtime.load(String, ClassLoader)` | HMG-API, 이 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/NativePatch.java#L92), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/Iap2Lanes.java#L114) |
| `framework.runtime.load_library` | `Runtime.loadLibrary(String, ClassLoader)` | HMG-API, 이 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/NativePatch.java#L91), [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/Iap2Lanes.java#L113) |
| `framework.window_manager_service.intercept_key` | `WindowManagerService.interceptKey(KeyEvent)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Input.java#L119) |
| `gpm.navigation_status.init` | `NavigationStatus.init(int, long, int, Protos$NavigationStatusService$InstrumentClusterType, int, int, int)` | 공식 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L259) |
| `gpm.navigation_status.next_turn` | `NavigationStatus.navigationNextTurnCallback(String, int, int, byte[], int, int)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L303) |
| `gpm.navigation_status.next_turn_distance` | `NavigationStatus.navigationNextTurnDistanceCallback(int, int, int, int)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L309) |
| `gpm.navigation_status.status` | `NavigationStatus.navigationStatusCallback(int)` | HMG-API, 공식 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L125), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L315) |
| `gpm.receiver.destroy` | `GalReceiver.destroy()` | HMG-API, 공식 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L117), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L332) |
| `gpm.receiver.send_navigation_focus` | `GalReceiver.sendNavigationFocusState(int)` | HMG-API, 공식 모드 observe | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L119), [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L321) |
| `gpm.receiver_service.disconnected` | `GalReceiverService.onDisconnected(int, boolean, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L118) |
| `gpm.sensor_source.init` | `SensorSource.init(int, long, int[], int, int[], int[])` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L92) |
| `gpm.video_sink.nearest` | `VideoSink.nearestVideoConfiguration(int, int, int, int, int, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/ProjectionHooks.java#L82) |
| `homesetting.edit_list.load` | `(homesetting.edit_list).load()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/HmgApi.java#L236) |
| `iap2.init_info.check_supports_features` | `Iap2InitInformationMsg.checkSupportsFeatures()` | 공식 모드 change | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L162) |
| `iap2.service.on_create` | `Iap2Service.onCreate()` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L174) |
| `iap2.service.receive_connect` | `Iap2Service.receiveConnect(int)` | 이 모드 observe(공식 모드는 부르기만) | [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/Iap2Handover.java#L83), [공식 모드가 부름](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L222) |
| `iap2.service.receive_disconnect` | `Iap2Service.receiveDisconnect(int)` | 이 모드 observe(공식 모드는 부르기만) | [이 모드](../hooks/src/io/github/jayparklab/nx4kor/hook/Iap2Handover.java#L77), [공식 모드가 부름](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L231) |
| `iap2.service_receiver.on_receive` | `(iap2.service_receiver).onReceive(Context, Intent)` | 공식 모드 observe | [공식 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa/blob/v2.2.0/wireless-carplay-aa/src/hmgapi/mods/wireless/Wireless.java#L195) |
| `launcher.menu_list.load` | `(launcher.menu_list).load()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/HmgApi.java#L202) |
| `panel.home.build_views` | `SplitScreenHome.b(int, boolean, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L126) |
| `panel.home.page_for_id` | `SplitScreenHome.aS(int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L125) |
| `panel.test_gate.on` | `static (panel.test_gate).pB()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L105) |
| `panel.test_page.get_view` | `(panel.test_page).getView()` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L127) |
| `settings.split_screen.supported` | `static SplitScreenUtils.isSupportViewId(Context, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L323) |
| `themesettings.split_items.available` | `static (themesettings.split_items).a(int, Context)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L344) |
| `themesettings.split_items.make` | `static (themesettings.split_items).a(Context, LinkedHashMap)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L356) |
| `themesettings.split_items.string_id` | `static (themesettings.split_items).s(int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L337) |
| `themesettings.split_items.view_name` | `static (themesettings.split_items).d(Context, int)` | HMG-API | [HMG-API](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Panel.java#L350) |

### 나. 직접 훅 대상: 생성자 (10)

| 지점 | 생성자 | 근거 |
|---|---|---|
| `buttonsettings.item.new` | `CustomItem.<init>(int, int, int, String)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.crossroad_name.new` | `NavigationCluster$CrossroadName.<init>()` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.destination_name.new` | `NavigationCluster$DestinationName.<init>()` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.gpm_manager.new` | `GpmManager.<init>(Context)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.navigation_cluster.new` | `NavigationCluster.<init>(Context)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.turn_list.new` | `NavigationCluster$TurnList.<init>()` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `framework.usm_manager.new` | `USMManager.<init>(Context)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `homesetting.edit_entry.new` | `(homesetting.edit_entry).<init>(z, Context, String, String, int, int, int)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `launcher.menu_entry.new` | `(launcher.menu_entry).<init>(g, Context, String, String, int, int, int)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |
| `themesettings.split_item.new` | `SplitScreenItem.<init>(int, String, boolean)` | [HMG-API `Bridge.hookMethod`](https://github.com/Open-HMG/HMG-API/blob/v1.1.0/core/runtime/java/hmgapi/hook/Bridge.java#L66-L73) |

### 다. 추가 확인: 정적 메서드 (26)

| 지점 | 메서드 |
|---|---|
| `btsettings.projection_helper.device_connections_available` | `static (btsettings.projection_helper).ih()` |
| `btsettings.projection_helper.open_device_connections` | `static (btsettings.projection_helper).a(Context, int)` |
| `btsettings.projection_helper.open_other_page` | `static (btsettings.projection_helper).aj(Context)` |
| `dipo.iap2.set_notify_on` | `static (dipo.iap2).a(b, boolean)` |
| `framework.bcm_listener_stub.as_interface` | `static IBCMListener$Stub.asInterface(IBinder)` |
| `framework.bcm_service_stub.as_interface` | `static IBCMService$Stub.asInterface(IBinder)` |
| `framework.cluster_listener_stub.as_interface` | `static INavigationClusterListener$Stub.asInterface(IBinder)` |
| `framework.cluster_service_stub.as_interface` | `static IClusterService$Stub.asInterface(IBinder)` |
| `framework.datc_listener_stub.as_interface` | `static IDATCListener$Stub.asInterface(IBinder)` |
| `framework.datc_service_stub.as_interface` | `static IDATCService$Stub.asInterface(IBinder)` |
| `framework.factory_service_stub.as_interface` | `static IMicomFactoryService$Stub.asInterface(IBinder)` |
| `framework.hev_service_stub.as_interface` | `static IHEVService$Stub.asInterface(IBinder)` |
| `framework.hscan_service_stub.as_interface` | `static ITM_HSCANService$Stub.asInterface(IBinder)` |
| `framework.micomdata_service_stub.as_interface` | `static IMicomDataService$Stub.asInterface(IBinder)` |
| `framework.pgs_service_stub.as_interface` | `static IPgsService$Stub.asInterface(IBinder)` |
| `framework.power_listener_stub.as_interface` | `static IMicomPowerStatusListener$Stub.asInterface(IBinder)` |
| `framework.power_service_stub.as_interface` | `static IMicomPowerService$Stub.asInterface(IBinder)` |
| `framework.regulation_manager.get_instance` | `static RegulationActivityManager.getInstance(Context)` |
| `framework.regulation_service_stub.as_interface` | `static IRegulationManager$Stub.asInterface(IBinder)` |
| `framework.service_manager.get_service` | `static ServiceManager.getService(String)` |
| `framework.system_properties.get_int` | `static SystemProperties.getInt(String, int)` |
| `framework.system_service_stub.as_interface` | `static ISystemService$Stub.asInterface(IBinder)` |
| `framework.usm_service_stub.as_interface` | `static IUSMService$Stub.asInterface(IBinder)` |
| `framework.vr_service_stub.as_interface` | `static IVRService$Stub.asInterface(IBinder)` |
| `iap2.service.get_component` | `static Iap2Service.getComponent()` |
| `iap2.service.is_connected` | `static Iap2Service.isConnected()` |

### 라. 추가 확인: 인터페이스가 아닌 클래스의 인스턴스 메서드 (50)

| 지점 | 메서드 |
|---|---|
| `buttonsettings.adapter.set_boolean_list` | `IconTextListAdapter.setBooleanList(boolean[])` |
| `buttonsettings.adapter.set_list_items` | `IconTextListAdapter.setListItems(List)` |
| `buttonsettings.head_screen.list_item` | `CustomButtonSetting.getListItem(int, String, int)` |
| `buttonsettings.head_screen.set_selected` | `CustomButtonSetting.setSelectedIdem(int)` |
| `buttonsettings.item.get_shortcut` | `CustomItem.getShortCut()` |
| `buttonsettings.row.is_check` | `IconTextItem.isCheck()` |
| `buttonsettings.row.set_check` | `IconTextItem.setCheck(boolean)` |
| `buttonsettings.wheel_screen.list_item` | `CustomButtonSettingSWRC.getListItem(int, String, int)` |
| `buttonsettings.wheel_screen.set_selected` | `CustomButtonSettingSWRC.setSelectedIdem(int)` |
| `dipo.carplay.disconnect` | `CarPlayService.disconnectCarPlay()` |
| `dipo.carplay.force_key_frame` | `CarPlayService.forceKeyFrame()`(훅은 걸지 않고 이 모드가 `Points.call`로 부름, #122) |
| `dipo.carplay.native_iap_send` | `CarPlayService.TccCarPlayNativeMethod_iAPSendMessage(byte[], int)` |
| `dipo.carplay.restart_bonjour` | `CarPlayService.restartBonjour()` |
| `framework.datc_status.ambient_c` | `DatcStatus.getAmbientTempC()` |
| `framework.datc_status.ambient_f` | `DatcStatus.getAmbientTempF()` |
| `framework.datc_status.ambient_state_c` | `DatcStatus.getAmbientTempStateC()` |
| `framework.dipo_manager.current_mode` | `DiPOManager.getCurrentDiPOMode()` |
| `framework.dipo_manager.current_stat` | `DiPOManager.getCurrentDiPOStat()` |
| `framework.dipo_manager.is_turn_by_turn` | `DiPOManager.isDiPOTurnByTurnMode()` |
| `framework.dipo_mode.phone_call` | `DiPOMode.getPhoneCall()` |
| `framework.dipo_mode.speech` | `DiPOMode.getSpeech()` |
| `framework.gpm_manager.is_activated` | `GpmManager.isGpmActivated()` |
| `framework.gpm_manager.is_call` | `GpmManager.isGpmCall()` |
| `framework.gpm_manager.is_navi_guidance` | `GpmManager.isGpmNaviGuidance()` |
| `framework.gpm_manager.is_vr` | `GpmManager.isGpmVR()` |
| `framework.mode_key_dispatcher.intercept_key` | `ModeKeyDispatcher.interceptKeyFromAndroid(InputChannel, int, int, int, int, int, int, int, int)` |
| `framework.mode_manager_service.intercept_key_dispatching` | `ModeManagerService.interceptKeyBeforeDispatching(InputChannel, int, int, int, int, int, int, int, int)` |
| `framework.mode_manager_service.intercept_key_queueing` | `ModeManagerService.interceptKeyBeforeQueueing(InputChannel, int, int, int, int, int, int, int, int)` |
| `framework.pp_service.aa_connected_address` | `PPService.getAAConnectedBTAddress()` |
| `framework.pp_service.cancel_connection_pp` | `PPService.cancelConnectionPP(int, String, String, int)` |
| `framework.pp_service.connect_pp` | `PPService.connectPP(int, String, String, int)` |
| `framework.pp_service.cp_connected_address` | `PPService.getCPConnectedBTAddress()` |
| `framework.pp_service.disconnect_pp` | `PPService.disconnectPP(int, String, String, int)` |
| `framework.pp_service.on_wireless_connected` | `PPService.onWirelessConnected(int, String)` |
| `framework.pp_service.on_wireless_disconnected` | `PPService.onWirelessDisconnected(int, String)` |
| `framework.pp_service.send_connect_pp_from_bt` | `PPService.sendConnectPPFromBT(String, String)` |
| `framework.regulation_manager.show_popup` | `RegulationActivityManager.showRegulationPopup(String)` |
| `framework.regulation_manager.status` | `RegulationActivityManager.getStatus()` |
| `framework.usm_manager.distance_speed_unit` | `USMManager.getDistanceSpeedUnit()` |
| `gpm.connection_manager.send_byebye` | `GalConnectionManager.sessionSendByeByeRequest(int)` |
| `gpm.receiver_service.connect_wireless_session` | `GalReceiverService.connectWirelessSession(String)` |
| `gpm.receiver_service.on_create` | `GalReceiverService.onCreate()` |
| `gpm.wireless_explorer.connected_device` | `WirelessExplorer.getConnectedDevice()` |
| `homesetting.edit_entry.get_class_name` | `(homesetting.edit_entry).getClassName()` |
| `homesetting.edit_list.get_context` | `(homesetting.edit_list).getContext()` |
| `iap2.service.on_bind` | `Iap2Service.onBind(Intent)` |
| `iap2.service.on_destroy` | `Iap2Service.onDestroy()` |
| `iap2.service.set_device_serial` | `Iap2Service.setDeviceSerial(String)` |
| `launcher.menu_list.get_context` | `(launcher.menu_list).getContext()` |
| `themesettings.split_item.type` | `SplitScreenItem.gk()` |

### 마. 걸 수 없음: AIDL 인터페이스의 메서드 (54)

| 지점 | 메서드 |
|---|---|
| `framework.bcm_service.ast_seat_heat_option` | `IBCMService.getAstSeatHeatOption()` |
| `framework.bcm_service.ast_seat_heat_state` | `IBCMService.getAstSeatHeatState()` |
| `framework.bcm_service.batt_cond_indicator` | `IBCMService.getBattCondIndSta()` |
| `framework.bcm_service.charge_door` | `IBCMService.requestChargeLockDoor(boolean)` |
| `framework.bcm_service.drv_seat_heat_option` | `IBCMService.getDrvSeatHeatOption()` |
| `framework.bcm_service.drv_seat_heat_state` | `IBCMService.getDrvSeatHeatState()` |
| `framework.bcm_service.register_listener` | `IBCMService.registerBCMListener(IBCMListener, IBinder)` |
| `framework.bcm_service.rl_seat_heat_option` | `IBCMService.getRLSeatHeatOption()` |
| `framework.bcm_service.rl_seat_heat_state` | `IBCMService.getRLSeatHeatState()` |
| `framework.bcm_service.rr_seat_heat_option` | `IBCMService.getRRSeatHeatOption()` |
| `framework.bcm_service.rr_seat_heat_state` | `IBCMService.getRRSeatHeatState()` |
| `framework.cluster_service.add_listener` | `IClusterService.addNavigationClusterListener(INavigationClusterListener)` |
| `framework.cluster_service.battery_info` | `IClusterService.requestBatteryInfoReq()` |
| `framework.datc_service.register_listener` | `IDATCService.registerDATCListener(IDATCListener, IBinder)` |
| `framework.factory_service.hide_consent_screen` | `IMicomFactoryService.hideConsentScreen()` |
| `framework.hev_service.batt_cond_remain_time` | `IHEVService.setBattCondRemainTime(int)` |
| `framework.hev_service.batt_cond_route_distance` | `IHEVService.setBattCondRouteDis(int)` |
| `framework.hev_service.batt_cond_station` | `IHEVService.setBattCondEvStation(int, int)` |
| `framework.hev_service.hev_status` | `IHEVService.getHEVStatus(int)` |
| `framework.hscan_service.accel_pedal` | `ITM_HSCANService.getAccelPdlVal()` |
| `framework.hscan_service.battery_12v_saver` | `ITM_HSCANService.get_BAT_AuxBattOpt()` |
| `framework.hscan_service.battery_12v_sensor_error` | `ITM_HSCANService.getBATSNSRError()` |
| `framework.hscan_service.battery_12v_sensor_invalid` | `ITM_HSCANService.getBATSNSRInvalid()` |
| `framework.hscan_service.battery_12v_sensor_state` | `ITM_HSCANService.getBATSNSRState()` |
| `framework.hscan_service.battery_12v_soc` | `ITM_HSCANService.getBatSoc()` |
| `framework.hscan_service.brake_pressure` | `ITM_HSCANService.getCylPrsrVal()` |
| `framework.hscan_service.car_speed` | `ITM_HSCANService.getCarSpeed(byte)` |
| `framework.hscan_service.charging_status` | `ITM_HSCANService.getChargingStatus()` |
| `framework.hscan_service.hv_health` | `ITM_HSCANService.getXEV_Bms_GDS_SOH()` |
| `framework.hscan_service.moving` | `ITM_HSCANService.IsCarMoving()` |
| `framework.hscan_service.steering_angle` | `ITM_HSCANService.navi_getSasAngleVal()` |
| `framework.micomdata_service.register` | `IMicomDataService.registerCallback(String, byte, IMicomDataCallback)` |
| `framework.micomdata_service.unregister` | `IMicomDataService.unregisterCallback(String, byte, IMicomDataCallback)` |
| `framework.pgs_service.guide_lines` | `IPgsService.getRvmGuideLineState()` |
| `framework.pgs_service.request_guide_lines` | `IPgsService.requestGuideLineState(int)` |
| `framework.power_service.confirm_system_off` | `IMicomPowerService.confirmSystemOff(IMicomPowerStatusListener, String)` |
| `framework.power_service.power_status` | `IMicomPowerService.getPowerStatus()` |
| `framework.power_service.register_system_off_responder` | `IMicomPowerService.registerSystemOffResponder(IMicomPowerStatusListener, String)` |
| `framework.power_service.unregister_system_off_responder` | `IMicomPowerService.unregisterSystemOffResponder(IMicomPowerStatusListener, String)` |
| `framework.regulation_service.status` | `IRegulationManager.getStatus()` |
| `framework.system_service.gear_p_status` | `ISystemService.getGearPStatus()` |
| `framework.system_service.parking_brake_status` | `ISystemService.getEPBStatus()` |
| `framework.system_service.sml_configuration` | `ISystemService.setSMLConfiguration(int, int)` |
| `framework.system_service.sml_rgb` | `ISystemService.setSMLRGB(byte[], byte[], byte[])` |
| `framework.system_service.sml_status` | `ISystemService.requestSMLStatus()` |
| `framework.usm_service.seat_heat_driver` | `IUSMService.setFrontSeatHeatDrvStep(int)` |
| `framework.usm_service.seat_heat_driver_option` | `IUSMService.getFrontSeatHeat_DrvOption()` |
| `framework.usm_service.seat_heat_driver_state` | `IUSMService.getFrontSeatHeat_DrvState()` |
| `framework.usm_service.seat_heat_passenger` | `IUSMService.setFrontSeatHeatAstStep(int)` |
| `framework.usm_service.seat_heat_passenger_option` | `IUSMService.getFrontSeatHeat_AstOption()` |
| `framework.usm_service.seat_heat_passenger_state` | `IUSMService.getFrontSeatHeat_AstState()` |
| `framework.usm_service.seat_heat_rear_left` | `IUSMService.setRearSeatHeatLeftStep(int)` |
| `framework.usm_service.seat_heat_rear_right` | `IUSMService.setRearSeatHeatRightStep(int)` |
| `framework.vr_service.wheel_heat` | `IVRService.set_StrgWhlHeated_Cmd_AVN(int)` |
