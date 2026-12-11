# NX4 KOR

투싼 NX4 한국 내비(260902)에서 무선 카플레이와 무선 안드로이드 오토를 쓰게 하는 HMG-API 모드입니다.

- USB 하나로 HMG-API, 공식 무선 모드, NX4 KOR를 함께 설치합니다.
- 관리 앱이 설치가 제대로 됐는지 보여 주고, 무선이 끊기면 다시 붙여 봅니다.
- 카플레이 계기판·HUD 길안내를 한국 차에 맞춥니다.
- 내비에 Wi-Fi 부품이 없으면 USB Wi-Fi 동글로 무선을 씁니다.

> 🧪 **실험 중인 프로젝트입니다.** 일반 차주가 쓰기를 권하지 않습니다. 구성, 설치 방법, 판 번호가 예고 없이 바뀔 수 있습니다.
>
> ⚠️ 차량 소프트웨어를 바꾸는 일입니다. 모든 책임은 설치하신 차주 본인에게 있습니다.

## 2.2.0 소식

2026-12-10에 2.2.0을 정식으로 냈습니다([릴리스](https://github.com/jay-park-lab/hmgapi-nx4-kor/releases/tag/v2.2.0)). 2.1.2에서 바뀐 점입니다.

- **USB Wi-Fi 동글로 무선 카플레이**(RTL8831BU·RTL88x2BU, [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)): 내비에 Wi-Fi 칩이 없어도 동글로 무선을 씁니다. 동글을 꽂은 채 시동을 켜거나, 부팅 뒤 꽂거나 뺐다 다시 꽂으면 알아서 켭니다. 테스트한 차(NX4HEV 260902)에서 RTL8831BU로 무선 카플레이가 동작했습니다.
- **관리 앱 [무선 다시 붙이기]**([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122), [#60](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/60)): 동글 차면 동글을 켜고, 그 밖이면 블루투스와 무선 연결용 Wi-Fi를 껐다 켭니다.
- **한국 카플레이 계기판·HUD 길안내를 새로 씀**([#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146)): 아이콘, HUD 목록, 다시 보내기, 차선 그림을 새로 썼습니다. 첫 거리가 올 때까지 큰 그림을 두고([#109](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/109)), 같은 회전에서 종류나 번호만 바뀌어도 거리 막대를 이어 갑니다([#108](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/108)).
- **HMG-API 1.1.0, 공식 무선 모드 2.2.0**: USB 묶음에 함께 넣는 둘을 정식판으로 올렸습니다.
- **[USB 진단 기록 모으기]**: 설치 화면과 같은 진행 화면으로 보이고, 누르기 전에 확인 창을 띄웁니다. HMG-API 기록과 동글 기록도 함께 모읍니다.

지난 판은 아래 "[지난 판](#지난-판)"에 있습니다.

## 대상 차

- **투싼 NX4**만 받습니다. 가솔린(`NX4`)과 하이브리드(`NX4HEV`), 한국 내비 소프트웨어 260902(`NX4….KOR.….260902`)입니다. 다른 차와 다른 소프트웨어에는 HMG-API가 설치하지 않습니다.
- 원본(Korea Projection)에서는 두 차 모두 무선 연결이 확인됐습니다([#125](https://github.com/StopDragon/korea-projection/issues/125), [#126](https://github.com/StopDragon/korea-projection/issues/126)).
- 같은 판에서도 내비에 Wi-Fi 부품이 없는 차가 있습니다(2026-11-23 NX4HEV 260902, [#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38)). 그런 차에서는 관리 앱이 "Wi-Fi 부품이 없는 것으로 보여…"를 보이고, 무선은 USB Wi-Fi 동글로 씁니다. 유선 카플레이·안드로이드 오토와 계기판 길안내는 그대로 씁니다.
- **NEMESIS가 깔린 차에는 설치하지 않습니다**(2.1.2부터). 아래 "[NEMESIS가 깔린 차](#nemesis가-깔린-차)"를 보세요.

## 필요한 것

- **USB 묶음** `hmgapi-nx4-kor-<판>-usb.zip`: 이 저장소의 [릴리스](https://github.com/jay-park-lab/hmgapi-nx4-kor/releases)에서 받습니다. HMG-API 1.1.0과 공식 무선 모드 `wireless-carplay-aa` 2.2.0(공식 릴리스 파일 그대로)이 함께 들어 있어, HMG-API가 없는 차도 이 USB 하나로 설치합니다. 직접 만들려면 "[만들기와 테스트](#만들기와-테스트)".
- **FAT32로 포맷한 USB**(32GB 이하 권장).
- **HMG-API 1.1.0 이상.** 없거나 이보다 낮으면(rc.8, rc.9, rc.10 포함) USB 설치기가 먼저 설치하거나 올립니다.
- **무선을 쓰려면** 내비의 Wi-Fi 부품이나 USB Wi-Fi 동글(RTL8831BU·RTL88x2BU)이 있어야 합니다.

## 설치

모두 **3~5분** 걸립니다. 관리 앱이 "설정을 마쳤습니다"를 띄울 때까지 USB를 빼거나 차를 끄지 마세요.

1. zip을 **빈 USB 맨 위**에 풉니다. 폴더 안에 폴더가 또 생기면 안 됩니다.
   ```
   USB
   ├─ ota_package.tar          NX4 KOR 설치기
   ├─ README.txt, LICENSE, NOTICE.md, WIRELESS-SOURCE.txt, HMGAPI-README.txt, HMGAPI-SOURCE.txt
   ├─ HMGAPI                   HMG-API(설치 payload)
   └─ NX4
       ├─ install              NX4 KOR(hmgapi-nx4-kor.zip, payload)
       ├─ wireless             공식 무선 모드(wireless-carplay-aa.zip, mod.json)
       ├─ legacy-2.0           옛 NX4 KOR 2.0.x 되돌리기 스크립트(v2.0.4-beta.1에서 그대로)
       └─ hmgapi               HMG-API 설치기
   ```
2. 시동을 건 채 차를 세우고 USB를 꽂은 뒤 **Engineering Mode → USB Copy → DSP → Update OTA**를 누릅니다. OTA 화면의 오류 684는 정상입니다. 차에 따라 먼저 이렇게 됩니다.

   | 차 | 화면 | 할 일 |
   |---|---|---|
   | HMG-API 1.1.0 이상 | - | 바로 3으로 갑니다 |
   | HMG-API가 없음 | "NX4 KOR: HMG-API를 먼저 설치합니다" 뒤 재부팅 | 부팅이 끝나면 바로 **같은 USB로 Update OTA를 한 번 더** 누릅니다. 설치기가 HMG-API가 준비될 때까지 스스로 기다립니다(최대 약 5분, "HMG-API가 준비되기를 기다리는 중입니다") |
   | HMG-API가 1.1.0보다 낮음(2.1.x를 쓰던 차, rc.9 차 포함) | "NX4 KOR: HMG-API를 …에서 …(으)로 먼저 올립니다" 뒤 재부팅 | 위와 같이 한 번 더 누릅니다. USB에 HMG-API가 없으면 아무것도 바꾸지 않고 멈춥니다 |
   | NEMESIS가 깔린 차 | "NEMESIS가 깔린 차에는 NX4 KOR를 설치하지 않습니다" | 아무것도 바뀌지 않았습니다. 아래 "[NEMESIS가 깔린 차](#nemesis가-깔린-차)" |
   | NEMESIS의 Korea Projection 패키지가 남은 차 | "NEMESIS에 Korea Projection이 설치되어 있어 설치하지 않았습니다" | 아무것도 바뀌지 않았습니다. NEMESIS에서 Korea Projection을 지우고 내비를 재부팅한 뒤 다시 누릅니다 |

   - 다른 문구가 나오거나 멈추면 [`docs/troubleshooting.md`](docs/troubleshooting.md) "Update OTA를 누른 직후"를 봅니다.
   - USB의 `HMGAPI/install.log`에 `isn't a known stock build`가 있으면 HMG-API가 이 차의 소프트웨어 판을 아직 확인하지 않은 것입니다. 아무것도 바뀌지 않았습니다. [HMG-API 이슈](https://github.com/Open-HMG/HMG-API/issues/new/choose)에 그 줄과 차, 내비 소프트웨어 판을 올립니다(차가 순정이 아니라는 뜻은 아닙니다).
   - 같은 파일 맨 아래 `FAIL:` 줄에 `stock copy`가 들어 있으면(`… is HMG-API's wrapper but its stock copy (app_process.hmgapi-stock) is gone …`, `… stock copy HMG-API's wrapper runs, is …`) 예전 HMG-API 삭제나 `FORCE` 설치가 남긴 상태입니다. 아무것도 바뀌지 않았지만 다음 재부팅부터 Android가 뜨지 않을 수 있으니 **재부팅하지 말고** [`docs/troubleshooting.md`](docs/troubleshooting.md) "Update OTA를 누른 직후"의 `FAIL:` 줄 표와 "HMG-API를 지운 뒤 Android가 뜨지 않을 때"를 봅니다. `FAIL:`이 아닌 줄(백업에서 되살렸다는 `… putting it back from the stock backup …`)은 HMG-API가 고친 것이라 할 일이 없습니다.
   - HMG-API 앱의 "Check USB updates"로 모드를 넣는 방법은 처음에는 쓸 수 없습니다. HMG-API에 NX4 map이 없어 HMG-API 앱 타일이 생기지 않기 때문입니다. 이 USB 설치기가 map을 만들어 줍니다.
3. 설치기가 차례로 합니다. 관리 앱이 열린 뒤에는 남은 진행이 관리 앱에 막대로 보입니다.
   - 옛 NX4 KOR 2.0.x나 그것이 남긴 설정이 있으면 먼저 끝까지 되돌립니다(USB의 `NX4/legacy-2.0`). 2.0.x는 공식 무선 모드와 함께 쓸 수 없습니다.
   - **공식 무선 모드**를 설치합니다. NX4는 공식 모드의 차 목록에 없어 HMG-API의 "Install anyway"(`--any-car`)로 넣습니다. 같거나 높은 판이 있으면 그대로 두고, 낮으면 올리고, 꺼 두었으면 켭니다. Korea Projection의 한국 차 빌드(같은 이름 `wireless-carplay-aa`)는 공식판으로 바꿉니다.
   - NX4 KOR를 설치하고 관리 앱을 엽니다.
   - 처음에는 HMG-API가 이 차의 map을 만들고(1~2분) 확인합니다.
   - 바꿀 것이 NX4 KOR와 공식 무선 모드의 것뿐이면 적용합니다. HMG-API 앱에 다른 모드의 적용하지 않은 변경이 있으면 아무것도 바꾸지 않고 멈춥니다. HMG-API 앱에서 먼저 적용한 뒤 다시 누릅니다.
   - 부팅 직후에 눌렀으면, 끝에 재부팅을 안내하기 전에 켜진 지 2분 남짓이 될 때까지(HMG-API 부팅 보호) 기다릴 수 있습니다.
4. "무선 카플레이 설정을 마쳤습니다"가 나오면 **[지금 재부팅]**을 누릅니다(또는 RESET 버튼). 시동만 끄면 내비가 꺼지지 않을 수 있습니다.
5. **USB를 뺍니다.** 꽂아 두면 유선 안드로이드 오토가 먼저 시작되어 무선이 붙지 않을 수 있습니다.
6. 폰에서 무선 카플레이(또는 무선 안드로이드 오토)를 연결합니다.

**업데이트:** 새 판 USB로 같은 방법으로 합니다. 같은 판이면 다시 설치하지 않고 map 확인과 적용할 것만 봅니다("설정이 끝나 있습니다"). 같은 판을 다시 설치하려면 USB의 `NX4` 폴더에 빈 파일 `REINSTALL`을 만듭니다(같은 판의 공식 무선 모드도 다시 설치).

## 문제가 생기면

- **문구별 할 일:** 설치기와 관리 앱의 문구별 할 일, 부팅 보호, 되돌리는 길은 [`docs/troubleshooting.md`](docs/troubleshooting.md)에 있습니다.
- **설치 기록:** USB의 `NX4/install.log`(NX4 KOR 설치기, 이번 시도는 맨 아래)와 `HMGAPI/install.log`(HMG-API 설치기).
- **USB 진단 기록 모으기:** USB를 꽂고 관리 앱의 [USB 진단 기록 모으기]를 누른 뒤 확인 창에서 [모으기]를 누릅니다.
  - 내비의 기록(HMG-API 앱 Logs 탭의 기록 포함), HMG-API Car Report, 동글·카플레이 차선·뒷좌석 벨트 경고를 살필 정보를 USB의 `NX4/diag/<시각>/`에 모읍니다. 담는 것은 [`docs/design.md`](docs/design.md) "진단 기록"에 있습니다.
  - 진행 화면에 단계·%·경과 시간이 나오고, 보통 1분 30초쯤 걸립니다. **"이제 USB를 빼도 됩니다"가 나올 때까지 USB를 빼지 마세요.**
  - 화면을 닫아도 계속 모으고, 결과 화면 위 띠에 %와 결과가 나옵니다.
- **이슈에 올릴 때:** [GitHub 이슈](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues)에서 같은 증상의 이슈(닫힌 것 포함)를 찾아 댓글로 적고, 없으면 새 이슈를 엽니다. 진단 기록의 `stock/`(순정 바이너리)와 `iap2/`(순정 기록) 폴더는 빼 주세요. `logs/hmgapi-log.log*`는 가리지 않은 원본이라 길 이름·목적지 이름, 폰의 블루투스 주소, VIN·일련번호 등이 들 수 있으니 올리기 전에 살펴 주세요. 남길 것은 [`docs/troubleshooting.md`](docs/troubleshooting.md) "도움을 청할 때 남길 것"에 있습니다.

## 상태 확인 (관리 앱)

- **앱 메뉴의 NX4 KOR 타일**을 누릅니다. 타일은 HMG-API 훅이 켜진 뒤(이 차의 map 확인 뒤 재부팅)에 생깁니다.
- 타일이 없으면 설치 USB로 Update OTA를 다시 누릅니다. 다시 설치하지 않고 **관리 앱만 엽니다.** HMG-API 훅이 꺼진 동안(map이 없거나 부팅 보호)에는 타일이 없습니다.
- 화면을 열 때 상태를 새로 씁니다. 읽기만 하고 차의 설정은 바꾸지 않습니다.
- 관리 앱은 순정 내비 설정 화면을 본뜬 모양입니다. 화면 맨 위 시스템 줄의 `<`(뒤로)를 누르면 닫힙니다.

| 자리 | 보이는 것 |
|---|---|
| 왼쪽 칸 | 요약 3줄(설치 / 무선 Wi-Fi / 폰 연결)과 그 아래 자세한 상태표 |
| 오른쪽 칸 판정 | 준비됨·연결됨이면 시안 글자(띠 없음), 확인이 필요하면 노란 띠, 문제면 빨간 띠. HMG-API 판, 공식 무선 모드(설치·켜짐·판·훅), HMG-API 훅(map), 프로젝션 AP, Wi-Fi 부품을 차례로 봅니다 |
| 판정 아래 노란 띠 | 설치 중 안내와 알림 |
| [무선 다시 붙이기] | [지금 재부팅] 바로 위. 아래 |
| [지금 재부팅] | 오른쪽 칸 맨 아래. 아래 |

판정 코드별 뜻은 [`docs/design.md`](docs/design.md) "관리 앱", 판정별 할 일은 [`docs/troubleshooting.md`](docs/troubleshooting.md) "설치 뒤 관리 앱이 빨강·노랑일 때"에 있습니다.

### [무선 다시 붙이기]

무선 카플레이의 그림·소리가 멈추거나, 끊긴 뒤 폰이 다시 붙지 않을 때 차를 껐다 켜지 않고 다시 붙여 봅니다. 확인 창에서 [다시 붙이기]를 누르면 내비가 그때 할 일을 고릅니다. 누를 때만 돌고 자동으로 돌지 않습니다.

- **동글로 쓰는 내비에서 동글이 아직 켜지지 않았으면**(부팅 뒤 꽂음, 동글을 바꿈): 동글을 재부팅 없이 켭니다. 1~2분 동안 드라이버를 걸고 무선 연결용 Wi-Fi를 다시 켜며, 블루투스는 끊지 않습니다. 보통은 꽂으면 알아서 켜지므로([#107](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/107)·[#110](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/110)), 꽂은 지 1분이 넘도록 켜지지 않을 때 누릅니다.
- **그 밖이면:** 블루투스와 무선 연결용 Wi-Fi를 잠깐 껐다 켭니다. **통화 중이면 통화가 끊깁니다.**
- 그 뒤 폰이 새로 붙는지 1분쯤 기다립니다. 다시 붙지 않으면 아이폰의 블루투스를 껐다 켜거나 내비를 재부팅해 주세요.
- 공식 무선 모드가 프로젝션 AP를 요청한 내비와, Wi-Fi 칩 없이 동글로 무선을 쓰는 내비에서만 보입니다. 동글 드라이버가 없는 묶음에서 Wi-Fi 부품이 없거나, 다른 Wi-Fi 패키지가 Wi-Fi를 쓰면 보이지 않습니다.

### [지금 재부팅]

차를 세운 상태에서만 누르세요. 켜진 지 2분이 안 돼 재부팅되거나 꺼지는 일이 6번 이어지면 HMG-API가 훅을 끄므로, 그 횟수에 가까우면 켜진 지 3~5분이 될 때까지 막힙니다. 그래서 재부팅하라는 안내가 나오면 바로 눌러도 됩니다.

## 설정 (HMG-API 앱)

HMG-API 앱의 NX4 KOR("NX4 KOR: Tucson NX4 (Korea)") 설정은 다섯입니다. 바꾼 뒤에는 다시 시작해야 적용됩니다. 자세한 것은 [`docs/design.md`](docs/design.md) "한국 카플레이 길안내"·"카플레이 차선"·"카플레이 그림 멈춤 복구"에 있습니다.

| 설정 | 기본 | 하는 일 |
|---|---|---|
| `kor_tbt` "Korean CarPlay turn-by-turn on the cluster and HUD" | 켬 | 한국 카플레이 길안내(아래 "[무엇으로 되어 있나](#무엇으로-되어-있나)"). 끄면 공식 무선 모드의 길안내 그대로입니다 |
| `kor_tbt_far_big` "Far turns as the road picture too" | 켬([#89](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/89)) | 곧 회전 거리(일반 600 m, 고속도로 출구 1,050 m)보다 먼 회전도 네모 칸 아이콘 대신 큰 도로 그림으로 보냅니다. 막대는 가득 찬 채 있다가 그 거리부터 줄어듭니다. 목적지·경유지·페리는 아이콘 그대로입니다([#150](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/150)). 끄면 Korea Projection처럼 먼 회전은 아이콘 칸입니다 |
| `kor_tbt_lanes` "CarPlay lanes on the cluster" | 켬([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90)) | 순정 iAP2 서버가 버리는 카플레이 차선 안내(TMAP, 네이버 지도, 카카오내비)를 계기판에 보냅니다. 그 라이브러리를 메모리에서만 바꾸고 파일은 그대로 둡니다. `kor_tbt`가 켜져 있어야 하고, 바꾸면 재부팅해야 적용됩니다. 계기판이 차선을 그리는 차에서만 보입니다(테스트한 차의 계기판은 순정 내비 차선도 그리지 않음) |
| `kor_tbt_log` "Log the CarPlay turn-by-turn diagnosis" | 끔([#77](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/77)) | 길안내 진단 줄(곧 회전 판단, 계기판에 보낸 값, 차선, HUD 목록)을 HMG-API 기록에 더 남깁니다. 계기판이 이상하게 보였을 때 켜고 다시 시작합니다. 길·장소 이름은 남기지 않습니다 |
| `cp_key_frame` "Bring a frozen CarPlay picture back (ask for a key frame)" | 켬([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)) | 카플레이 그림이 멈추거나 검게 남으면 폰에 새 그림 한 장 전체(키 프레임)를 요청해, 카플레이를 나갔다 들어오지 않아도 돌아오게 합니다. 2초에 한 번까지이고, `kor_tbt`를 꺼도 돕니다. 공식 무선 모드가 같은 요청을 하게 되면 끕니다 |

- 2.1.2-beta.1까지 NX4 KOR 설정을 바꾼 적이 있으면 `kor_tbt_log`가 켜진 채 남습니다(HMG-API 앱은 설정 하나를 바꿀 때 그 모드의 모든 값을 함께 저장함). 그런 차는 HMG-API 앱에서 꺼 주세요.
- 무선 기능의 설정은 HMG-API 앱의 "Wireless CarPlay + Android Auto"(공식 무선 모드)에 있습니다.
  - `bridge`(Wireless CarPlay)를 끄면 무선 카플레이가 되지 않고 관리 앱이 `bridgeoff`를 보입니다.
  - 계기판·HUD 길안내는 `tbt`입니다. 한국 카플레이 길안내도 이것이 켜져 있어야 합니다(아이폰에 길안내를 받는다고 알리고, 순정 내비가 계기판에 끼어드는 것을 막는 일은 공식 모드가 합니다).
  - 바꾼 뒤에는 HMG-API 앱에서 변경 사항을 적용하고 재부팅합니다.

## 알아 두실 점

### NEMESIS가 깔린 차

- **NX4 KOR를 설치하지 않습니다**(2.1.2부터, [#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75), 2026-11-26 결정). 이 모드는 차 순정 시스템에 부하를 덜 주는 것을 목표로 하므로 NEMESIS와 함께 쓰지 않습니다.
  - USB 설치기는 `/system/xbin/nemesis`가 있으면(HMG-API가 NEMESIS를 알아보는 기준과 같음) 새 설치·업데이트·같은 판 다시 설치를 하지 않고 멈춥니다. HMG-API도 설치·업데이트하지 않습니다. USB 지우기(`UNINSTALL`)는 막지 않습니다.
  - HMG-API 앱으로 모드 zip을 직접 넣었거나 이미 NEMESIS와 함께 쓰던 차에서 관리 앱과 길안내가 멈추지는 않습니다. 업데이트만 받지 못합니다.
- **쓰려면 NEMESIS를 지우고** 내비를 재부팅한 뒤 다시 누릅니다.
  - HMG-API가 있으면 지우지 말고 둔 채 NEMESIS를 지웁니다.
  - 그 HMG-API가 1.1.0-rc.10보다 낮으면 NEMESIS를 지우기 전에 rc.10 이상으로 올리고 두 번 재부팅합니다(아래). `HMGAPI/FORCE`로 설치한 NEMESIS 1.17 차는 반드시 이렇게 하고, rc.9를 거치지 않습니다(HMG-API 1.1.0-rc.10 릴리스 노트, [Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397)).
  - **Android가 뜨지 않는 차에서는 NEMESIS를 지우지 마세요.**
- **NEMESIS가 깔린 차에서 HMG-API를 올릴 때는 이 저장소의 USB를 쓰지 않습니다.** 2.1.2 이후 USB는 멈추고, 2.1.1 이전 USB는 HMG-API를 올린 뒤 NX4 KOR까지 설치합니다. HMG-API [릴리스](https://github.com/Open-HMG/HMG-API/releases)의 다음 중 하나(1.1.0-rc.10 이상)를 씁니다.
  - NEMESIS Manager의 Package Store로 넣는 `hmgapi-<판>-nemesis.zip`
  - USB 묶음 `hmgapi-<판>-usb.zip`
  - update zip(HMG-API 앱 "Check USB updates")

  rc.10 이상(1.1.0 포함)으로 올리는 업데이트는 NEMESIS 1.17에서도 안전합니다. 예전에 `FORCE`로 설치한 차도 NEMESIS가 남긴 순정 파일로 다시 설치합니다.
- ⚠️ **NEMESIS 1.17이 깔린 차에서는 HMG-API를 1.1.0-rc.10 이상으로 올리기 전에 지우지 마세요.** rc.8 이하를 지우면 재부팅 한두 번 뒤 Android가 뜨지 않을 수 있고, `FORCE`로 설치한 차는 rc.9로 올리기만 해도 그렇습니다. 아래 "[HMG-API를 지울 때](#hmg-api를-지울-때)"를 보세요.

### 다른 무선 패키지·모드

- **NEMESIS로 Korea Projection이나 다른 무선·핫스팟 패키지를 설치해 두었다면 먼저 지우세요.** 함께 두면 HMG-API의 프로젝션 AP와 Wi-Fi를 다툽니다(관리 앱 판정 `otherwifi`). 그중 Korea Projection이 있으면 USB 설치기가 멈춥니다(위 "설치" 2). 다른 NEMESIS 패키지와 USB 지우기(`UNINSTALL`)는 막지 않습니다([#13](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/13)).
- 공식 무선 모드와 같은 훅을 `replace`로 거는 다른 HMG-API 모드와도 함께 켤 수 없습니다([#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)).
- 자세한 것은 [`docs/design.md`](docs/design.md) "다른 패키지·모드와 함께 쓸 때"에 있습니다.

### 그 밖

- **휴대폰 핫스팟:** 프로젝션 AP가 켜져 있는 동안에는 내비가 휴대폰 핫스팟(일반 Wi-Fi)에 붙을 수 없습니다. Wi-Fi 칩 하나가 AP 역할을 하기 때문입니다. HMG-API 앱의 "집 Wi-Fi"(Home Wi-Fi)를 켜면 주차한 동안만 HMG-API가 AP를 끄고 집 Wi-Fi에 붙습니다.
- **계기판·HUD 길안내의 한계:** 공식 무선 모드가 폰의 지도 앱이 보내 주는 정보(다음 회전의 종류·방향·남은 거리·도로 이름)까지만 보내서 순정 내비와 똑같지 않습니다. 지하차도·고가차도 구분, 일부 갈림길·회전교차로 모양, 방면 표시는 다르거나 나오지 않을 수 있고, 지도 앱마다 보내는 정보가 다릅니다.
- **순정 OTA 업데이트:** map이 생기기 전(훅이 꺼진 동안)에는 HMG-API가 순정 OTA 업데이트를 막지 못합니다. 펌웨어가 업데이트되면 HMG-API의 시스템 파일이 지워지니, 그때는 HMG-API부터 다시 설치합니다.

## 삭제

> ⚠️ `UNINSTALL-ALL`은 HMG-API까지 지웁니다. 먼저 아래 "[HMG-API를 지울 때](#hmg-api를-지울-때)"를 보세요. NEMESIS 1.17이 깔린 차에서 HMG-API를 1.1.0-rc.10보다 낮은 판으로 지우면 Android가 뜨지 않을 수 있습니다. 그래서 설치기는 rc.10보다 낮은 HMG-API는 지우지 않고 남깁니다.

설치 USB의 `NX4` 폴더에 빈 파일을 만들고 Engineering Mode → USB Copy → DSP → Update OTA를 누릅니다. 지운 뒤 재부팅합니다(모드 없이 남은 기록만 있던 차는 그것만 지우고 재부팅하지 않습니다).

| 만들 파일 | 지우는 것 | 남기는 것 |
|---|---|---|
| `UNINSTALL` | NX4 KOR(`nx4-kor`): HMG-API에서 이 모드를 지우고(관리 앱·서비스가 내려감), 관리 앱이 띄운 설치 대기를 멈추고, 작업 파일(`/data/local/tmp/nx4-kor*`)·기록 폴더(`/data/nx4-kor`)와 HMG-API가 일부러 남기는 이 모드의 기록·설정(`/data/hmgapi/logs/nx4-kor`, `settings/nx4-kor.json`)을 지움. 남은 HMG-API 모드가 없으면 이 차의 map(`state/local-map.json`)도 지움 | HMG-API, 공식 무선 모드 |
| `UNINSTALL-ALL` | 위에 더해 공식 무선 모드와 그 기록·설정, HMG-API(차에 저장된 HMG-API 자신의 삭제 `/data/hmgapi/uninstall.sh --purge`로: 모든 모드의 변경을 순정 백업으로 되돌리고 `/data/hmgapi`까지). 공식 무선 모드나 HMG-API만 남은 차에서도 됨 | 아래 "HMG-API를 남기는 경우"뿐 |

- 2.1.0 이후의 이 모드는 시스템 파일·Wi-Fi 설정을 바꾸지 않아 적용할 것이 없습니다. 공식 무선 모드가 바꾼 순정 파일(카플레이 라이브러리 등)·속성·Wi-Fi 기능 표시는 모두 HMG-API를 통해 바꾼 것이라 순정으로 돌아갑니다.
- 둘 다 지운 뒤 HMG-API가 맡은 파일·설정(`engine status`)에 지운 모드의 몫이 남지 않았는지 확인해 USB의 `NX4/install.log`에 남깁니다. USB 설치기 자신의 기록(`/data/local/tmp/nx4-kor-usb.log`)은 그 `install.log`에 옮긴 뒤 차에서 지웁니다.
- 결과 문구에 지운 것이 차례로 나옵니다(예: "NX4 KOR, 공식 무선 모드, HMG-API를 지웠습니다. 재부팅합니다.").
- **HMG-API를 남기는 경우**(결과 문구 끝에 "HMG-API는 지우지 않았습니다: <까닭>."):
  - HMG-API가 1.1.0-rc.10보다 낮음: 아래 "HMG-API를 지울 때"대로 먼저 올린 뒤 다시 `UNINSTALL-ALL`을 합니다.
  - NX4 KOR와 공식 무선 모드 말고 다른 HMG-API 모드가 있음: 그 모드를 HMG-API 앱에서 먼저 지운 뒤 다시 합니다. 이때 이 차의 map도 남깁니다.
  - 차에 HMG-API의 삭제 스크립트(`/data/hmgapi/uninstall.sh`)가 없음: HMG-API 릴리스 USB로 지웁니다.
  - 앞 단계(모드 지우기·적용)가 실패함: "NX4 KOR 지우기 실패"로 끝나고 HMG-API는 그대로 둡니다. 화면에 HMG-API 앱에서 적용하라는 안내가 나오면 따릅니다.
- 삭제할 때 Wi-Fi를 껐다 켜지 않습니다. 껐다 켜면 Wi-Fi·블루투스 모듈이 다시 시작되어 블루투스 카플레이가 재부팅 전까지 되지 않습니다(원본에서 니로로 확인). 재부팅하면 일반 Wi-Fi가 원래대로 돌아옵니다.
- 관리 앱에는 지우기 버튼을 두지 않습니다([#44](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/44)). HMG-API 앱에서 모드를 지워도 기록·설정 파일만 남고, 그것은 USB `UNINSTALL`이 정리하기 때문입니다.

**HMG-API 앱에서 모드만 지웠거나 HMG-API를 먼저 지웠다면:** 어느 쪽이든 USB `UNINSTALL`로 정리합니다.
- HMG-API 앱에서 모드만 지우면 기록·설정 파일(`/data/nx4-kor`, `/data/local/tmp/nx4-kor*`, `/data/hmgapi/logs/nx4-kor`, `settings/nx4-kor.json`)만 남습니다.
- HMG-API를 먼저 지우면 일반 삭제(`HMGAPI/UNINSTALL`)는 모드 폴더, 꺼 둔 관리 앱, 기록 파일을 남기고, `HMGAPI/UNINSTALL-PURGE`는 기록 파일만 남깁니다. USB `UNINSTALL`은 HMG-API가 없어도 남은 모드 폴더나 USB의 사본으로 되돌리고, 남은 모드 폴더와 관리 앱, 기록 파일도 지웁니다.
- 모드 없이 기록·설정 파일만 남은 차는 `UNINSTALL`이 그것만 지우고 "설치된 모드가 없어 남은 기록만 지웠습니다. 재부팅하지 않아도 됩니다."로 끝납니다.
- NEMESIS 1.17이 깔린 차에서 HMG-API rc.8 이하를 지웠다면 그보다 먼저 [`docs/troubleshooting.md`](docs/troubleshooting.md) "HMG-API를 지운 뒤 Android가 뜨지 않을 때"를 봅니다.

**옛 NX4 KOR 2.0.x를 쓰던 차:** 2.0.x가 바꾼 것(그 판이 켠 핫스팟과 DHCP, 잠갔던 Wi-Fi 설정 파일의 소유자·권한, 순정 핫스팟 저장값, 무선 권한 파일)도 되돌립니다.
- 설치기가 HMG-API에서 그 판을 빼고 되돌리기만 적용한 뒤, 그 판 자신의 삭제(`bin/uninstall.sh`)를 사본으로 돌립니다. 설치 전에 Wi-Fi가 꺼져 있던 차는 다시 끕니다. 계획에 다른 모드의 변경이 섞여 있으면 적용하지 않고 HMG-API 앱에서 적용하라고 안내합니다.
- 2.0.x를 HMG-API 앱에서 지운 차(모드 폴더 없이 `/data/nx4-kor/backup`만 남음)나 2.0.x 위에 2.1.0 이후를 넣은 차(`backup`이 남음)는 USB의 `NX4/legacy-2.0`(2.0.x의 되돌리기 스크립트)으로 되돌립니다. 그 폴더가 없는 USB면 설치기가 기록을 지우지 않고 멈추거나 남겼다고 알리니, 2.0.x 릴리스 USB(`v2.0.4-beta.1`)의 `NX4/UNINSTALL`을 씁니다.
- HMG-API 삭제는 HMG-API를 통해 바꾼 것만 되돌리므로, HMG-API를 먼저 지우면 2.0.x의 Wi-Fi 설정 파일 잠금·순정 핫스팟 저장값·권한 파일이 그대로 남습니다. 그때도 USB `UNINSTALL`로 되돌립니다.

### HMG-API를 지울 때

> ⚠️ **NEMESIS 1.17이 깔린 차에서는 HMG-API를 1.1.0-rc.10 이상으로 올리기 전에 지우지 마세요**([Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397)). 한번 Android가 뜨지 않으면 차주가 되돌리기 어렵습니다. NEMESIS 1.16 이하나 NEMESIS가 없는 차는 해당하지 않습니다.

1. NEMESIS 1.17이 깔린 차는 먼저 HMG-API 판을 봅니다(관리 앱 "자세히" 표의 HMG-API 칸이나 HMG-API 앱). 1.1.0-rc.10보다 낮으면 HMG-API 릴리스로 rc.10 이상으로 올리고 두 번 재부팅합니다(위 "[NEMESIS가 깔린 차](#nemesis가-깔린-차)"). 지울 때 도는 것은 그 HMG-API를 설치할 때 저장해 둔 삭제라서, 새 판 USB로 지워도 차에 든 판의 삭제가 돕니다. 그래서 **먼저 올린 뒤** 지웁니다. 이 USB의 `UNINSTALL-ALL`은 rc.10보다 낮은 HMG-API를 지우지 않고 남깁니다.
2. **NX4 KOR를 먼저**(위 `UNINSTALL`), **HMG-API를 나중에** 지웁니다. 이 USB의 `NX4/UNINSTALL-ALL`은 이 차례로 한 번에 지웁니다.
3. HMG-API만 따로 지울 때는 HMG-API 릴리스의 `hmgapi-<판>-usb.zip`을 따로 풀고 `HMGAPI` 폴더에 빈 파일을 만들어 Update OTA를 누릅니다. 이 저장소의 USB는 맨 위 설치기가 NX4 KOR 것이라 `HMGAPI/UNINSTALL`을 읽지 않습니다.
   - `UNINSTALL`: 모드 파일·설정을 남기고 모드 앱을 꺼 두기만 합니다.
   - `UNINSTALL-PURGE`: 모두 지웁니다(`NX4/UNINSTALL-ALL`의 HMG-API 지우기와 같음).

까닭, 이미 지웠을 때 할 일, NEMESIS도 지우는 차의 차례는 [`docs/troubleshooting.md`](docs/troubleshooting.md) "[HMG-API를 지우기 전에(NEMESIS 1.17)](docs/troubleshooting.md#hmg-api를-지우기-전에nemesis-117)"와 "HMG-API를 지운 뒤 Android가 뜨지 않을 때"에 있습니다.

## 무엇으로 되어 있나

한국 현대·기아 내비(Gen5W 헤드유닛)는 Wi-Fi 칩을 켜지 않아 무선 카플레이와 무선 안드로이드 오토를 쓸 수 없습니다. NX4 KOR는 2.1.0부터 다음 셋으로 이 일을 합니다([#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38)).

| 구성 | 하는 일 |
|---|---|
| [HMG-API](https://github.com/Open-HMG/HMG-API)(1.1.0 이상) | 훅, 이 차의 map, 순정 핫스팟 기능, 무선 연결용 Wi-Fi(프로젝션 AP). 프로젝션 AP는 공식 무선 모드가 `"wifi": {"projection": true}`로 요청합니다 |
| [공식 무선 모드](https://github.com/Open-HMG/hmgapi-wireless-cp-aa) `wireless-carplay-aa`(2.2.0 이상) | 무선 카플레이·안드로이드 오토 훅, 계기판·HUD 길안내. 고치지 않고, NX4에는 "Install anyway"(`--any-car`)로 넣습니다 |
| 이 저장소의 NX4 추가분 | 아래 표 |

| 이 저장소가 더하는 것 | 하는 일 |
|---|---|
| USB 설치기(`usb/troubleShooter`) | HMG-API 설치·업데이트, 공식 무선 모드 설치, NX4 map 만들기·확인, 적용, 옛 2.0.x 되돌리기, 지우기 |
| 관리 앱 "NX4 KOR"(`io.github.jayparklab.nx4kor`) | 설치 진행·판정 화면, [무선 다시 붙이기], [지금 재부팅], USB 진단 기록 수집. 앱 메뉴에 타일이 생깁니다 |
| HMG-API 모드 `nx4-kor` | 관리 앱과 그 서비스, Wi-Fi 칩이 없는 차에서 HMG-API의 Wi-Fi 다시 켜기(30초마다)를 멈추는 `nochip`, 동글 서비스, 아래 한국 카플레이 길안내 훅. 시스템 파일·Wi-Fi 설정을 바꾸지 않습니다 |
| 한국 카플레이 길안내(`hooks/`, [#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)) | 공식 무선 모드는 자기 아이콘 표에 없는 안내(차선 유지, 각도 없는 "약간 좌회전" 등)를 계기판에 보내지 않아, 앞 안내(예: 좌회전 0 m)에서 멈출 수 있습니다. 이 모드가 모든 안내에 화살표를 주고 1초마다 다시 보내, 공식 모드가 보내는 값을 그것으로 바꿉니다. Korea Projection의 보정이 바탕이고, 아이콘·차선 그림·다시 보내기는 새로 썼습니다([#146](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/146)). 함께 하는 일: 곧 회전 거리 게이지([#96](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/96)), 카플레이 채널 넘기기 다시 부르기([#131](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/131)), 카플레이 차선([#90](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/90)), 카플레이 그림 멈춤 복구([#122](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/122)) |
| USB Wi-Fi 동글 드라이버(`drivers/`, [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)) | Wi-Fi 부품이 없는 차를 위한 RTL8831BU·RTL88x2BU 드라이버 |

- 공식 모드와 같은 훅 지점은 `change`·`observe`로만 겁니다(`replace` 둘은 함께 켜지지 않음, [#17](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/17)). 한국 맞춤을 더 넣는다면 이 저장소의 모드에 넣습니다.
- NX4 map은 HMG-API에도 이 모드에도 없습니다. HMG-API가 그 차의 파일로 map을 만들고(`engine map-car --write`) 차에서 확인한(`verify-map`) 뒤에만 훅이 켜지고, map은 `state/local-map.json`에 둡니다.
- 설계는 [`docs/design.md`](docs/design.md), 처리 흐름 그림은 [`docs/flow.md`](docs/flow.md)에 있습니다.

| 이름 | 값 |
|---|---|
| HMG-API 모드 id | `nx4-kor` (HMG-API 앱 목록 이름 "NX4 KOR: Tucson NX4 (Korea)") |
| 관리 앱 | "NX4 KOR", 패키지 `io.github.jayparklab.nx4kor` |
| USB 폴더 | `NX4/` |
| 차 안 기록 | `/data/nx4-kor` (관리 앱의 [지금 재부팅]·[무선 다시 붙이기] 기록 `logs/ap.log`) |
| 차 안 작업 폴더·상태 파일 | `/data/local/tmp/nx4-kor`, `/data/local/tmp/nx4-kor-*.txt` |
| HMG-API 기록 | 프로젝션 AP `/data/hmgapi/logs/hmgapi/wifi.log`, 모드·훅은 HMG-API 앱의 Logs 탭. adb가 없으면 USB 진단 기록의 `logs/`에 함께 모입니다 |

### 원본과 다른 점

이 저장소는 [StopDragon/korea-projection](https://github.com/StopDragon/korea-projection)의 포크입니다.

- **HMG-API와 공식 무선 모드 위에 관리 앱을 얹습니다.** 원본은 NEMESIS 패키지이고, 한국 차 빌드 무선 모드(`wireless-carplay-aa`)를 HMG-API에 따로 설치합니다. 이 저장소는 무선을 HMG-API와 공식 무선 모드(고치지 않음)에 맡기고, Engineering Mode의 USB 설치(DSP Update OTA)로 설치·업데이트·삭제합니다.
- **투싼 NX4 전용입니다.** 다른 차의 map·패치 세트·차 목록을 뺐습니다.
- **HMG-API 1.1.0 정식판 이상에 맞췄습니다.** 이 차의 map은 HMG-API가 차에서 만듭니다.
- **제보 기능을 뺐습니다.** 제보 파일, QR, 이슈 자동 분류가 없습니다.

## 만들기와 테스트

| 위치 | 내용 |
|---|---|
| `mod/` | HMG-API 모드 그대로: `mod.json`, `settings.json`, 서비스·공용 함수(`svc/`), 상태·삭제(`bin/`), 삭제 전 정리(`scripts/`), 앱 메뉴 타일 그림(`icons/`) |
| `hooks/` | 한국 카플레이 길안내(`hooks.jar`) 소스(`src/`)와 컴파일용 DiPO iAP2 스텁(`stubs/`). `scripts/build-hooks.sh`가 만들고 `build.sh`가 모드에 넣습니다 |
| `art/` | 앱 메뉴 타일 모양의 원본(`tile.svg`). `mod/icons/`의 그림 넷은 이것을 HMG-API `tools/mkicon.sh`로 만든 것입니다 |
| `app/` | 관리 앱 소스 |
| `usb/` | USB 설치기(`troubleShooter`)와 USB 안내(`README.txt`) |
| `scripts/` | `build-app.sh`(관리 앱), `build-hooks.sh`(`hooks.jar`), `build.sh`(서명한 모드 zip과 USB 묶음), `build-driver.sh`(USB Wi-Fi 동글 드라이버, Docker), `driver-source.sh`(그 대응 소스 묶음, 릴리스 자산), `qemu-dongle-test.sh`(QEMU에서 동글 테스트) |
| `drivers/` | USB Wi-Fi 동글 드라이버의 패치·빌드 방법(GPL-2.0, [#48](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/48)). 안내는 [`drivers/README.md`](drivers/README.md) |
| `docs/design.md` | 설계와 차에서 확인할 것 |
| `docs/flow.md` | 설치부터 무선 연결·관리 앱·지우기까지의 처리 흐름 그림(mermaid) |
| `docs/hook-map.md` | NX4 훅 맵: 무엇으로 이뤄졌고 어디에 훅을 걸 수 있는지 |
| `docs/troubleshooting.md` | 차에서 설치하다 문제가 생길 때 |
| `docs/emulator-test.md` | 에뮬레이터에서 관리 앱 테스트 |
| `docs/qemu-dongle-test.md` | QEMU에서 USB Wi-Fi 동글 테스트(PC에 꽂은 동글로 우리 드라이버·패치) |
| `docs/development.md` | 개발 기본 규칙(성능: 모든 로직은 성능 문제가 없을지 따져서 만들기, 테스트: 돌리기, 영역 파일의 모습·코드 경로와 영역 표·만들 때 지킬 규칙과 그것을 지키게 하는 검사) |
| `docs/glossary.md` | 용어(관리 앱, 테스트) |
| `docs/git-flow.md` | 브랜치 전략(Git Flow) |
| [GitHub 이슈](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues) | 정하지 않은 것(라벨 `결정 필요`), 차에서 확인할 일(`차 확인`), 릴리스 일(`릴리스`) |
| `docs/release.md` | 태그로 도는 배포(GitHub Actions)와 배포 키 |
| `tests/` | PC 테스트(입구 `mod-test.sh`, 공통 `lib.sh`, 영역 파일 `mod/<영역>.sh`, 테스트 규칙 검사 `tools/test-rules.py`), 에뮬레이터 테스트 스크립트(`emu/`), QEMU 동글 테스트의 게스트 쪽(`qemu/`) |

**만들기**

저장소 밖 경로(Android SDK, 서명 키, HMG-API 소스)는 코드에 기본값이 없습니다. `.env.example`을 `.env.local`로 복사해 채웁니다(`.env.local`은 git에 넣지 않습니다). 명령 앞에 준 값이 `.env.local`보다 앞섭니다.

```sh
cp .env.example .env.local   # ANDROID_HOME, NX4_APP_KEYS, HMGAPI_SRC, NX4_MOD_KEY 채우기

# 1. 관리 앱(Android SDK build-tools와 android-19 필요) → mod/app/NX4KOR.apk
#    NX4_APP_KEYS 폴더에 키가 없으면 처음에 만듭니다. 그 폴더는 따로 백업합니다
sh scripts/build-app.sh

# 2. 모드 작성자 키(처음 한 번, 저장소 밖에 보관. 업데이트도 같은 키로 서명해야 HMG-API가 받습니다)
cd <HMGAPI_SRC에 적은 HMG-API 소스>
mkdir -p out/engine-host
javac --release 8 -d out/engine-host core/runtime/java/hmgapi/engine/*.java
java -cp out/engine-host hmgapi.engine.Signing keygen <NX4_MOD_KEY에 적은 경로>

# 3. 묶음(결과: out/hmgapi-nx4-kor-버전.zip, out/hmgapi-nx4-kor-버전-usb.zip)
#    busybox는 Alpine 저장소에서 받아 넣습니다(scripts/fetch-busybox.sh, 인터넷 필요. NOTICE.md의 SHA-256과 같을 때만).
#    단 mod/bin/busybox가 있으면 그것을 확인 없이 먼저 씁니다. 예전에 둔 것이 있으면 지우고 만듭니다(docs/release.md "busybox")
#    공식 무선 모드 zip은 공식 릴리스에서 받아 넣습니다(scripts/fetch-wireless.sh, 인터넷 필요. 고정한 판, NOTICE.md의 SHA-256과 같을 때만).
#    인터넷 없이 만들 때는 받아 둔 파일을 .env.local의 NX4_WIRELESS_ZIP으로 가리킵니다
#    hooks.jar(한국 카플레이 길안내)는 build.sh가 scripts/build-hooks.sh로 만듭니다(ANDROID_HOME과 HMGAPI_SRC 필요)
#    선택: .env.local에 HMGAPI_USB_ZIP(hmgapi-버전-usb.zip)
sh scripts/build.sh

# 앱 메뉴 타일 그림을 바꿀 때만(ImageMagick 필요): art/tile.svg → mod/icons/의 순정 꼴 그림 넷.
# 관리 앱 아이콘도 같은 그림(낮·밤)으로 둡니다(tests/mod-test.sh가 같은지 봅니다).
# 지금 그림은 HMG-API rc.4 mkicon.sh와 ImageMagick 7.1.2(librsvg 없음, 내장 SVG 렌더러)로 만들었습니다.
# ImageMagick 판이 다르거나 librsvg가 있으면 모양을 바꾸지 않아도 PNG가 조금 달라질 수 있으니, 모양을 바꿀 때만 다시 만듭니다
sh <HMGAPI_SRC에 적은 HMG-API 소스>/tools/mkicon.sh art/tile.svg mod/icons
cp mod/icons/icon.png app/res/drawable-hdpi/ic_launcher.png
cp mod/icons/icon_night.png app/res/drawable-night-hdpi/ic_launcher.png
```

판 번호는 베타에 꼬리를 붙이고(`2.2.0-beta.1` 등) 정식에서 뗍니다([`docs/git-flow.md`](docs/git-flow.md) 규칙 4).

**PC 테스트**

- `sh tests/mod-test.sh`: 모든 영역을 돌립니다. 영역 목록과 하는 일은 `sh tests/mod-test.sh --list`입니다. 고치는 중에는 `sh tests/mod-test.sh status dongle`처럼 고른 영역만 돌려도 되고, 리뷰·합치기 전에는 모든 영역을 돌립니다. 끝 줄은 "모두 통과(ok N개)" 또는 "실패 N개(ok M개)"입니다.
- `HMGAPI_SRC`(HMG-API v1.1.0 이상 소스)를 주면 빌드와 HMG-API 엔진의 설치·계획·지우기까지 봅니다. `ANDROID_HOME`도 있으면 `hooks.jar`를 진짜로 만들어 계기판·HUD에 보내는 것까지 봅니다. 없으면 그 영역을 건너뜁니다.
- 돌리는 법과 옵션(`NX4_TEST_JOBS`, `--each`, `NX4_TEST_ORDER=shuffle`, `KEEP=1`), 테스트를 더하거나 고칠 때의 규칙은 [`docs/development.md`](docs/development.md) "테스트"에 있습니다. `static` 영역이 규칙을 어긴 꼴을 찾아 실패로 알립니다.

**에뮬레이터 테스트:** 관리 앱을 1920x720 에뮬레이터에 띄워 상태별 화면과 [지금 재부팅] 흐름을 봅니다. 준비와 순서는 [`docs/emulator-test.md`](docs/emulator-test.md).

**QEMU 동글 테스트:** PC에 꽂은 USB Wi-Fi 동글을 QEMU 가상 머신(같은 판 3.18.24 커널)으로 넘겨, 우리 드라이버·패치로 드라이버 올리기, 채널 표, 2.4GHz·5GHz AP, 뽑기를 봅니다(`sh scripts/qemu-dongle-test.sh`). 준비와 결과는 [`docs/qemu-dongle-test.md`](docs/qemu-dongle-test.md).

## 지난 판

| 판 | 내용 |
|---|---|
| 2.1.2(2026-11-27) | 2.1.1에 한국 카플레이 계기판·HUD 길안내([#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)), Wi-Fi 칩이 없는 내비에서 HMG-API의 Wi-Fi 다시 켜기 멈춤, NEMESIS가 깔린 차에서 설치하지 않음([#75](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/75)), 관리 앱 정리를 더한 판 |
| 2.1.1(2026-11-26) | 2.1.0에 HMG-API 1.1.0-rc.10과 NEMESIS 1.17 경고를 더한 판 |
| 2.1.0(2026-11-25) | 태그(`v2.1.0`)만 있고 릴리스 묶음은 없습니다. 묶음을 만들기 전에 HMG-API가 rc.8 릴리스를 지워, 빌드가 HMG-API USB 묶음을 받지 못하고 멈췄습니다(배포 키는 쓰이지 않음) |
| 2.0.x | 정식으로 내지 않고 끝냈습니다. 베타 묶음(`v2.0.0-beta.*`~`v2.0.4-beta.1`)은 릴리스에 그대로 둡니다 |

**2.1.0 구조로 바꾼 것**([#38](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/38)):
- 뺀 것: 한국 포크 무선 모드 2.4.5(`hooks.jar`·레시피·`libleafiaaac.so`·`patches.json`·`settings.json`과 저장소의 `wireless/`), 순정 칩용 핫스팟 서비스(서비스 `ap`, `svc/hotspot.sh`의 핫스팟·칩 깨우기·Wi-Fi 잠금·자동 설정). 2.0.x는 공식 무선 모드와 함께 설 수 없습니다(`conflicts`).
- 2.0.x의 `nx4-kor` 설정(`tbt_fit`, `aa_ready_resend`, `aa_name_hold`, `star_popup_skip` 등 한국 포크 기능)은 없어졌습니다. `tbt_fit`에 해당하는 카플레이 보정은 `kor_tbt`로 다시 넣었고([#67](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/67)), 나머지는 넣지 않기로 했습니다([#64](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/64), 2026-11-30).
- 첫 차 기록(2026-11-25, 2.1.0-beta.3, NX4HEV 260902, [#23](https://github.com/jay-park-lab/hmgapi-nx4-kor/issues/23#issuecomment-7157758896)): USB 설치기(HMG-API rc.7에서 rc.8로 올리기, 옛 2.0.x 되돌리기, 공식 무선 모드 설치), map 확인(훅 지점 393/393), 적용, 관리 앱과 [지금 재부팅], 재부팅 뒤 HMG-API 훅과 공식 모드 훅 켜짐, 진단 기록이 동작했습니다. 이 차는 Wi-Fi 부품이 없어 관리 앱 판정이 "켜는 중"(`apwait`) 뒤 "부품 없음"(`nowifipart`)으로 바뀌었고(HMG-API도 `wifi_chip=false`), 무선은 2.2.0의 동글로 동작했습니다.

**USB 묶음에 함께 넣은 HMG-API·공식 무선 모드:**

| NX4 KOR 판 | 함께 넣은 판 | 요구하는 최소 판 |
|---|---|---|
| 2.2.0-beta.4~ | HMG-API 1.1.0, 공식 무선 모드 2.2.0 | 2.2.0부터 HMG-API 1.1.0, 공식 무선 모드 2.2.0 |
| 2.1.1~2.2.0-beta.3 | HMG-API 1.1.0-rc.10, 공식 무선 모드 2.2.0-rc.9 | HMG-API rc.10, 공식 무선 모드 2.2.0-rc.9 |
| 2.1.0 | HMG-API rc.8. NEMESIS 1.17이 먼저 깔린 차에는 설치되지 않았습니다("isn't a known stock build") | HMG-API rc.8 |
| 2.0.0-beta.3~2.0.4-beta.1 | HMG-API 1.1.0-rc.7, 공식 무선 모드 없음 | - |
| 2.0.0-beta.1 | HMG-API 없음(`v2.0.0-beta.2`는 빌드가 멈춰 릴리스가 없음) | - |

- 2.2.0에서 HMG-API 1.1.0 이상으로 올렸습니다(2026-11-30 사용자 결정). HMG-API 1.1.0과 공식 무선 모드 2.2.0이 정식으로 나왔고, 공식 무선 모드 2.2.0이 HMG-API 1.1.0 이상을 요구합니다. 1.1.0은 rc.10과 같은 코드입니다.
- 2.1.1~2.1.2에서 rc.10을 정했던 까닭은 둘입니다([Open-HMG/HMG-API#397](https://github.com/Open-HMG/HMG-API/issues/397)). rc.8 이하는 NEMESIS 1.17에서 지우면 Android가 뜨지 않을 수 있고, rc.9는 `FORCE`로 설치한 NEMESIS 1.17 차를 올리면 Android가 뜨지 않습니다.
- 2.1.0 때 이 README는 NEMESIS 1.17 차에 `HMGAPI/FORCE`를 쓰라고 안내했습니다. 그렇게 설치한 차는 1.1.0-rc.9로 올리지 마세요. HMG-API rc.10 이상이 NEMESIS가 남긴 순정 파일로 다시 설치해 고칩니다(위 "[NEMESIS가 깔린 차](#nemesis가-깔린-차)").

## 라이선스

[GNU AGPL-3.0](LICENSE). 원본, HMG-API와 같은 라이선스입니다. 제조사 파일은 넣지 않습니다.

- 다른 프로젝트에서 가져온 부분과 원저작권, 이 저장소에서 바꾼 것은 [`NOTICE.md`](NOTICE.md)에 있습니다.
- 모드에 함께 넣는 `bin/busybox`는 별개 프로그램이며 **GPL-2.0**입니다. 출처와 대응 소스는 [`NOTICE.md`](NOTICE.md#busybox-gpl-20)에 있습니다.
- 모드에 함께 넣는 USB Wi-Fi 동글 드라이버(`drivers/<드라이버>/bcmdhd.ko`)와 그 패치·빌드 스크립트(`drivers/`)는 **GPL-2.0**입니다. 출처는 [`NOTICE.md`](NOTICE.md#usb-wi-fi-동글-드라이버-drivers-gpl-20)에, 대응 소스 묶음은 판마다 릴리스 자산 `hmgapi-nx4-kor-<판>-driver-source.tar.gz`로 냅니다.

## 바탕이 된 프로젝트

- [Korea Projection](https://github.com/StopDragon/korea-projection) — StopDragon (원본)
- [HMG-API](https://github.com/Open-HMG/HMG-API) — VysseCodes
- [Wireless CarPlay + Android Auto](https://github.com/Open-HMG/hmgapi-wireless-cp-aa) — VysseCodes (HMG-API 공식 무선 모드. 2.1.0부터 이것을 고치지 않고 따로 설치해 씀)
