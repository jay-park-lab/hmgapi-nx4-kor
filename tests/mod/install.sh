#!/bin/sh
# tests/mod/install.sh: USB 설치기(usb/troubleShooter)와 launch.sh·uninstall.sh(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh install
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin install
part "d launch.sh·uninstall.sh"
# --- launch.sh(이 모드의 서비스는 이것 하나) ---
rm -f $T/stublog
(env -u NX4_APP PATH=$P0 HMGAPI_MOD_DIR=$F NX4_ROOT=$T/kp sh $F/svc/launch.sh) > $T/l.out 2>&1
check "launch.sh: bin/status.sh를 모드 위치로 돌림(NX4_APLOG로 ap.log 위치를 넘김), 기록 폴더만 만듦(backup 없음)" \
  'grep -q "^bin/status.sh NX4_APP=$F APP=$F BK=$T/kp/backup APLOG=$T/kp/logs/ap.log NX4_UPDATE= NX4_APLOG=$T/kp/logs/ap.log" $T/stublog && [ -d $T/kp/logs ] && [ ! -d $T/kp/backup ]'

# --- uninstall.sh ---
ur() { (env -u NX4_APP PATH=$P0 HMGDATA=$HD NX4_ROOT=$T/kp sh $1/bin/uninstall.sh $2) > $T/u.out 2>&1; echo $? > $T/u.rc; }
mkdir -p $HD/mods; rm -rf $HD/mods/nx4-kor; cp -R $F $HD/mods/nx4-kor; I=$HD/mods/nx4-kor
mkdir -p $T/kp/logs; : > $T/calls; rm -f $T/stublog
ur $I --update
check "uninstall.sh --update: preun.sh를 NX4_UPDATE=1로(업데이트 갈래), 모드·기록 폴더는 지우지 않음, 서비스를 멈추지 않음(ap 서비스 없음)" \
  'grep -q "^scripts/preun.sh NX4_APP=$I .*NX4_UPDATE=1" $T/stublog && ! grep -q "engine remove" $T/calls && ! grep -q "service-stop" $T/calls && [ -d $I ] && [ -d $T/kp ] && [ "$(cat $T/u.rc)" = 0 ]'
: > $T/calls; rm -f $T/stublog
ur $I
check "uninstall.sh: preun.sh(삭제 갈래, HMG-API에서 모드를 뺌) → /data/nx4-kor 지움" \
  'grep -q "^scripts/preun.sh NX4_APP=$I .*NX4_UPDATE= " $T/stublog && grep -qx "hmgapid engine remove nx4-kor" $T/calls && [ ! -d $I ] && [ ! -d $T/kp ] && [ "$(cat $T/u.rc)" = 0 ]'
# preun.sh가 모드를 빼지 못했으면(HMG-API 앱에서 지워야 함) 실패로 끝내고 알림
cp -R $F $I; printf '#!/bin/sh\nexit 0\n' > $I/scripts/preun.sh; mkdir -p $T/kp; : > $T/calls
ur $I
check "uninstall.sh: 모드가 HMG-API에 남았으면 실패(1)로 끝내고 HMG-API 앱에서 지우라고 알림(적용할 것은 없음)" '[ "$(cat $T/u.rc)" = 1 ] && grep -q "HMG-API 앱에서 NX4 KOR를 지워 주세요" $T/u.out && ! grep -q "적용해 주세요" $T/u.out'
rm -rf $I
# HMG-API를 먼저 지운 경우(hmgapid 명령·installed.txt 없음): preun.sh는 그대로 돌리고, 남은 모드 폴더를 직접 지우고, 앱은 pm으로 지움
cp -R $F $I; mkdir -p $T/kp; : > $T/calls; rm -f $T/stublog
(env -u NX4_APP PATH=$P0 HMGAPID=$T/nohmgapid HMGDATA=$HD NX4_ROOT=$T/kp sh $I/bin/uninstall.sh) > $T/u.out 2>&1; echo $? > $T/u.rc
check "uninstall.sh: HMG-API를 먼저 지웠으면 preun.sh로 되돌리고, 남은 모드 폴더·앱(pm)을 직접 지움" \
  '[ "$(cat $T/u.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$I .*NX4_UPDATE= " $T/stublog && grep -qx "pm uninstall io.github.jayparklab.nx4kor" $T/calls && [ ! -d $I ] && [ ! -d $T/kp ] && grep -q "HMG-API가 먼저 지워져" $T/u.out'
# 2.0.x의 백업(backup/: Wi-Fi 잠금·순정 AP 저장값을 되돌릴 기록)이 남은 차: 그 폴더만 남기고 2.0.x USB로 되돌리라고 알림(PR #50 리뷰 2)
rm -rf $I; cp -R $F $I; mkdir -p $T/kp/backup $T/kp/logs; echo orig > $T/kp/backup/wpaconf.orig; : > $T/kp/logs/ap.log; : > $T/calls; rm -f $T/stublog
ur $I
check "uninstall.sh: 2.0.x 백업(backup/)이 있으면 그것만 남기고(기록 그대로) 나머지를 지우고, 2.0.x USB의 UNINSTALL로 되돌리라고 알림" \
  '[ "$(cat $T/u.rc)" = 0 ] && grep -qx orig $T/kp/backup/wpaconf.orig && [ ! -d $T/kp/logs ] && [ ! -d $I ] && grep -q "백업 폴더($T/kp/backup)는 지우지 않았습니다" $T/u.out && grep -q "2.0.x USB(v2.0.4-beta.1) 또는 NX4 KOR 2.1.0 이후 USB의 UNINSTALL" $T/u.out' || cat $T/u.out
rm -rf $I $T/kp

part "e1 설치기: 판 확인·설치 차례"
# --- troubleShooter(USB 설치기) ---
# 2.1.0: HMG-API 쪽 일(옛 2.0.x 정리, 공식 무선 모드 --any-car, nx4-kor, 이 차의 map 만들기·확인, 계획 확인 뒤 적용)을 설치기가 모두 한다
mkstick
rm -rf $HD/mods/nx4-kor $R/data/nx4-kor
pset plan-new; mapnew
ts $T/nostick
check "USB 설치기: NX4 폴더가 없으면 아무것도 하지 않음" '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "NX4 폴더가 없습니다" $T/ts.out && [ ! -s $T/calls ]'
mv $HD $T/hd.away
rm -rf $K/diag; : > $T/app-ready
ts $U
check "USB 설치기: HMG-API가 없으면 멈춤(설치 안 함, 진행 기록 없음)" '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API가 없습니다" $T/ts.out && ! grep -q "engine install" $T/calls && [ ! -f $PG ]'
check "설치기는 진단을 실행하지 않음" '! grep -q DiagActivity $T/calls && [ ! -d $K/diag ]'
rm -f $T/app-ready
mkdir -p $K/hmgapi $U/HMGAPI/install/payload; echo "# hmg-api" > $K/hmgapi/troubleShooter
ts $U
check "USB 설치기: HMG-API가 없고 같은 스틱에 HMG-API 설치기가 있으면 그것으로 넘김" '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "HMG-API 설치기로 넘김" $T/ts.out'
rm -rf $K/hmgapi $U/HMGAPI; mv $T/hd.away $HD
# 판 비교(HMG-API Version과 같은 규칙): 설치기의 vlt·hmg_meets만 꺼내, 구문 검사처럼 차의 셸(mksh)과 ksh·dash 중 있는 것마다 돌린다
sed -n '/^vlt() {/,/^}/p;/^hmg_meets() {/,/^}/p' $B/usb/troubleShooter > $T/vlt.sh
for VSH in $KSHS; do
  vcase() { $VSH -c '. "$1"; "$2" "$3" "$4"; echo $?' x $T/vlt.sh "$@"; }
  check "USB 설치기 판 비교($(basename $VSH)): 1.0.2 < 1.1.0-rc.3 < 1.1.0-rc.4 < 1.1.0-rc.10 < 1.1.0, beta < rc, 1.2.0-beta.1 > 1.1.0-rc.4" \
    '[ "$(vcase vlt 1.0.2 1.1.0-rc.3)$(vcase vlt 1.1.0-rc.3 1.1.0-rc.4)$(vcase vlt 1.1.0-rc.4 1.1.0-rc.10)$(vcase vlt 1.1.0-rc.10 1.1.0)$(vcase vlt 1.1.0-beta.9 1.1.0-rc.1)" = 00000 ] && [ "$(vcase vlt 1.1.0-rc.4 1.1.0-rc.4)$(vcase vlt 1.1.0 1.1.0-rc.10)$(vcase vlt 1.2.0-beta.1 1.1.0-rc.4)$(vcase vlt 1.1 1.1.0)" = 1111 ] && [ "$(vcase vlt 1.1.0-dev 1.1.0-rc)" = 2 ]'
  check "USB 설치기 판 비교($(basename $VSH)): 최소 판에 꼬리가 없으면 그 판의 rc도 채움(1.1.0-rc.1은 >=1.1.0), 꼬리가 있으면 꼬리까지 봄" \
    '[ "$(vcase hmg_meets 1.1.0-rc.1 1.1.0)$(vcase hmg_meets 1.1.0-rc.4 1.1.0-rc.4)$(vcase hmg_meets 1.1.0 1.1.0-rc.4)" = 000 ] && [ "$(vcase hmg_meets 1.0.9 1.1.0)$(vcase hmg_meets 1.1.0-rc.3 1.1.0-rc.4)" = 11 ]'
done
# 계획 읽기(plan_check): 설치기의 함수만 꺼내 차의 셸마다 돌린다. 줄의 모드 목록이 우리 두 모드뿐인지(한 파일을 함께 바꾸는 "[a, b]" 포함)
mkpc
printf 'change   /x [nx4-kor, other-mod] -> 1   [restart the head unit]\n' > $T/pc-mixed
printf 'restore  /system/lib/libleafiaaac.so (stock)\nsetting  persist.sys.iap2.wifi back to stock\nunbind   /system/x (stock again)\n' > $T/pc-revert
printf 'hooks are off on this car (no map): mods apply without their hooks\n' > $T/pc-hooksoff
printf 'something new  [nx4-kor]\n' > $T/pc-unknown
# 2.0.4-beta.1 차(NX4HEV, HMG-API rc.7)의 실제 plan.txt(PR #49 표본). 옛 설치기는 "home Wi-Fi  off"·"network  …"를 변경으로 봐 적용하지 않았다
cat > $T/pc-rc7car <<'P'
same     /system/etc/permissions/com.hkmc.software.connectivity.androidauto_wireless.xml [nx4-kor]
same     /system/etc/permissions/com.hkmc.software.connectivity.carplay_wireless.xml [nx4-kor]
same     /system/etc/permissions/com.hkmc.software.wifihotspot.xml [nx4-kor]
same     /system/lib/libleafiaaac.so [nx4-kor]
same     /system/onebin/nx4hev_kr/featurexml.cfg [nx4-kor]
same     setting prop/persist.iap2.iden.wireless = t [nx4-kor]
same     setting prop/persist.ium.support = carplay [nx4-kor]
same     setting prop/persist.sys.iap2.wifi = t [nx4-kor]
app      io.github.jayparklab.nx4kor (app/NX4KOR.apk) [nx4-kor]
service  nx4-kor/ap as root, at android, restarted if it stops [nx4-kor]
service  nx4-kor/launch as root, at manual [nx4-kor]
home Wi-Fi  off
network  no cellular [nx4-kor]
P
# rc.8 설명 줄 머리 표본(PR #49: ModRuntime·Projection·HomeWifi·Network가 내는 꼴, 공식 무선 모드의 wifi·방화벽 줄 포함)
cat > $T/pc-rc8desc <<'P'
same     /system/etc/permissions/com.hkmc.software.connectivity.carplay_wireless.xml [nx4-kor]
app      io.github.jayparklab.nx4kor (app/NX4KOR.apk) [nx4-kor]
event    park -> runs svc/park.sh as root (30 s at most); its apps and hooks hear it [nx4-kor]
vehicle  reads speed, gear [nx4-kor]
vehicle  may seat_heat (park only) [nx4-kor]
driving  io.github.jayparklab.nx4kor/.StatusActivity closes while the car's driving restriction is on [nx4-kor]
panel    "NX4" (io.github.jayparklab.nx4kor/.Widget) in the side panel [nx4-kor]
projection Android Auto density 160 [wireless-carplay-aa]
projection events to its apps [nx4-kor]
network  firewall filter input: accept tcp port 40515 in hotspot to hotspot (IPv4, 1 rule) (when settings.aa_firewall) [wireless-carplay-aa]
button   star short -> opens io.github.jayparklab.nx4kor/.StatusActivity [nx4-kor]
home Wi-Fi  on: while the car is off, the hotspot off and the car's Wi-Fi client on the saved networks
wifi     the projection AP up from boot, once each boot, unless a Wi-Fi client is on [wireless-carplay-aa]
network  home Wi-Fi only (no cellular) [nx4-kor]
network  no cellular (home Wi-Fi is off) [wireless-carplay-aa]
P
{ cat $T/pc-rc8desc; echo 'change   /system/etc/permissions/x.xml [nx4-kor] -> 1   [restart the head unit]'; } > $T/pc-rc8chg
printf 'hooks    wireless-carplay-aa won'"'"'t load: hook point dipo.x isn'"'"'t mapped on this car\n' > $T/pc-wontload
for VSH in $KSHS; do
  pcase() { $VSH -c 'MOD=nx4-kor; WMOD=wireless-carplay-aa; REMOVED=$4; . "$1"; plan_check "$2" "$3"; echo "$P_TODO:$P_WHY"' x $T/pc.sh "$@"; }
  check "USB 설치기 계획 읽기($(basename $VSH)): 우리 두 모드의 변경은 적용(final), rc.8 설명 줄·same만 있으면 할 일 없음, 다른 모드가 섞인 줄은 막음" \
    '[ "$(pcase $T/plan-new final 0)" = "1:" ] && [ "$(pcase $T/plan-same final 0)" = "0:" ] && [ "$(pcase $T/pc-mixed final 0)" = "1:other" ] && [ "$(pcase $T/pc-mixed pre 0)" = "1:other" ]'
  check "USB 설치기 계획 읽기($(basename $VSH)): 되돌리기는 이번에 모드를 지웠을 때만(final), 지우기(revert)는 되돌리기만, 훅이 꺼지면 final만 막음, 모르는 줄은 pre만 넘김" \
    '[ "$(pcase $T/pc-revert final 0)" = "1:other" ] && [ "$(pcase $T/pc-revert final 1)" = "1:" ] && [ "$(pcase $T/pc-revert revert 0)" = "1:" ] && [ "$(pcase $T/plan-new revert 0)" = "1:other" ] && [ "$(pcase $T/pc-hooksoff final 0)" = "0:hooks" ] && [ "$(pcase $T/pc-hooksoff remove 0)" = "0:" ] && [ "$(pcase $T/pc-unknown final 0)" = "0:other" ] && [ "$(pcase $T/pc-unknown pre 0)" = "0:" ]'
  check "USB 설치기 계획 읽기($(basename $VSH)): 차의 실제 rc.7 계획(home Wi-Fi·network 줄)과 rc.8 설명 줄은 할 일 없음, 설명 줄과 함께 온 change는 적용, hooks … won't load는 막음(… share it은 받음)" \
    '[ "$(pcase $T/pc-rc7car final 0)" = "0:" ] && [ "$(pcase $T/pc-rc8desc final 0)" = "0:" ] && [ "$(pcase $T/pc-rc8chg final 0)" = "1:" ] && [ "$(pcase $T/pc-wontload final 0)" = "0:hooks" ] && [ "$(pcase $T/plan-same final 0)" = "0:" ]'
done
# 커널 로그의 zygote 훅 줄 읽기(PR #61 리뷰 2): 설치기의 zyg_scan만 꺼내 차의 셸(mksh)과 ksh·dash 중 있는 것마다 돌리고,
# 관리 앱 쪽 status.sh zygote_info(busybox awk, 여기서는 PC의 awk)와 답("<ZH> <ZON>", 없으면 -)이 같은지 본다
sed -n '/^zyg_scan() {/,/^}/p' $B/usb/troubleShooter > $T/zs.sh
sed -n '/^zygote_info() {/,/^}/p' $PKG/bin/status.sh > $T/zi.sh
ZD=$T/zdm; mkdir -p $ZD
ZX='hmgapid, exec /system/bin/app_process.hmgapi-stock'
printf '<6>[   20.512345] hmgapi-hook: zygote, hooks on, start 2 (this boot 1), %s\n' "$ZX" > $ZD/on
{ echo "<6>[    3.100000] init: starting service zygote"; printf '<6>[   20.512345] hmgapi-hook: zygote, hooks on, start 2 (this boot 1), %s\n' "$ZX"
  echo "<6>[  140.600000] hmgapi-hook: zygote 1234 up 120 s, boot guard reset"; printf '<6>[  395.000001] hmgapi-hook: zygote, hooks on, start 1 (this boot 2), %s\n' "$ZX"; } > $ZD/twice
{ printf '[   20.5] hmgapi-hook: zygote, hooks on, start 3 (this boot 1), %s\n' "$ZX"; printf '[  130.0] hmgapi-hook: zygote, hooks off (boot guard, starts=6, this boot 3), %s\n' "$ZX"; } > $ZD/guard
printf '<6>[    5.0] hmgapi-hook: zygote, hooks off (disable file), %s\n' "$ZX" > $ZD/off
{ echo "<6>[    5.0] hmgapi-hook: app_process, exec x"; echo "<6>[    6.0] hmgapi-hook: zygote (re-exec), exec x"; echo "<6>[  125.0] hmgapi-hook: zygote 99 up 120 s, boot guard reset"; } > $ZD/none
: > $ZD/empty
printf 'hmgapi-hook: zygote, hooks on, start 1 (this boot 1), %s\n' "$ZX" > $ZD/nots
printf '<6>[12345.678901] hmgapi-hook: zygote, hooks on, start 1 (this boot 1), %s\n' "$ZX" > $ZD/big
zref() { (PATH=$P0 BB=$T/bin/bb NX4_DMESG=$1 sh -c '. "$1"; zygote_info; echo "${ZH:--} ${ZON:--}"' x $T/zi.sh); }
ZWANT="on 20|on 395|guard 20|off -|- -|- -|on -|on 12345"
ZREF=; for z in on twice guard off none empty nots big; do ZREF="$ZREF${ZREF:+|}$(zref $ZD/$z)"; done
check "status.sh zygote_info(관리 앱 쪽 기준)의 답이 예상과 같음(마지막 hooks on 시각, guard·off, 줄 없음, 시각 없음)" '[ "$ZREF" = "$ZWANT" ]' || echo "  $ZREF"
for VSH in $KSHS; do
  zcase() { $VSH -c '. "$1"; zyg_scan < "$2"' x $T/zs.sh "$1"; }
  ZGOT=; for z in on twice guard off none empty nots big; do ZGOT="$ZGOT${ZGOT:+|}$(zcase $ZD/$z)"; done
  check "USB 설치기 커널 로그 읽기($(basename $VSH)): zyg_scan의 답이 status.sh zygote_info와 같음" '[ "$ZGOT" = "$ZREF" ] && [ -n "$ZREF" ]' || echo "  $ZGOT"
done
# release.yml "태그와 판 번호 확인"(그 step의 run 줄을 그대로 꺼내 돌림): 태그에서 v를 뗀 판이 mod.json·versionName과 같아야 함.
# 베타는 -beta.<n>까지 같아야 한다(git-flow 규칙 4). git은 흉내(커밋이 origin/release/2.0.3에 있음)
RV=$T/relver; rm -rf $RV; mkdir -p $RV/mod $RV/app $RV/bin
awk '/id: ver$/ { f = 1 } f && /run: \|$/ { r = 1; next } r && !/^          / && !/^$/ { exit } r { sub(/^          /, ""); print }' $B/.github/workflows/release.yml > $RV/ver.sh
printf '#!/bin/sh\ncase "$1" in rev-parse) echo 0123abc ;; branch) echo "  origin/release/2.0.3" ;; merge-base) exit 0 ;; esac\n' > $RV/bin/git; chmod +x $RV/bin/git
rvrun() {
  printf '{\n  "id": "nx4-kor",\n  "version": "%s"\n}\n' "$2" > $RV/mod/mod.json
  printf '<manifest\n    android:versionCode="42"\n    android:versionName="%s">\n' "$2" > $RV/app/AndroidManifest.xml
  : > $RV/out; (cd $RV && env PATH=$RV/bin:$P0 TAG=$1 GITHUB_OUTPUT=$RV/out sh ver.sh) > $RV/run.out 2>&1; echo $? > $RV/rc
}
rvrun v2.0.4-beta.2 2.0.4-beta.2
check "release.yml 판 확인: 베타 태그 v2.0.4-beta.2와 파일 판 2.0.4-beta.2 → 통과(version=2.0.4-beta.2, prerelease=true)" \
  '[ -s $RV/ver.sh ] && [ "$(cat $RV/rc)" = 0 ] && grep -qx "version=2.0.4-beta.2" $RV/out && grep -qx "prerelease=true" $RV/out' || cat $RV/run.out $RV/ver.sh
rvrun v2.0.4-beta.2 2.0.4
check "  베타 태그인데 파일 판에 꼬리가 없으면(예전 방식 2.0.4) 멈춤" '[ "$(cat $RV/rc)" != 0 ] && grep -q "mod/mod.json version(2.0.4)이 다릅니다" $RV/run.out' || cat $RV/run.out
rvrun v2.0.4 2.0.4
check "  정식 태그 v2.0.4와 파일 판 2.0.4 → 통과(prerelease=false)" '[ "$(cat $RV/rc)" = 0 ] && grep -qx "version=2.0.4" $RV/out && grep -qx "prerelease=false" $RV/out' || cat $RV/run.out
rvrun v2.0.4 2.0.4-beta.2
check "  정식 태그인데 파일 판이 베타면 멈춤(꼬리를 떼고 합쳐야 함)" '[ "$(cat $RV/rc)" != 0 ] && grep -q "다릅니다" $RV/run.out' || cat $RV/run.out
# 숫자의 앞자리 0(beta.02, 02.0.4)과 beta.0은 파일 판이 같아도 받지 않는다(PR #43 리뷰 4)
rvrun v2.0.4-beta.02 2.0.4-beta.02; _z1=$(cat $RV/rc); rvrun v2.0.04 2.0.04; _z2=$(cat $RV/rc); rvrun v2.0.4-beta.0 2.0.4-beta.0; _z3=$(cat $RV/rc)
check "  앞자리 0이 있는 태그(v2.0.4-beta.02, v2.0.04)와 beta.0은 파일 판이 같아도 멈춤" \
  '[ "$_z1" != 0 ] && [ "$_z2" != 0 ] && [ "$_z3" != 0 ] && grep -q "꼴이 아닙니다" $RV/run.out' || cat $RV/run.out
rvrun v2.0.10-beta.10 2.0.10-beta.10
check "  두 자리 숫자(v2.0.10-beta.10)는 통과" '[ "$(cat $RV/rc)" = 0 ]' || cat $RV/run.out
# HMG-API가 최소 판(설치기 HMG_MIN, 스틱의 두 모드의 "hmgapi" 중 가장 높은 것)보다 낮으면: 아무것도 바꾸기 전에 스틱의 HMG-API 설치기로 올리거나 멈춤
wmod 2.2.0-rc.5
printf 'version 1.0.2\nbuild test\n' > $HD/installed.txt
ts $U
check "USB 설치기: HMG-API(1.0.2)가 최소 판($NEEDV)보다 낮고 스틱에 HMG-API가 없으면 아무것도 바꾸지 않고 멈춤(공식 무선 모드도 그대로, 진행 기록 없음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API $NEEDV 이상으로 먼저 올려" $T/ts.out && ! engcalls && grep -q "\"version\": \"2.2.0-rc.5\"" $HD/mods/wireless-carplay-aa/mod.json && [ ! -f $PG ]'
mkdir -p $K/hmgapi $U/HMGAPI/install/payload; echo "# hmg-api" > $K/hmgapi/troubleShooter; echo $NEEDV > $U/HMGAPI/install/payload/VERSION
ts $U
check "USB 설치기: ... 스틱에 최소 판 이상의 HMG-API 설치기가 있으면 그것으로 올림(엔진을 부르지 않음)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "HMG-API 설치기로 넘김(업데이트)" $T/ts.out && grep -q "1.0.2에서 $NEEDV(으)로" $T/ts.out && ! engcalls'
# 2.1.0이 받던 rc.8(NEMESIS 1.17에서 지우면 Android가 뜨지 않음)과 rc.9(FORCE로 설치한 NEMESIS 1.17 차를 올리면 Android가
# 뜨지 않음): 2.1.1부터 스틱의 HMG-API(rc.10)로 먼저 올린다(Open-HMG/HMG-API#397). rc.9 < rc.10은 꼬리를 숫자로 비교해야 나온다
printf 'version 1.1.0-rc.8\n' > $HD/installed.txt
ts $U
check "USB 설치기: HMG-API 1.1.0-rc.8(2.1.0이 받던 판)도 최소 판($NEEDV)보다 낮아 스틱의 HMG-API로 먼저 올림" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "HMG-API 설치기로 넘김(업데이트)" $T/ts.out && grep -q "1.1.0-rc.8에서 $NEEDV(으)로" $T/ts.out && ! engcalls'
printf 'version 1.1.0-rc.9\n' > $HD/installed.txt
ts $U
check "  1.1.0-rc.9도 최소 판($NEEDV)보다 낮아 먼저 올림(rc.9 < rc.10)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "HMG-API 설치기로 넘김(업데이트)" $T/ts.out && grep -q "1.1.0-rc.9에서 $NEEDV(으)로" $T/ts.out && ! engcalls'
printf 'version 1.1.0-rc.3\n' > $HD/installed.txt; echo 1.1.0-rc.3 > $U/HMGAPI/install/payload/VERSION
ts $U
check "USB 설치기: ... rc 꼬리까지 비교(1.1.0-rc.3 < $NEEDV), 스틱의 HMG-API도 낮으면 넘기지 않고 멈춤" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "이상으로 먼저 올려" $T/ts.out && ! engcalls'
# 공식 무선 모드가 더 높은 HMG-API를 요구하면 그 판이 최소 판(설치기 상수보다 높음)
printf 'version %s\n' $NEEDV > $HD/installed.txt; echo $NEEDV > $U/HMGAPI/install/payload/VERSION
cp $K/wireless/mod.json $T/wj.keep; modset $K/wireless/mod.json "hmgapi=>=1.2.0"
ts $U
check "USB 설치기: 스틱의 공식 무선 모드가 HMG-API 1.2.0 이상을 요구하면 HMG-API ${NEEDV}에서 멈춤(스틱의 HMG-API도 $NEEDV)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API 1.2.0 이상으로 먼저 올려" $T/ts.out && ! engcalls'
cp $T/wj.keep $K/wireless/mod.json
# 공식 무선 모드 2.2.0은 꼬리 없는 ">=1.1.0"을 요구한다. 엔진의 규칙(꼬리를 떼고 봄)으로는 rc.8~rc.10도 채우지만, 설치기는 바닥 HMG_MIN($NEEDV)을
# 꼬리까지 엄격히 따로 본다(rc.9 이하를 올려야 하는 까닭은 #397, 2.2.0부터 바닥이 정식판이라 rc.10도 올린다). 스틱의 HMG-API가 1.1.0 정식판일 때
modset $K/wireless/mod.json "hmgapi=>=1.1.0"
echo 1.1.0 > $U/HMGAPI/install/payload/VERSION
for hv in 1.1.0-rc.8 1.1.0-rc.9 1.1.0-rc.10; do
  printf 'version %s\n' $hv > $HD/installed.txt
  ts $U
  check "USB 설치기: 스틱의 공식 무선 모드가 꼬리 없는 >=1.1.0을 요구해도 HMG-API ${hv}는 바닥($NEEDV)보다 낮아 스틱의 1.1.0으로 먼저 올림" \
    '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "HMG-API 설치기로 넘김(업데이트)" $T/ts.out && grep -q "${hv}에서 1.1.0(으)로" $T/ts.out && ! engcalls' || cat $T/ts.out
done
# 스틱의 HMG-API가 바닥보다 낮은 rc.9이면(요구는 꼬리를 떼고 보면 채움) 그것으로 올리지 않고 멈춘다(PR #114 리뷰 1)
echo 1.1.0-rc.9 > $U/HMGAPI/install/payload/VERSION
printf 'version 1.1.0-rc.8\n' > $HD/installed.txt
ts $U
check "USB 설치기: 스틱의 HMG-API가 바닥($NEEDV)보다 낮은 rc.9이면 설치된 rc.8을 그것으로 올리지 않고 멈춤(엔진을 부르지 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "이상으로 먼저 올려" $T/ts.out && ! grep -q "HMG-API 설치기로 넘김" $T/ts.out && ! engcalls' || cat $T/ts.out
rm -rf $HD/mods/nx4-kor $HD/mods/wireless-carplay-aa
cp $T/wj.keep $K/wireless/mod.json
echo $NEEDV > $U/HMGAPI/install/payload/VERSION
rm -rf $K/hmgapi $U/HMGAPI $HD/mods/wireless-carplay-aa
for hv in $NEEDV 1.1.1 1.2.0-beta.1; do
  printf 'version %s\n' $hv > $HD/installed.txt
  pset plan-new; mapnew
  ts $U
  check "USB 설치기: HMG-API ${hv}는 최소 판 이상이라 설치함" '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls' || cat $T/ts.out
  rm -rf $HD/mods/nx4-kor $HD/mods/wireless-carplay-aa
done
rm -f $HD/installed.txt
# 처음 설치: 공식 무선 모드(--any-car) → nx4-kor → 관리 앱 → map 만들기 → 확인 → 계획 → 적용 → "재부팅 필요"
pset plan-new; mapnew
T0=$(date +%s)
ts $U
T1=$(date +%s)
check "USB 설치기: 새로 설치 → 공식 무선 모드(engine install <zip> --any-car) → nx4-kor → 관리 앱 → map-car --write → verify-map → 계획 → apply 차례, 재부팅하지 않음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine install $R/data/local/tmp/nx4-kor-usb/wireless-carplay-aa.zip --any-car" $T/calls && grep -qx "hmgapid engine install $R/data/local/tmp/nx4-kor-usb/nx4-kor.zip" $T/calls && [ $(at "wireless-carplay-aa.zip --any-car") -lt $(at "nx4-kor.zip") ] && [ $(at "nx4-kor.zip") -lt $(at "StatusActivity") ] && [ $(at "StatusActivity") -lt $(at "map-car --write") ] && [ $(at "map-car --write") -lt $(at "verify-map") ] && [ $(at "verify-map") -lt $(at "engine apply") ] && ! grep -q "service-stop" $T/calls && ! grep -q "engine remove" $T/calls && [ -f $HD/mods/nx4-kor/mod.json ] && [ -f $HD/mods/wireless-carplay-aa/mod.json ] && [ -f $HD/state/local-map.json ] && [ ! -d $R/data/local/tmp/nx4-kor-usb ]' || { cat $T/ts.out; cat $T/calls; }
check "  진행 기록: 끝은 state=reboot(설정을 마쳤습니다, 100%, 이번 부팅 id, 644), 스틱의 install.log에 설치·계획·map 출력" \
  '[ "$(pg state)" = reboot ] && [ "$(pg pct)" = 100 ] && pg stage | grep -qF "설정을 마쳤습니다. [지금 재부팅]을 눌러 내비를 재부팅해 주세요" && [ "$(pg boot)" = test-boot-id ] && [ "$(ls -l $PG | cut -c1-10)" = "-rw-r--r--" ] && grep -q "[0-9] 설치됨: $V\$" $K/install.log && grep -q "공식 무선 모드 설치됨: $WV" $K/install.log && grep -q "^--- engine plan (final, 종료 코드 0)" $K/install.log && grep -q "^--- engine map-car --write" $K/install.log' || cat $PG
# 진행 기록의 꼴은 2.0.x 서비스(hotspot.sh prog)와 같다: 관리 앱(Report.java)이 그대로 읽는다
check "  진행 기록 꼴: 줄 차례 pct·state·stage·start·t·boot·step·ust·ut, 진행 중(관리 앱을 열 때)은 state=run·step=4/6, 시각·부팅 뒤 초(ust·ut=100)" \
  '[ "$(cut -d= -f1 $PG | tr "\n" " ")" = "pct state stage start t boot step ust ut " ] && [ "$(sed -n "s/^state=//p" $T/prog-at-open)" = run ] && [ "$(sed -n "s/^step=//p" $T/prog-at-open)" = 4/6 ] && [ "$(sed -n "s/^ust=//p" $T/prog-at-open)" = 100 ] && [ "$(sed -n "s/^ut=//p" $T/prog-at-open)" = 100 ] && [ "$(sed -n "s/^start=//p" $T/prog-at-open)" -ge $T0 ] && [ "$(sed -n "s/^t=//p" $T/prog-at-open)" -le $T1 ] && [ "$(pg step)" = "" ]' || { cat $T/prog-at-open; cat $PG; }
check "설치 중 진단 수집·확인 창 없음" '! grep -Eq "DiagActivity|engine report" $T/calls && [ ! -d $K/diag ]'
cp $K/install.log $T/first.log; FIRSTN=$(($(wc -l < $T/first.log)))
# 같은 판: nx4-kor·공식 무선 모드를 다시 설치하지 않고 map도 만들지 않음. 있는 map을 확인하고, 계획에 할 일이 없으면 "설정이 끝나 있음"
pset plan-same
KEEPLOG=1; ts $U; KEEPLOG=
check "USB 설치기: 같은 판이 있으면 다시 설치하지 않고(map도 다시 만들지 않음) 관리 앱을 열고, map 확인·계획만 함 → 할 일 없음이면 state=done" \
  '[ "$(cat $T/ts.rc)" = 0 ] && ! grep -q "engine install" $T/calls && ! grep -q "map-car" $T/calls && grep -qx "hmgapid engine verify-map" $T/calls && ! grep -q "engine apply" $T/calls && grep -q "^am start -n io.github.jayparklab.nx4kor/.StatusActivity" $T/calls && grep -q "이미 설치되어" $T/ts.out && [ "$(pg state)" = done ] && [ "$(pg stage)" = "무선 카플레이 설정이 끝나 있습니다." ]' || { cat $T/ts.out; cat $PG; }
check "USB 설치기: 스틱의 install.log에 이어 씀(앞의 시도 기록이 그대로 맨 앞에 남고, 빈 줄 뒤에 이번 기록, 한 번씩만)" \
  '[ $FIRSTN -gt 0 ] && head -n $FIRSTN $K/install.log | cmp -s - $T/first.log && [ "$(grep -c "USB 설치기 시작" $K/install.log)" = 2 ] && [ "$(grep -c "[0-9] 설치됨: $V\$" $K/install.log)" = 1 ] && grep -q "같은 판($V)이 이미 설치됨" $K/install.log && [ "$(grep -n "[0-9] 설치됨: $V\$" $K/install.log | cut -d: -f1)" -lt "$(grep -n "같은 판" $K/install.log | cut -d: -f1)" ] && grep -qx "" $K/install.log' || cat $K/install.log
# 설치기는 nx4-kor의 판이 같은지만 본다(차례는 HMG-API engine install이 봄, git-flow 규칙 4): 설치된 판이 꼬리만 다른 베타($V-beta.1)여도
# 다른 판이라 예전 판을 정리하고 engine install을 부른다. 끝나면 가짜 engine install이 payload의 판($V)으로 되돌려 놓는다
modset $HD/mods/nx4-kor/mod.json version=$V-beta.1
ts $U
check "USB 설치기: 판은 같은지만 봄. 설치된 판이 $V-beta.1이면 ${V}와 다른 판이라 예전 판 정리 뒤 engine install(공식 무선 모드는 같은 판이라 그대로)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls && ! grep -q "wireless-carplay-aa.zip" $T/calls && grep -q "$V-beta.1에서 $V(으)로 바꾸는 중" $T/ts.out && ! grep -q "같은 판" $K/install.log && grep -q "\"version\": \"$V\"" $HD/mods/nx4-kor/mod.json && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $K/install.log; }
part "e2 설치기: HMG-API 기다리기·부팅 보호 기다림"
# --- HMG-API 기다리기(부팅 직후에 Update OTA를 눌러도 됨, 2026-11-25) --- 대기 간격 1초, 최대 시간은 몇 초로 줄여 돌린다(uptime 100초)
# 1) hmgapid가 처음 두 번 답하지 않다가 답함: 기다린 뒤 설치
rm -rf $HD/mods/nx4-kor $HD/mods/wireless-carplay-aa $K/diag; pset plan-new; mapnew
echo 2 > $T/ping.fails
TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=103 NX4_HMG_TRY=2"; ts $U; TSX=
PING3=$(grep -n "^hmgapid ping$" $T/calls | sed -n 3p | cut -d: -f1)
check "USB 설치기 HMG-API 기다리기: ping이 처음 두 번 실패해도 기다린 뒤(최대 부팅 뒤 NX4_HMG_WAIT초까지, 토스트 한 번) 설치를 끝까지 함" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ "$(grep -c "HMG-API가 준비되기를 기다리는 중입니다(최대 1분). USB를 빼지 마세요." $T/ts.out)" = 1 ] && grep -q "부팅 뒤 100초): 최대 3초 기다림" $K/install.log && grep -q "HMG-API가 응답함(2초 기다림)" $K/install.log && [ -n "$PING3" ] && [ "$PING3" -lt $(at "^hmgapid engine install") ] && [ -f $HD/mods/nx4-kor/mod.json ] && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $T/calls; }
# 2) 끝까지 답하지 않음: 지금처럼 "재부팅하고 다시"로 멈춤. 늦게 눌렀어도(부팅 뒤 NX4_HMG_WAIT초가 지남) NX4_HMG_TRY초는 다시 묻는다
echo always > $T/ping.fails; cp $HD/mods/nx4-kor/mod.json $T/nx4mod.keep; rm -rf $K/diag
TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=2 NX4_TOAST_EVERY=1"; ts $U; TSX=
check "USB 설치기 HMG-API 기다리기: 끝까지 답이 없으면 아무것도 바꾸지 않고 멈춤(엔진·진행 기록 없음, 진단에 HMG-API 상태 없음), 늦게 눌러도 NX4_HMG_TRY초는 기다림, 토스트는 NX4_TOAST_EVERY초마다" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "기다려도 HMG-API가 응답하지 않습니다. 내비를 재부팅하고 다시 해 주세요. 아무것도 바꾸지 않았습니다." $T/ts.out && ! engcalls && ! grep -q "engine" $T/calls && [ ! -f $PG ] && [ "$(grep -c "HMG-API가 준비되기를 기다리는 중입니다" $T/ts.out)" = 2 ] && grep -q "최대 2초 기다림" $K/install.log && grep -q "HMG-API가 2초 기다려도 응답하지 않음" $K/install.log && cmp -s $T/nx4mod.keep $HD/mods/nx4-kor/mod.json' || { cat $T/ts.out; cat $T/calls; }
: > $K/UNINSTALL; rm -f $T/stublog
TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=1"; ts $U; TSX=
check "  지우기(UNINSTALL)도 기다린 뒤 답이 없으면 아무것도 지우지 않고 멈춤" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "기다려도 HMG-API가 응답하지 않습니다. 재부팅하고 다시" $T/ts.out && [ ! -f $T/stublog ] && ! grep -q "engine" $T/calls && [ -f $HD/mods/nx4-kor/mod.json ]' || cat $T/ts.out
rm -f $K/UNINSTALL
# 3) HMG-API가 없는 차(hmgapid 없음)는 기다리지 않고 지금처럼 멈춤(스틱에 HMG-API 설치기가 있으면 그것으로 넘김)
mv $HD $T/hd.away; rm -f $K/install.log
(env -u NX4_APP PATH=$P0 ROOT=$R HMGAPID=$T/nohmgapid NX4_USB_DIRS=$U NX4_APP_WAIT=1 NX4_HMG_POLL=1 NX4_HMG_TRY=5 BOOT_ID=$T/bootid UPTIME=$T/uptime sh $B/usb/troubleShooter) > $T/ts.out 2>&1; echo $? > $T/ts.rc
check "USB 설치기 HMG-API 기다리기: HMG-API가 없는 차는 기다리지 않음(HMG-API가 없습니다로 바로 멈춤)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API가 없습니다" $T/ts.out && ! grep -q "기다리는 중" $T/ts.out && ! grep -q "응답하지 않음" $R/data/local/tmp/nx4-kor-usb.log' || cat $T/ts.out
# hmgapid는 있는데 /data/hmgapi가 없는 차(PR #61 리뷰 4)도 설치 갈래가 "HMG-API 없음"으로 보므로 기다리지 않는다(기다렸다면 30초)
echo always > $T/ping.fails
W0=$(date +%s); TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=30"; ts $U; TSX=; W1=$(date +%s)
check "  hmgapid는 있는데 /data/hmgapi가 없으면 기다리지 않고 바로 HMG-API가 없습니다로 멈춤" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API가 없습니다" $T/ts.out && ! grep -q "기다리는 중" $T/ts.out && [ $((W1 - W0)) -lt 20 ]' || cat $T/ts.out
mv $T/hd.away $HD; rm -f $T/ping.fails $K/install.log
# 4) HMG-API 부팅 보호: 이번 zygote 시작이 아직 확인되지 않았으면(starts ≥ 1) 재부팅 안내 전에 확인 시각(마지막 "hooks on" 줄 + 120 + 15초,
#    줄이 없으면 부팅 뒤 300초)까지 기다림. 가짜 커널 로그의 줄은 20초, uptime 100초, NX4_GUARD_DELAY로 남은 시간을 줄인다
#    status.sh take_rbreq처럼 HMG-API 판(installed.txt)이 있을 때만 본다
printf 'version %s\n' $NEEDV > $HD/installed.txt
mkdir -p $HD/hook; : > $HD/hook/enable; echo 2 > $HD/hook/starts
echo "<6>[   20.512345] hmgapi-hook: zygote, hooks on, start 2 (this boot 1), hmgapid, exec /system/bin/app_process.hmgapi-stock" > $T/dmesg
gfresh; TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=68 NX4_DMESG=$T/dmesg"; ts $U; TSX=
gl() { _n=$(grep -n -- "$1" $K/install.log | head -1 | cut -d: -f1); echo ${_n:-99999}; }
check "USB 설치기 부팅 보호 기다리기: 이번 시작이 확인 전(starts=2)이면 적용 뒤·재부팅 안내 전에 확인 시각(20+68+15=103초)까지 기다림(토스트 한 번)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "starts=2, 부팅 뒤 100초, 확인 시각 103초): 최대 3초 기다린 뒤 재부팅을 안내" $K/install.log && grep -q "확인 시각까지 3초 기다림" $K/install.log && [ $(gl "적용함") -lt $(gl "부팅 보호") ] && [ $(gl "부팅 보호") -lt $(gl "설치를 마침") ] && [ "$(grep -c "HMG-API 시작 확인을 기다리는 중입니다(최대 1분). 아직 재부팅하지 마세요." $T/ts.out)" = 1 ] && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $K/install.log; }
# watcher가 starts를 0으로 쓰면 바로 멈춤(확인 시각은 먼 뒤). 0은 설치기가 기다리기 시작한 줄을 남긴 뒤에 쓴다: 정한 시간(2초)에
# 쓰면 바쁜 PC에서 설치기가 기다림에 들기 전에 0을 읽어 기다리지 않고 지나가 "확인됨" 줄 없이 거짓으로 실패했다(PR #151 재리뷰).
# 설치기는 기록을 도는 동안 $R/data/local/tmp/nx4-kor-usb.log에 쓰고 끝날 때 스틱에 옮기므로 그 파일을 본다(앞 시험의 줄을 읽지 않게
# 먼저 지움). 줄이 끝내 없으면(60초) 그래도 0을 써 설치기가 535초를 다 기다리지 않게 한다. 시간 상한 120초: 0을 쓰지 않으면
# 535초(확인 시각 20+600+15에서 부팅 뒤 100초를 뺀 것)를 기다리므로 그것과 가르면 되고, 설치 한 번(혼자 돌 때 몇 초)과 1초 간격
# 확인 한 번은 바쁜 PC에서도 그 안에 끝난다. 도는 설치기가 읽는 starts는 옆 이름에 쓴 뒤 mv로 한 번에 바꾼다(규칙 7, PR #155 리뷰 1)
gfresh; rm -f $R/data/local/tmp/nx4-kor-usb.log
( _w=0; until grep -q "이번 시작이 아직 확인되지 않음" $R/data/local/tmp/nx4-kor-usb.log 2>/dev/null || [ $_w -ge 1200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; echo 0 > $HD/hook/.starts.n; mv $HD/hook/.starts.n $HD/hook/starts ) & GBG=$!
G0=$(date +%s); TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=600 NX4_DMESG=$T/dmesg"; ts $U; TSX=; G1=$(date +%s); wait $GBG
check "  watcher가 starts를 0으로 쓰면 확인 시각 전이라도 바로 멈춤" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "이번 시작이 아직 확인되지 않음(starts=2" $K/install.log && grep -q "이번 시작이 확인됨(starts=0" $K/install.log && [ $((G1 - G0)) -lt 120 ] && [ "$(pg state)" = reboot ]' || { echo "  걸린 시간 $((G1 - G0))초"; cat $K/install.log; }
# 커널 로그에 이번 부팅 줄이 없으면 부팅 뒤 300초까지(uptime 298초로 2초)
echo 1 > $HD/hook/starts; echo "298.10 50.00" > $T/uptime
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=
check "  커널 로그에 이번 zygote 줄이 없고 hook/enable이 있으면 부팅 뒤 300초까지 기다림" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "starts=1, 부팅 뒤 298초, 확인 시각 300초): 최대 2초" $K/install.log' || cat $K/install.log
echo "100.00 50.00" > $T/uptime
# 기다리지 않는 때: 이번 시작이 부팅 보호로 꺼짐(watcher 없음), starts=0(이미 확인됨), 줄이 없고 hook/disable이 있음, 바꾼 것이 없음
echo 7 > $HD/hook/starts; echo "<6>[   20.5] hmgapi-hook: zygote, hooks off (boot guard, starts=6, this boot 1), hmgapid, exec /system/bin/app_process.hmgapi-stock" > $T/dmesg-guard
gfresh; TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=600 NX4_DMESG=$T/dmesg-guard"; ts $U; TSX=; _g1=$(cat $T/ts.rc); _g1l=$(grep -c "부팅 보호" $K/install.log)
echo 0 > $HD/hook/starts
gfresh; TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=600 NX4_DMESG=$T/dmesg"; ts $U; TSX=; _g2=$(cat $T/ts.rc); _g2l=$(grep -c "부팅 보호" $K/install.log)
echo 3 > $HD/hook/starts; : > $HD/hook/disable
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=; _g3=$(cat $T/ts.rc); _g3l=$(grep -c "부팅 보호" $K/install.log)
rm -f $HD/hook/disable; pset plan-same
TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=600 NX4_DMESG=$T/dmesg"; ts $U; TSX=; _g4=$(cat $T/ts.rc); _g4l=$(grep -c "부팅 보호" $K/install.log); _g4s=$(pg state)
check "  기다리지 않음: 이번 시작의 훅이 부팅 보호로 꺼짐, starts=0, 줄이 없고 hook/disable이 있음, 같은 판에 바꿀 것이 없음(재부팅 안내 없음)" \
  '[ "$_g1$_g2$_g3$_g4" = 0000 ] && [ "$_g1l$_g2l$_g3l$_g4l" = 0000 ] && [ "$_g4s" = done ]'
# PR #61 리뷰 3: 줄이 없을 때도 take_rbreq처럼 파일로 보아 이번 시작이 이미 부팅 보호로 꺼졌으면(guard_files) 기다리지 않는다.
# 이번 부팅 횟수(hook/boot "<이번 boot_id> <n>") ≥ 4, 또는 ≥ 1이고 starts ≥ 7. 다른 부팅의 hook/boot면 꺼진 것으로 보지 않고 기다린다.
# HMG-API 판(installed.txt)이 없어도 기다리지 않는다. 고친 것을 되돌려도 오래 걸리지 않게 uptime 298초(줄 없음 → 300초)로 돈다
echo "298.10 50.00" > $T/uptime
echo 7 > $HD/hook/starts; echo "test-boot-id 1" > $HD/hook/boot
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=; _f1=$(cat $T/ts.rc)$(grep -c "부팅 보호" $K/install.log)
echo 4 > $HD/hook/starts; echo "test-boot-id 4" > $HD/hook/boot
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=; _f2=$(cat $T/ts.rc)$(grep -c "부팅 보호" $K/install.log)
echo 7 > $HD/hook/starts; echo "old-boot-id 5" > $HD/hook/boot
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=; _f3=$(cat $T/ts.rc); grep -q "starts=7, 부팅 뒤 298초, 확인 시각 300초)" $K/install.log; _f3l=$?
rm -f $HD/hook/boot $HD/installed.txt; echo 2 > $HD/hook/starts
gfresh; TSX="NX4_HMG_POLL=1 NX4_DMESG=$T/nodmesg"; ts $U; TSX=; _f4=$(cat $T/ts.rc)$(grep -c "부팅 보호" $K/install.log)
printf 'version %s\n' $NEEDV > $HD/installed.txt; echo "100.00 50.00" > $T/uptime
check "  줄이 없을 때 파일로 보아 이번 시작이 이미 꺼졌으면(이번 부팅 1번·starts 7, 이번 부팅 4번) 기다리지 않음, 다른 부팅의 기록이면 기다림, HMG-API 판이 없으면 기다리지 않음" \
  '[ "$_f1$_f2$_f4" = 000000 ] && [ "$_f3$_f3l" = 00 ]'
# 지우기(UNINSTALL)는 스스로 재부팅하므로 그 전에 기다림
echo 2 > $HD/hook/starts; : > $K/UNINSTALL; rm -f $T/stublog
TSX="NX4_HMG_POLL=1 NX4_GUARD_DELAY=67 NX4_DMESG=$T/dmesg"; ts $U; TSX=
check "  지우기(UNINSTALL)도 재부팅 전에 확인 시각까지 기다림" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "최대 2초 기다린 뒤 재부팅을 안내" $K/install.log && [ "$(grep -n "HMG-API 시작 확인을 기다리는 중" $T/ts.out | cut -d: -f1)" -lt "$(grep -n "지웠습니다. 재부팅합니다" $T/ts.out | cut -d: -f1)" ] && [ ! -d $HD/mods/nx4-kor ]' || cat $T/ts.out
rm -f $K/UNINSTALL $HD/installed.txt; rm -rf $HD/hook
part "e3 설치기: 다시 설치·공식 무선 모드·계획·지우기·되돌리기"
# 설치된 상태(같은 판의 nx4-kor·공식 무선 모드·map, 계획 same)에서 시작한다(나누기 전에는 그사이의 진단 영역 f가 이렇게 해 둠)
gfresh; ts $U; pset plan-same
: > $T/app-ready
rm -rf $R/system $R/data/misc $R/data/nx4-kor $R/data/local/tmp/nx4-kor $R/data/local/tmp/nx4-kor-status.txt $HD/logs $HD/install.log $HD/public
: > $K/REINSTALL; : > $T/ap-running; rm -f $T/stublog
ts $U
check "USB 설치기: REINSTALL이면 nx4-kor 예전 판 정리(uninstall.sh --update) → engine install → 돌던 서비스(ap) 다시 시작, 같은 판의 공식 무선 모드도 다시 설치" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "NX4_UPDATE=1" $T/stublog && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls && grep -qx "hmgapid service-start nx4-kor ap" $T/calls && ! grep -q "service-start nx4-kor launch" $T/calls && grep -q "^hmgapid engine install .*/wireless-carplay-aa.zip --any-car$" $T/calls && [ "$(pg state)" = reboot ]' || cat $T/ts.out
rm -f $K/REINSTALL $T/ap-running
# 공식 무선 모드: 같거나 높은 판은 그대로, 낮은 판은 올림, 한국 차 빌드(Korea Projection)는 공식판으로 바꿈, 꺼져 있으면 켬
wmod 2.3.0
ts $U
check "USB 설치기: 공식 무선 모드가 스틱($WV)보다 높은 판(2.3.0)이면 그대로 둠(설치·지우기 없음)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && ! grep -q "wireless-carplay-aa" $T/calls && grep -q "\"version\": \"2.3.0\"" $HD/mods/wireless-carplay-aa/mod.json && grep -q "공식 무선 모드 2.3.0가 이미 있음" $K/install.log'
wmod 2.2.0-rc.5
ts $U
check "USB 설치기: 공식 무선 모드가 낮은 판(2.2.0-rc.5)이면 스틱의 판으로 올림(--any-car), 지우지 않음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine install $R/data/local/tmp/nx4-kor-usb/wireless-carplay-aa.zip --any-car" $T/calls && ! grep -q "engine remove" $T/calls && grep -q "2.2.0-rc.5에서 $WV(으)로" $T/ts.out && grep -q "\"version\": \"$WV\"" $HD/mods/wireless-carplay-aa/mod.json'
wmod 2.4.5 "Korea Projection: Wireless CarPlay + Android Auto"
printf 'restore  /system/lib/libleafiaaac.so (stock)\n' > $T/plan-krfork; cat $T/plan-same >> $T/plan-krfork
pset plan-same plan-krfork plan-krfork
ts $U
check "USB 설치기: Korea Projection 한국 차 빌드(같은 id 2.4.5)는 지우고 공식판을 설치, 그 되돌리기(restore)를 계획에서 받아 적용" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove wireless-carplay-aa") -lt $(at "wireless-carplay-aa.zip --any-car") ] && grep -qx "hmgapid engine apply" $T/calls && grep -q "\"version\": \"$WV\"" $HD/mods/wireless-carplay-aa/mod.json && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $T/calls; }
pset plan-same
: > $HD/mods/wireless-carplay-aa/.disabled
ts $U
check "USB 설치기: 꺼 둔 공식 무선 모드는 켬(hmgapid enable) → 재부팅 안내" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid enable wireless-carplay-aa" $T/calls && [ ! -f $HD/mods/wireless-carplay-aa/.disabled ] && [ "$(pg state)" = reboot ]'
# 계획: 시작 전에 다른 모드의 적용하지 않은 변경이 있으면 아무것도 바꾸지 않음. 끝의 계획이 우리 것이 아니면 적용하지 않음
printf 'change   /system/framework/framework.odex [other-mod] -> 89ab   [restart the head unit]\n' > $T/plan-other; cat $T/plan-same >> $T/plan-other
wmod 2.2.0-rc.5; pset plan-other
ts $U
check "USB 설치기: 시작 전 계획에 다른 모드의 변경이 있으면 아무것도 바꾸지 않고 멈춤(설치·지우기·적용 없음, 진행 기록 없음), 같은 판이라 관리 앱은 먼저 엶" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "다른 모드의 적용하지 않은 변경이 있습니다" $T/ts.out && ! grep -q -E "engine (install|remove|apply)" $T/calls && [ ! -f $PG ] && grep -q "\"version\": \"2.2.0-rc.5\"" $HD/mods/wireless-carplay-aa/mod.json && [ $(at "StatusActivity") -lt $(at "engine plan") ]'
# 되돌리기 줄(restore …, 모드 이름 없음)이 시작 전 계획에 있는데 이번에 지울 모드가 없으면: 앞서 다른 모드를 지우고 적용하지 않은 것이라
# 끝에서 받을 수 없다. 설치·map 만들기 전에 멈춘다(PR #52 리뷰 1)
pset plan-krfork
ts $U
check "USB 설치기: 시작 전 계획에 되돌리기 줄이 있는데 이번에 지울 모드가 없으면 아무것도 바꾸지 않고 멈춤(설치·map·적용 없음, 진행 기록 없음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "다른 모드의 적용하지 않은 변경이 있습니다" $T/ts.out && ! grep -q -E "engine (install|remove|apply|map-car|verify-map)" $T/calls && [ ! -f $PG ]'
# engine plan이 계획을 내지 못하면(rc.8: 끝나지 않은 적용·trial, 종료 1) 아무것도 바꾸지 않고 그 까닭으로 멈춤(PR #52 리뷰 3)
printf 'an earlier apply isn'"'"'t finished or is a trial: run `engine keep` (trial) or `engine recover` first\n' > $T/plan-notdone
pset plan-notdone; echo 1 > $T/plan.rc
ts $U
check "USB 설치기: engine plan이 0·3 말고 다른 종료 코드면(끝나지 않은 적용 등) 아무것도 바꾸지 않고 멈춤, 종료 코드를 기록에 남김" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "계획을 내지 못했습니다" $T/ts.out && ! grep -q -E "engine (install|remove|apply)" $T/calls && [ ! -f $PG ] && grep -q "^--- engine plan (pre, 종료 코드 1)" $K/install.log'
rm -f $T/plan.rc
wmod $WV; pset plan-same plan-other
ts $U
check "USB 설치기: 끝의 계획에 다른 모드의 변경이 섞이면 적용하지 않고 HMG-API 앱에서 적용하라고 안내(state=fail, 자동 설정과 같은 문구)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "다른 모드의 바뀐 내용이 함께 있어 자동으로 적용하지 않았습니다"' || cat $PG
printf 'hooks are off on this car (map not checked): mods apply without their hooks\n' > $T/plan-hooksoff; cat $T/plan-new >> $T/plan-hooksoff
pset plan-same plan-hooksoff
ts $U
check "USB 설치기: 끝의 계획에서 훅이 꺼져 있으면(hooks are off) 적용하지 않음(state=fail)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "켜지지 않는 훅"'
pset plan-same plan-krfork
ts $U
check "USB 설치기: 이번에 지우거나 판을 바꾼 모드가 없는데 끝 계획에 되돌리기(restore) 줄이 있으면 적용하지 않음" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ]'
# 판을 바꿔 설치한 모드(nx4-kor 업데이트)가 새 판에서 더는 바꾸지 않는 것의 되돌리기 줄은 끝 계획에서 받는다(PR #52 리뷰 1)
modset $HD/mods/nx4-kor/mod.json version=1.9.9
pset plan-same plan-krfork
ts $U
check "USB 설치기: nx4-kor를 판을 바꿔 설치했으면 끝 계획의 되돌리기 줄을 받아 적용" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "1.9.9에서 $V(으)로" $T/ts.out && grep -qx "hmgapid engine apply" $T/calls && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $K/install.log; }
# 스틱의 nx4-kor가 아직 옛 2.0.x 꼴(conflicts)이면 아무것도 바꾸기 전에 멈춤(PR #52 리뷰 2)
modset $K/install/payload/mod.json conflicts=wireless-carplay-aa
ts $U
check "USB 설치기: 스틱의 nx4-kor가 옛 2.0.x 꼴(공식 무선 모드와 충돌 선언)이면 아무것도 바꾸지 않고 멈춤" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "옛 2.0.x 꼴(공식 무선 모드와 충돌)이라 이 설치기와 함께 쓸 수 없습니다" $T/ts.out && ! engcalls && [ ! -f $PG ]'
modset $K/install/payload/mod.json conflicts=-
# 원본 Korea Projection 패키지(#13): 설치·업데이트 갈래(같은 판 포함)에서 그 패키지 폴더가 있으면 아무것도 바꾸기 전에 멈춘다.
# HMG-API 기다리기·HMG-API 확인(HMG-API 설치기로 넘기기) 앞이라 같은 판이어도 관리 앱을 열지 않는다. 진단 기록은 멈추기 전에 묻는다.
# 다른 NEMESIS 패키지는 막지 않고, 지우기 갈래도 막지 않는다. 진단 기록은 [건너뛰기]로 두어 HMG-API 명령이 하나도 없는지 본다
KPD=$R/data/nemesis/apps/korea.projection
KPMSG="NX4 KOR: $KORPROJ_TEXT"
mkdir -p $KPD; pset plan-new; cp $HD/mods/nx4-kor/mod.json $T/kp-nx4.json
ts $U
check "USB 설치기(#13): NEMESIS의 Korea Projection 패키지 폴더가 있으면 아무것도 바꾸지 않고 멈춤(종료 1, 안내 문구, 진단은 실행하지 않음, HMG-API 명령 없음(HMG-API 기다리기보다 앞이라 ping도 없음), 같은 판이어도 관리 앱을 열지 않음, 진행 기록 없음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$KPMSG" $T/ts.out && ! grep -q DiagActivity $T/calls && ! grep -q "^hmgapid" $T/calls && ! grep -q StatusActivity $T/calls && [ ! -f $PG ] && [ ! -d $R/data/local/tmp/nx4-kor-usb ] && cmp -s $T/kp-nx4.json $HD/mods/nx4-kor/mod.json && grep -q "원본 Korea Projection 패키지가 있음" $K/install.log' || { cat $T/ts.out; cat $T/calls; }
# PR #61 리뷰 1: Korea Projection 패키지가 있는 차와 잘못된 스틱(옛 2.0.x 꼴 payload, 묶음 없음)은 부팅 직후 HMG-API가 답하지 않아도
# 기다리지 않고 바로 원래 문구로 멈춘다(ping도 부르지 않음). 기다렸다면 NX4_HMG_TRY=30초가 걸린다
echo always > $T/ping.fails; rm -rf $K/diag
W0=$(date +%s); TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=30"; ts $U; TSX=; W1=$(date +%s)
check "  Korea Projection 패키지가 있으면 HMG-API가 답하지 않아도 기다리지 않고 바로 KORPROJ_MSG로 멈춤(진단은 실행하지 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$KPMSG" $T/ts.out && ! grep -q "기다리는 중" $T/ts.out && ! grep -q "응답하지 않습니다" $T/ts.out && [ $((W1 - W0)) -lt 20 ] && [ ! -d $K/diag ] && [ ! -f $PG ]' || cat $T/ts.out
rm -rf $KPD $K/diag; cp $K/install/payload/mod.json $T/pay.keep; modset $K/install/payload/mod.json conflicts=wireless-carplay-aa
W0=$(date +%s); TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=30"; ts $U; TSX=; W1=$(date +%s)
_w1=$(cat $T/ts.rc); _w1t=$((W1 - W0)); grep -q "옛 2.0.x 꼴" $T/ts.out; _w1m=$?; grep -q "기다리는 중" $T/ts.out; _w1w=$?
cp $T/pay.keep $K/install/payload/mod.json; mv $K/wireless $T/wireless.away
W0=$(date +%s); TSX="NX4_HMG_POLL=1 NX4_HMG_WAIT=0 NX4_HMG_TRY=30"; ts $U; TSX=; W1=$(date +%s)
mv $T/wireless.away $K/wireless
check "  잘못된 스틱(옛 2.0.x 꼴 payload, NX4/wireless 없음)도 HMG-API를 기다리지 않고 바로 원래 문구로 멈춤(엔진 명령 없음)" \
  '[ "$_w1$_w1m$_w1w" = 101 ] && [ $_w1t -lt 20 ] && [ "$(cat $T/ts.rc)" = 1 ] && grep -q "USB에 NX4/wireless" $T/ts.out && ! grep -q "기다리는 중" $T/ts.out && [ $((W1 - W0)) -lt 20 ] && ! engcalls' || cat $T/ts.out
rm -f $T/ping.fails; rm -rf $K/diag; mkdir -p $KPD
mv $HD $T/hd.away; mkdir -p $K/hmgapi $U/HMGAPI/install/payload; echo "# hmg-api" > $K/hmgapi/troubleShooter
ts $U
check "  HMG-API가 없고 스틱에 HMG-API 설치기가 있어도 그것으로 넘기기 전에 멈춤(HMG-API를 설치하지 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$KPMSG" $T/ts.out && ! grep -q "HMG-API 설치기로 넘김" $T/ts.out && ! grep -q "HMG-API를 먼저 설치합니다" $T/ts.out' || cat $T/ts.out
rm -rf $K/hmgapi $U/HMGAPI; mv $T/hd.away $HD
# 다른 NEMESIS 패키지만 있으면(예전 안에서 함께 막으려던 wireless.projection 포함) 그대로 설치한다
rm -rf $KPD; mkdir -p $R/data/nemesis/apps/wireless.projection $R/data/nemesis/apps/other.package
modset $HD/mods/nx4-kor/mod.json version=1.9.9; pset plan-new
ts $U
check "  다른 NEMESIS 패키지(wireless.projection 등)만 있으면 막지 않고 그대로 설치(업데이트)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls && grep -qx "hmgapid engine apply" $T/calls && [ "$(pg state)" = reboot ] && ! grep -q "Korea Projection" $T/ts.out' || { cat $T/ts.out; cat $T/calls; }
# 지우기(UNINSTALL)는 막지 않는다. 지운 뒤 다음 테스트를 위해 같은 판의 nx4-kor를 다시 둔다
mkdir -p $KPD; : > $K/UNINSTALL; rm -f $T/stublog
ts $U
check "  지우기(UNINSTALL)는 Korea Projection 패키지가 있어도 막지 않음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine remove nx4-kor" $T/calls && [ ! -d $HD/mods/nx4-kor ] && grep -q "NX4 KOR를 지웠습니다" $T/ts.out && ! grep -qF "$KPMSG" $T/ts.out' || cat $T/ts.out
rm -f $K/UNINSTALL; rm -rf $R/data/nemesis; cp -R $F $HD/mods/nx4-kor; : > $T/app-ready
# NEMESIS가 깔린 차(#75): 실행 파일 /system/xbin/nemesis가 있으면 설치·업데이트(같은 판 포함)를 아무것도 바꾸기 전에 멈춘다.
# Korea Projection 확인과 같은 자리라 HMG-API 기다리기·HMG-API 설치기로 넘기기보다 앞이다. 지우기 갈래는 막지 않는다
NMB=$R/system/xbin/nemesis
NMMSG="NX4 KOR: $NMS_TEXT"
mkdir -p $R/system/xbin; printf '#!/system/bin/sh\necho 1.17\n' > $NMB; chmod 755 $NMB
pset plan-new; cp $HD/mods/nx4-kor/mod.json $T/nm-nx4.json
ts $U
check "USB 설치기(#75): NEMESIS(/system/xbin/nemesis)가 있으면 같은 판이어도 아무것도 바꾸지 않고 멈춤(종료 1, 안내 문구, 진단은 실행하지 않음, HMG-API 명령 없음, 관리 앱을 열지 않음, 진행 기록 없음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$NMMSG" $T/ts.out && ! grep -q DiagActivity $T/calls && ! grep -q "^hmgapid" $T/calls && ! grep -q StatusActivity $T/calls && [ ! -f $PG ] && [ ! -d $R/data/local/tmp/nx4-kor-usb ] && cmp -s $T/nm-nx4.json $HD/mods/nx4-kor/mod.json && grep -q "system/xbin/nemesis 있음: 설치하지 않음" $K/install.log' || { cat $T/ts.out; cat $T/calls; }
# PR #76 리뷰 6: NEMESIS와 Korea Projection 폴더가 함께 있으면 NEMESIS 확인이 먼저 멈춘다(두 확인의 차례)
mkdir -p $KPD
ts $U
rm -rf $R/data/nemesis
check "  NEMESIS와 Korea Projection 폴더가 함께 있으면 NEMESIS 문구로 멈춤(Korea Projection 확인보다 앞)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$NMMSG" $T/ts.out && ! grep -qF "$KPMSG" $T/ts.out && ! grep -q "원본 Korea Projection 패키지가 있음" $K/install.log' || cat $T/ts.out
: > $K/REINSTALL
ts $U
rm -f $K/REINSTALL
check "  같은 판 다시 설치(REINSTALL)도 멈춤" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$NMMSG" $T/ts.out && ! grep -q "^hmgapid" $T/calls && cmp -s $T/nm-nx4.json $HD/mods/nx4-kor/mod.json' || cat $T/ts.out
modset $HD/mods/nx4-kor/mod.json version=1.9.9; cp $HD/mods/nx4-kor/mod.json $T/nm-nx4.json
ts $U
check "  업데이트(설치된 판이 다름)도 멈춤(HMG-API 명령 없음, 설치된 nx4-kor 그대로)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$NMMSG" $T/ts.out && ! grep -q "^hmgapid" $T/calls && cmp -s $T/nm-nx4.json $HD/mods/nx4-kor/mod.json && [ ! -f $PG ]' || { cat $T/ts.out; cat $T/calls; }
mv $HD $T/hd.away; mkdir -p $K/hmgapi $U/HMGAPI/install/payload; echo "# hmg-api" > $K/hmgapi/troubleShooter
ts $U
check "  새 설치(HMG-API 없음)는 스틱에 HMG-API 설치기가 있어도 그것으로 넘기기 전에 멈춤(HMG-API를 설치하지 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qxF "$NMMSG" $T/ts.out && ! grep -q "HMG-API 설치기로 넘김" $T/ts.out && ! grep -q "HMG-API를 먼저 설치합니다" $T/ts.out' || cat $T/ts.out
rm -rf $K/hmgapi $U/HMGAPI; mv $T/hd.away $HD
# 지우기(UNINSTALL)는 막지 않는다
: > $K/UNINSTALL; rm -f $T/stublog
ts $U
check "  지우기(UNINSTALL)는 NEMESIS가 있어도 막지 않음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine remove nx4-kor" $T/calls && [ ! -d $HD/mods/nx4-kor ] && grep -q "NX4 KOR를 지웠습니다" $T/ts.out && ! grep -qF "$NMMSG" $T/ts.out' || cat $T/ts.out
rm -f $K/UNINSTALL $NMB; cp -R $F $HD/mods/nx4-kor; : > $T/app-ready
# map: HMG-API가 이 차 map을 이미 가짐 / 만들지 못함 / 확인 실패(이번에 만든 map만 지움)
pset plan-new; mapnew; echo "not written: HMG-API has a map for this car (nx4hev_kr): \`hmgapid engine map-car --local\` adds the points it lacks" > $T/mapcar.out; rm -f $T/mapcar.writes
ts $U
check "USB 설치기 map: HMG-API에 이 차 map이 있으면(not written) 그 map을 확인만 하고 적용" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine map-car --write" $T/calls && grep -qx "hmgapid engine verify-map" $T/calls && ! grep -q "forget" $T/calls && grep -qx "hmgapid engine apply" $T/calls && [ "$(pg state)" = reboot ]'
# HMG-API가 나중에 NX4 map을 담으면 --write는 "not written"(종료 0)이고 verify-map은 그 map을 본다: 확인에 실패해도 그 map은 지우지 않는다
mapnew; echo "not written: HMG-API has a map for this car (nx4hev_kr): \`hmgapid engine map-car --local\` adds the points it lacks" > $T/mapcar.out; rm -f $T/mapcar.writes; echo 1 > $T/verify.rc
ts $U
check "USB 설치기 map: HMG-API의 map(not written)이 확인에 실패해도 지우지 않음(map-car --forget 없음), 적용하지 않음" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qx "hmgapid engine verify-map" $T/calls && ! grep -q "forget" $T/calls && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "map을 확인하지 못해"'
mapnew; echo "not written: this unit's product (X) doesn't say its model, region and firmware" > $T/mapcar.out; rm -f $T/mapcar.writes; echo 5 > $T/mapcar.rc
ts $U
check "USB 설치기 map: map을 만들지 못하면 확인·적용하지 않고 실패(state=fail, map을 만들지 못해)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "verify-map" $T/calls && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "map을 만들지 못해"'
mapnew; echo 1 > $T/verify.rc
ts $U
check "USB 설치기 map: 이번에 만든 map이 확인에 실패하면 그 map을 지우고(map-car --forget) 적용하지 않음" \
  '[ "$(cat $T/ts.rc)" = 1 ] && [ $(at "verify-map") -lt $(at "map-car --forget") ] && [ ! -f $HD/state/local-map.json ] && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "map을 확인하지 못해"'
mapnew; mkdir -p $HD/state; echo '{"whole": true}' > $HD/state/local-map.json; echo 1 > $T/verify.rc
ts $U
check "USB 설치기 map: 이미 있던 map은 확인에 실패해도 지우지 않음(만들지도 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "map-car" $T/calls && [ -f $HD/state/local-map.json ] && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ]'
rm -f $T/verify.rc
# 설치가 거절되면: nx4-kor 업데이트는 예전 판의 서비스를 다시 띄우고 실패, 공식 무선 모드가 거절되면 nx4-kor는 건드리지 않음
pset plan-new
modset $HD/mods/nx4-kor/mod.json version=1.9.9
: > $T/install-fail-nx4-kor; : > $T/ap-running
ts $U
check "USB 설치기: nx4-kor 업데이트 설치가 거절되면 실패(state=fail)로 끝내고 예전 판의 돌던 서비스를 다시 띄움" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "NX4 KOR 설치에 실패했습니다" $T/ts.out && grep -qx "hmgapid service-start nx4-kor ap" $T/calls && ! grep -q "engine apply" $T/calls && [ "$(pg state)" = fail ]'
rm -f $T/install-fail-nx4-kor $T/ap-running
wmod 2.2.0-rc.5; : > $T/install-fail-wireless-carplay-aa
ts $U
check "USB 설치기: 공식 무선 모드 설치가 거절되면 nx4-kor를 설치하지 않고 실패(state=fail)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "공식 무선 모드(wireless-carplay-aa)를 설치하지 못했습니다" $T/ts.out && ! grep -q "nx4-kor.zip" $T/calls && [ "$(pg state)" = fail ]'
rm -f $T/install-fail-wireless-carplay-aa; wmod $WV
# 옛 NX4 KOR 2.0.x(공식 무선 모드와 충돌 선언): 이 설치기가 먼저 HMG-API에서 빼고 계획(rc.8 설명 줄 포함)을 읽어 적용한 뒤,
# 옛 판의 uninstall.sh를 사본으로 돌려 직접 바꾼 것을 되돌리고, 그다음 새로 설치한다
oldmod 2.0.4-beta.1; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog
printf 'restore  /system/lib/libleafiaaac.so (stock)\nrestore  /system/etc/permissions/com.hkmc.software.wifihotspot.xml (stock)\nsetting  prop/persist.ium.support back to stock\n' > $T/plan-oldgone; cat $T/plan-same >> $T/plan-oldgone
pset plan-same plan-oldgone plan-new; mapnew
ts $U
check "USB 설치기: 옛 2.0.x가 있으면 engine remove nx4-kor → 계획(되돌리기·rc.8 설명 줄) → apply → 옛 판 자신의 uninstall.sh(사본, 지우기) → 공식 무선 모드 → 새 nx4-kor" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove nx4-kor") -lt $(at "engine apply") ] && [ $(at "engine apply") -lt $(at "wireless-carplay-aa.zip") ] && grep -q "^old-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old *$" $T/stublog && [ ! -d $R/data/nx4-kor ] && grep -q "옛 NX4 KOR(2.0.4-beta.1)를 먼저 되돌리는 중" $T/ts.out && [ "$(grep -c "^hmgapid engine apply$" $T/calls)" = 2 ] && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls && ! old_conf && [ "$(pg state)" = reboot ] && [ ! -d $R/data/local/tmp/nx4-kor-usb ]' || { cat $T/ts.out; cat $T/calls; cat $T/stublog; }
oldmod 2.0.4-beta.1; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog
printf 'update   /system/onebin/nx4hev_kr/featurexml.cfg [other-mod] -> cdef   [restart the head unit]\n' > $T/plan-oldother; cat $T/plan-oldgone >> $T/plan-oldother
pset plan-same plan-oldother
ts $U
check "USB 설치기: 옛 2.0.x를 뺀 계획에 다른 모드의 변경이 있으면 적용하지 않고 멈춤(새로 설치하지 않음, state=fail)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qx "hmgapid engine remove nx4-kor" $T/calls && ! grep -q "engine apply" $T/calls && ! grep -q "engine install" $T/calls && [ ! -f $T/stublog ] && [ "$(pg state)" = fail ] && pg stage | grep -q "다른 모드의 바뀐 내용"'
# 옛 2.0.x를 뺀 뒤의 계획이 종료 1(끝나지 않은 적용 등)이면 "다른 모드" 문구가 아니라 계획을 내지 못했다고 알린다(PR #52 리뷰 3)
oldmod 2.0.4-beta.1; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog
pset plan-same plan-notdone; echo 1 > $T/plan.rc.2
ts $U
check "USB 설치기: 옛 2.0.x를 뺀 뒤 계획을 내지 못하면(종료 1) 적용·설치 없이 PLANFAIL_MSG로 끝남, 종료 코드를 기록" \
  '[ "$(cat $T/ts.rc)" = 1 ] && ! grep -q "engine apply" $T/calls && ! grep -q "engine install" $T/calls && [ "$(pg state)" = fail ] && pg stage | grep -q "계획을 내지 못했습니다" && grep -q "^--- engine plan (remove, 종료 코드 1)" $K/install.log' || { cat $T/ts.out; cat $PG; }
# 한국 차 빌드와 옛 2.0.x가 함께 있으면 한국 차 빌드를 먼저 지운다(옛 판 정리의 적용에 그 모드의 적용하지 않은 변경이 섞이지 않게)
oldmod 2.0.4-beta.1; wmod 2.4.5 "Korea Projection: Wireless CarPlay + Android Auto"; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog
pset plan-same plan-oldgone plan-new; mapnew
ts $U
check "USB 설치기: Korea Projection 한국 차 빌드와 옛 2.0.x가 함께 있으면 한국 차 빌드를 먼저 지우고 → 옛 판 되돌리기 → 공식판 설치" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove wireless-carplay-aa") -lt $(at "engine remove nx4-kor") ] && [ $(at "engine remove nx4-kor") -lt $(at "wireless-carplay-aa.zip --any-car") ] && grep -q "\"version\": \"$WV\"" $HD/mods/wireless-carplay-aa/mod.json && grep -q "^old-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old *$" $T/stublog && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $T/calls; }
# nx4-kor는 없고 2.0.x의 기록(/data/nx4-kor/backup)만 남은 차(HMG-API 앱에서 지움): 2.1.0 사본은 그것을 되돌리지 못하고 지우기만 한다.
# 스틱에 legacy-2.0이 없으면 아무것도 바꾸지 않고 2.0.x USB로 안내한다(기록은 그대로 남아 2.0.x USB의 UNINSTALL이 되돌릴 수 있다)
rm -rf $HD/mods/nx4-kor $R/data/nx4-kor; mkdir -p $R/data/nx4-kor/backup; echo 0 > $R/data/nx4-kor/backup/wifi_on; rm -f $T/stublog
pset plan-new; mapnew; legoff
ts $U
check "USB 설치기: nx4-kor 없이 2.0.x 기록(backup)만 남았고 스틱에 legacy-2.0이 없으면 아무것도 바꾸지 않고 멈춤(기록 그대로, 2.0.x USB로 안내, 진행 기록 없음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "2.0.x 릴리스 USB(v2.0.4-beta.1)의 NX4/UNINSTALL" $T/ts.out && ! engcalls && [ -f $R/data/nx4-kor/backup/wifi_on ] && [ ! -f $T/stublog ] && [ ! -f $PG ]' || { cat $T/ts.out; cat $T/calls; }
legon
# 스틱의 legacy-2.0(그 판의 되돌리기)으로 되돌린다: payload의 busybox를 넣은 사본으로, 앱 삭제가 남긴 되돌리기 줄도 적용한 뒤 설치
cp $T/bin/bb $K/install/payload/bin/busybox; rm -f $T/stublog
pset plan-same plan-oldgone plan-new; mapnew
ts $U
check "USB 설치기: nx4-kor 없이 2.0.x 기록만 남았으면 스틱의 legacy-2.0(사본, payload busybox 포함)으로 되돌리고(남은 되돌리기 줄 적용) 새로 설치" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^legacy-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old bb=yes *$" $T/stublog && [ ! -d $R/data/nx4-kor ] && ! grep -q "engine remove nx4-kor" $T/calls && [ $(at "engine apply") -lt $(at "nx4-kor.zip") ] && [ "$(grep -c "^hmgapid engine apply$" $T/calls)" = 2 ] && grep -q "2.0.x가 남긴 설정(Wi-Fi 잠금 등)을 되돌리는 중" $T/ts.out && [ -f $HD/mods/nx4-kor/mod.json ] && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $T/calls; cat $T/stublog; }
rm -f $K/install/payload/bin/busybox
# 2.0.x 위에 adb·HMG-API 앱으로 2.1.0 이후가 들어간 차(설치된 nx4-kor는 같은 판 2.1.0, 2.0.x 기록 backup이 남음): 2.1.0을 HMG-API에서 빼고
# 적용한 뒤 legacy-2.0으로 되돌리고 nx4-kor를 다시 설치한다. 관리 앱은 다시 설치한 뒤에 연다(PR #52 리뷰 7)
mkdir -p $R/data/nx4-kor/backup; echo 0 > $R/data/nx4-kor/backup/wifi_on; rm -f $T/stublog
pset plan-same plan-oldgone plan-new; mapnew
ts $U
check "USB 설치기: 2.1.0이 설치됐는데 2.0.x 기록(backup)이 남았으면 2.1.0을 빼고(engine remove) 적용 → legacy-2.0으로 되돌림 → nx4-kor 다시 설치 → 관리 앱" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove nx4-kor") -lt $(at "engine apply") ] && [ $(at "engine apply") -lt $(at "nx4-kor.zip") ] && [ $(at "nx4-kor.zip") -lt $(at "StatusActivity") ] && grep -q "^legacy-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old " $T/stublog && [ ! -d $R/data/nx4-kor ] && [ -f $HD/mods/nx4-kor/mod.json ] && [ "$(pg state)" = reboot ]' || { cat $T/ts.out; cat $T/calls; cat $T/stublog; }
mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog; legoff
ts $U
check "  같은 차인데 스틱에 legacy-2.0이 없으면 아무것도 바꾸지 않고 멈춤(2.0.x USB로 안내, 기록 그대로)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "2.0.x 릴리스 USB(v2.0.4-beta.1)의 NX4/UNINSTALL" $T/ts.out && ! engcalls && [ -d $R/data/nx4-kor/backup ] && [ ! -f $PG ]'
legon; rm -rf $R/data/nx4-kor
# 2.1.0 이후의 기록만 남은 차: 스틱의 사본으로 정리한 뒤 설치
rm -rf $HD/mods/nx4-kor $R/data/nx4-kor; mkdir -p $R/data/nx4-kor/logs; rm -f $T/stublog
pset plan-new; mapnew
ts $U
check "USB 설치기: nx4-kor 없이 2.1.0 이후의 기록만 남았으면 스틱의 사본(uninstall.sh)으로 정리한 뒤 설치" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$R/data/local/tmp/nx4-kor-usb/payload " $T/stublog && [ ! -d $R/data/nx4-kor ] && grep -q "^hmgapid engine install .*/nx4-kor.zip$" $T/calls && [ "$(pg state)" = reboot ]' || cat $T/ts.out
# 지우기: nx4-kor만(공식 무선 모드·map은 남김). UNINSTALL-ALL이면 공식 무선 모드도
pset plan-krfork
# HMG-API 폴더에 남는 기록·설정(engine remove가 남김)과 관리 앱의 작업 파일도 지운다(2026-12-11 사용자 결정). 공식 무선 모드의 것은 둔다
ileft() { mkdir -p $HD/logs/nx4-kor $HD/logs/wireless-carplay-aa $HD/settings $HD/public $R/data/local/tmp/nx4-kor; : > $HD/logs/nx4-kor/launch.log; : > $HD/logs/wireless-carplay-aa/x.log; echo '{}' > $HD/settings/nx4-kor.json; echo '{}' > $HD/settings/wireless-carplay-aa.json; echo x > $R/data/local/tmp/nx4-kor-status.txt; echo x > $HD/public/nx4-kor-diag.txt; }
: > $K/UNINSTALL; : > $T/ap-running; rm -f $T/stublog; mkdir -p $R/data/nx4-kor/logs; ileft
ts $U
check "USB 설치기: UNINSTALL이면 설치된 모드의 uninstall.sh로 되돌리고 모드를 지움, 공식 무선 모드·map은 남김" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$HD/mods/nx4-kor " $T/stublog && grep -qx "hmgapid engine remove nx4-kor" $T/calls && [ ! -d $HD/mods/nx4-kor ] && ! grep -q "engine remove wireless-carplay-aa" $T/calls && [ -f $HD/mods/wireless-carplay-aa/mod.json ] && [ -f $HD/state/local-map.json ] && grep -q "NX4 KOR를 지웠습니다. 재부팅합니다." $T/ts.out'
check "  UNINSTALL: 이 모드가 남긴 기록·설정(logs/nx4-kor, settings/nx4-kor.json, /data/local/tmp/nx4-kor*, public/nx4-kor-*)도 지우고 공식 무선 모드의 것은 둠" \
  '[ ! -e $HD/logs/nx4-kor ] && [ ! -e $HD/settings/nx4-kor.json ] && [ ! -e $R/data/local/tmp/nx4-kor ] && [ ! -e $R/data/local/tmp/nx4-kor-status.txt ] && [ ! -e $HD/public/nx4-kor-diag.txt ] && [ -f $HD/logs/wireless-carplay-aa/x.log ] && [ -f $HD/settings/wireless-carplay-aa.json ] && grep -q "남은 것 지움: /data/hmgapi/settings/nx4-kor.json" $K/install.log' || { cat $T/ts.out; ls -R $HD/logs $HD/settings; }
check "  UNINSTALL: 설치기 자신의 기록은 스틱(NX4/install.log)에 옮긴 뒤 차에서 지움, 확인(engine status) 줄을 남김" \
  '[ ! -e $R/data/local/tmp/nx4-kor-usb.log ] && [ ! -e $R/data/local/tmp/nx4-kor-usb ] && grep -q "확인: HMG-API가 맡은 파일·설정에 지운 모드의 몫이 없음" $K/install.log && grep -qx "hmgapid engine status" $T/calls'
ts $U
check "USB 설치기: 지울 것이 없으면 아무것도 하지 않음" '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "설치되어 있지 않습니다" $T/ts.out && ! grep -q "engine remove" $T/calls'
# 모드는 HMG-API 앱에서 지웠고 /data/nx4-kor 없이 작은 기록만 남은 차: 그것만 지우고 재부팅하지 않는다(예전에는 "설치되어 있지 않습니다"로 남김)
mkdir -p $HD/logs/nx4-kor; echo x > $R/data/local/tmp/nx4-kor-notice.txt; echo x > $R/data/local/tmp/nx4-kor-nochip.txt.nx4
ts $U
check "USB 설치기: 모드 없이 작은 기록(/data/local/tmp/nx4-kor*(nochip.sh의 .nx4 임시 파일 포함), logs/nx4-kor)만 남았으면 그것만 지우고 재부팅하지 않음(HMG-API 모드는 건드리지 않음)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ ! -e $HD/logs/nx4-kor ] && [ ! -e $R/data/local/tmp/nx4-kor-notice.txt ] && [ ! -e $R/data/local/tmp/nx4-kor-nochip.txt.nx4 ] && grep -q "남은 기록만 지웠습니다. 재부팅하지 않아도 됩니다" $T/ts.out && ! grep -q "engine remove" $T/calls && [ -f $HD/mods/wireless-carplay-aa/mod.json ] && [ -f $HD/state/local-map.json ]' || cat $T/ts.out
# nx4-kor의 uninstall.sh가 실패해 모드 폴더가 남으면 지운 모드가 없으므로 engine status 확인을 하지 않고 "몫이 없음"도 남기지 않는다(PR #162 리뷰 2)
cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=-; printf '#!/bin/sh\nexit 1\n' > $HD/mods/nx4-kor/bin/uninstall.sh
ts $U
check "  uninstall.sh가 실패해 지운 모드가 없으면 engine status 확인을 건너뜀(\"몫이 없음\"을 남기지 않음)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && [ -d $HD/mods/nx4-kor ] && ! grep -qx "hmgapid engine status" $T/calls && ! grep -q "몫이 없음" $K/install.log' || cat $T/ts.out
rm -rf $HD/mods/nx4-kor
# 2.0.x 위에 adb·HMG-API 앱으로 2.1.0이 들어간 차: 2.1.0의 uninstall.sh는 2.0.x의 기록(backup)을 되돌리지 못해 그 폴더만 남긴다(PR #50 리뷰 2).
# UNINSTALL은 스틱의 legacy-2.0으로 마저 되돌린다. 그 uninstall.sh를 흉내: 모드 폴더와 backup 밖의 기록만 지움
cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=-
printf '#!/bin/sh\necho "new-uninstall NX4_APP=$NX4_APP $*" >> %s/stublog\nrm -rf $HMGDATA/mods/nx4-kor\nfor f in $NX4_ROOT/*; do [ "$f" = "$NX4_ROOT/backup" ] || rm -rf "$f"; done\nexit 0\n' $T > $HD/mods/nx4-kor/bin/uninstall.sh
mkdir -p $R/data/nx4-kor/backup $R/data/nx4-kor/logs; rm -f $T/stublog; pset plan-oldgone
ts $U
check "USB 설치기: UNINSTALL에서 2.1.0의 uninstall.sh가 2.0.x 기록(backup)을 남기면 스틱의 legacy-2.0으로 마저 되돌림(되돌리기 줄 적용)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ "$(grep -n "^new-uninstall" $T/stublog | cut -d: -f1)" -lt "$(grep -n "^legacy-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old " $T/stublog | cut -d: -f1)" ] && grep -qx "hmgapid engine apply" $T/calls && [ ! -d $R/data/nx4-kor ] && [ ! -d $HD/mods/nx4-kor ] && grep -q "지웠습니다" $T/ts.out && ! grep -q "되돌리지 못해 남겼습니다" $T/ts.out' || { cat $T/ts.out; cat $T/stublog; }
# 같은 차인데 스틱에 legacy-2.0이 없으면: nx4-kor는 지우고 2.0.x 기록은 남겼다고 화면(토스트)에도 알린다(#50 리뷰 9)
cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=-
printf '#!/bin/sh\necho "new-uninstall NX4_APP=$NX4_APP $*" >> %s/stublog\nrm -rf $HMGDATA/mods/nx4-kor\nfor f in $NX4_ROOT/*; do [ "$f" = "$NX4_ROOT/backup" ] || rm -rf "$f"; done\nexit 0\n' $T > $HD/mods/nx4-kor/bin/uninstall.sh
mkdir -p $R/data/nx4-kor/backup $R/data/nx4-kor/logs; rm -f $T/stublog; legoff
ts $U
check "  같은 차인데 스틱에 legacy-2.0이 없으면 nx4-kor는 지우고, 남긴 2.0.x 기록(backup)을 토스트로 알림(2.0.x USB로 안내)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^new-uninstall" $T/stublog && ! grep -q "^legacy-uninstall" $T/stublog && [ -d $R/data/nx4-kor/backup ] && grep -q "NX4 KOR를 지웠습니다. 재부팅합니다. 옛 NX4 KOR 2.0.x의 기록(/data/nx4-kor/backup)은 이 USB로 되돌리지 못해 남겼습니다" $T/ts.out' || { cat $T/ts.out; cat $T/stublog; }
legon; rm -rf $R/data/nx4-kor
# 모드는 HMG-API 앱에서 먼저 지웠고 기록만 남은 경우: 2.0.x 기록이면 멈춤, 2.1.0 이후의 기록이면 스틱의 사본(/data로 복사)으로 정리
mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog; legoff
ts $U
check "USB 설치기: UNINSTALL인데 모드 폴더 없이 2.0.x 기록(backup)만 남았고 스틱에 legacy-2.0이 없으면 지우지 않고 멈춤(2.0.x USB로 안내)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "2.0.x 릴리스 USB(v2.0.4-beta.1)의 NX4/UNINSTALL" $T/ts.out && [ -d $R/data/nx4-kor/backup ] && [ ! -f $T/stublog ] && ! grep -q "engine remove" $T/calls'
legon; pset plan-oldgone
ts $U
check "USB 설치기: UNINSTALL인데 모드 폴더 없이 2.0.x 기록만 남았으면 스틱의 legacy-2.0(사본)으로 되돌림(남은 되돌리기 줄은 적용, 모드 지우기는 부르지 않음)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^legacy-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old " $T/stublog && grep -qx "hmgapid engine apply" $T/calls && ! grep -q "engine remove" $T/calls && [ ! -d $R/data/nx4-kor ] && grep -q "지웠습니다" $T/ts.out' || { cat $T/ts.out; cat $T/calls; }
rm -rf $R/data/nx4-kor; mkdir -p $R/data/nx4-kor/logs; rm -f $T/stublog
ts $U
check "USB 설치기: 모드가 이미 지워졌어도 2.1.0 이후의 기록이 남았으면 스틱의 사본으로 정리" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$R/data/local/tmp/nx4-kor-usb/payload " $T/stublog && [ ! -d $R/data/nx4-kor ] && [ ! -d $R/data/local/tmp/nx4-kor-usb ]'
# 옛 2.0.x를 지울 때도 설치기가 먼저 빼고 되돌리기만 적용한 뒤 옛 판의 uninstall.sh(사본)를 돌린다
oldmod 2.0.4-beta.1; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog
pset plan-oldgone
ts $U
check "USB 설치기: UNINSTALL에 옛 2.0.x면 engine remove → 계획(되돌리기뿐) → apply → 옛 판 uninstall.sh(사본), 공식 무선 모드는 남김" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove nx4-kor") -lt $(at "engine apply") ] && grep -q "^old-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old *$" $T/stublog && [ ! -d $HD/mods/nx4-kor ] && [ ! -d $R/data/nx4-kor ] && ! grep -q "engine remove wireless-carplay-aa" $T/calls && grep -q "지웠습니다" $T/ts.out' || { cat $T/ts.out; cat $T/calls; }
rm -f $K/UNINSTALL
cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=-; mkdir -p $R/data/nx4-kor/logs; rm -f $T/stublog
: > $K/UNINSTALL-ALL; pset plan-krfork
ts $U
check "USB 설치기: UNINSTALL-ALL이면 nx4-kor를 지운 뒤 공식 무선 모드도 지우고(engine remove) 되돌리기를 적용, 남은 모드가 없어 map도 지움" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove nx4-kor") -lt $(at "engine remove wireless-carplay-aa") ] && [ $(at "engine remove wireless-carplay-aa") -lt $(at "engine apply") ] && [ ! -d $HD/mods/wireless-carplay-aa ] && [ ! -f $HD/state/local-map.json ] && [ ! -f $HD/state/map-check.json ] && grep -q "NX4 KOR, 공식 무선 모드를 지웠습니다. 재부팅합니다." $T/ts.out' || { cat $T/ts.out; cat $T/calls; }
wmod $WV; pset plan-krfork
ts $U
check "USB 설치기: UNINSTALL-ALL에 공식 무선 모드만 남았으면 그것만 지우고 적용, 결과 문구도 공식 무선 모드만(PR #52 리뷰 6)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapid engine remove wireless-carplay-aa" $T/calls && grep -qx "hmgapid engine apply" $T/calls && grep -q "^공식 무선 모드를 지웠습니다. 재부팅합니다." $T/ts.out && ! grep -q "NX4 KOR," $T/ts.out'
wmod $WV; pset plan-other
ts $U
check "USB 설치기: UNINSTALL-ALL에 공식 무선 모드만 남았으면 그것만 지우고, 계획에 다른 변경이 있으면 적용하지 않고 실패로 알림" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -qx "hmgapid engine remove wireless-carplay-aa" $T/calls && ! grep -q "engine apply" $T/calls && grep -q "변경 사항을 적용해 주세요(무선 모드 삭제)" $T/ts.out'
# UNINSTALL-ALL은 HMG-API까지 지운다(2026-12-11 사용자 결정): 차에 저장된 HMG-API 자신의 삭제(/data/hmgapi/uninstall.sh --purge)를 흉내낸다.
# 부른 인자를 적고, 종료 코드 huninst.rc(없으면 0)가 0이면 /data/hmgapi를 지우고 hmgapid를 옆으로 옮긴다(hmgback이 되돌림)
hmgset() { mkdir -p $HD; echo "version $1" > $HD/installed.txt; printf '#!/bin/sh\necho "hmgapi-uninstall $*" >> %s/calls\nr=$(cat %s/huninst.rc 2>/dev/null || echo 0)\n[ "$r" = 0 ] || exit $r\nrm -rf %s\nmv %s/bin/hmgapid %s/hmgapid.away\necho "HMG-API uninstalled."\n' $T $T $HD $T $T > $HD/uninstall.sh; }
hmgback() { [ -f $T/hmgapid.away ] && mv $T/hmgapid.away $T/bin/hmgapid; mkdir -p $HD/mods $HD/state; }
iall() { cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=-; wmod $WV; mkdir -p $R/data/nx4-kor/logs $HD/state; echo '{"whole": true}' > $HD/state/local-map.json; ileft; rm -f $T/stublog; }
hmgset 1.1.0; iall; pset plan-krfork
ts $U
check "USB 설치기: UNINSTALL-ALL이면 두 모드를 지우고 적용한 뒤 HMG-API도 HMG-API 자신의 삭제(uninstall.sh --purge)로 지움(/data/hmgapi째)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && [ $(at "engine remove wireless-carplay-aa") -lt $(at "engine apply") ] && [ $(at "engine apply") -lt $(at "hmgapi-uninstall --purge") ] && [ ! -d $HD ] && grep -q "NX4 KOR, 공식 무선 모드, HMG-API를 지웠습니다. 재부팅합니다." $T/ts.out && grep -q "HMG-API를 지움(/data/hmgapi와 hmgapid가 없음을 확인)" $K/install.log && [ ! -e $R/data/local/tmp/nx4-kor-usb.log ]' || { cat $T/ts.out; cat $T/calls; }
hmgback; hmgset 1.1.0-rc.10; iall; pset plan-krfork
ts $U
check "  HMG-API 1.1.0-rc.10(#397을 고친 판)도 지움" '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "hmgapi-uninstall --purge" $T/calls && [ ! -d $HD ]' || cat $T/ts.out
hmgback; hmgset 1.1.0-rc.8; iall; pset plan-krfork
ts $U
check "  HMG-API가 1.1.0-rc.10보다 낮으면(NEMESIS 1.17에서 지우면 Android가 뜨지 않음, #397) HMG-API는 남기고 까닭을 알림, 두 모드와 그 기록·설정, map은 지움" \
  '[ "$(cat $T/ts.rc)" = 0 ] && ! grep -q hmgapi-uninstall $T/calls && [ -f $HD/installed.txt ] && [ ! -d $HD/mods/wireless-carplay-aa ] && [ ! -e $HD/settings/wireless-carplay-aa.json ] && [ ! -e $HD/logs/wireless-carplay-aa ] && [ ! -e $HD/settings/nx4-kor.json ] && [ ! -f $HD/state/local-map.json ] && grep -q "NX4 KOR, 공식 무선 모드를 지웠습니다. 재부팅합니다. HMG-API는 지우지 않았습니다: HMG-API 1.1.0-rc.8는 1.1.0-rc.10보다 낮아" $T/ts.out' || cat $T/ts.out
hmgset 1.1.0; iall; mkdir -p $HD/mods/adb; echo '{"id": "adb"}' > $HD/mods/adb/mod.json; pset plan-krfork
ts $U
check "  다른 HMG-API 모드가 있으면 HMG-API와 map은 남기고 까닭을 알림(우리 두 모드는 지움)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && ! grep -q hmgapi-uninstall $T/calls && [ -f $HD/state/local-map.json ] && [ -d $HD/mods/adb ] && [ ! -d $HD/mods/nx4-kor ] && grep -q "HMG-API는 지우지 않았습니다: 다른 HMG-API 모드(adb)가 있습니다" $T/ts.out' || cat $T/ts.out
rm -rf $HD/mods/adb
hmgset 1.1.0; iall; pset plan-other
ts $U
check "  공식 무선 모드를 뺀 계획에 다른 변경이 섞여도 HMG-API를 지울 수 있으면 적용하지 않고 HMG-API 삭제(engine restore)에 맡김" \
  '[ "$(cat $T/ts.rc)" = 0 ] && ! grep -q "engine apply" $T/calls && grep -qx "hmgapi-uninstall --purge" $T/calls && [ ! -d $HD ] && grep -q "아래 HMG-API 지우기(engine restore)에 맡김" $K/install.log' || cat $T/ts.out
hmgback; hmgset 1.1.0; iall; pset plan-krfork; echo 1 > $T/huninst.rc
ts $U; rm -f $T/huninst.rc
check "  HMG-API 자신의 삭제가 실패하면 실패로 알림(HMG-API는 남음)" '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API를 지우지 못했습니다" $T/ts.out && [ -f $HD/installed.txt ]' || cat $T/ts.out
# 공식 무선 모드의 되돌리기 적용을 HMG-API 지우기에 맡겼는데(계획에 다른 변경) 그 삭제가 실패하면, 순정이 아닌 것이 남았으니
# "그 전 단계는 끝남" 대신 HMG-API 앱에서 적용하라고 알린다(PR #162 리뷰 1)
hmgback; hmgset 1.1.0; iall; pset plan-other; echo 1 > $T/huninst.rc
ts $U; rm -f $T/huninst.rc
check "  되돌리기를 HMG-API 지우기에 맡겼는데 그 삭제가 실패하면 적용하라고 알림(\"그 전 단계는 끝남\"이 아님)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "HMG-API를 지우지 못했습니다. 순정으로 되돌리지 못한 파일·설정이 남았습니다. HMG-API 앱에서 변경 사항을 적용해 주세요(무선 모드 삭제)." $T/ts.out && ! grep -q "그 전 단계는 끝남" $T/ts.out && ! grep -q "engine apply" $T/calls && grep -q "그 삭제에 맡긴 되돌리기가 끝나지 않음" $K/install.log' || cat $T/ts.out
# 확인(engine status): 지운 모드의 몫이 HMG-API가 맡은 파일에 남았는데 HMG-API를 지우지 않으면(여기서는 판이 낮음) 실패로 알리고 그 줄을 기록에 남긴다
hmgset 1.1.0-rc.8; iall; pset plan-krfork; echo "ok       /system/lib/libcarplaylog.so [wireless-carplay-aa] stock absent, expected 1234" > $T/status.out
ts $U; rm -f $T/status.out
check "  지운 모드의 몫이 engine status에 남고 HMG-API를 지우지 않으면 실패로 알림(그 줄을 기록에 남김)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "순정으로 되돌리지 못한 파일·설정이 남았습니다" $T/ts.out && grep -q "libcarplaylog.so \[wireless-carplay-aa\]" $K/install.log' || cat $T/ts.out
rm -f $HD/installed.txt $HD/uninstall.sh
rm -f $K/UNINSTALL-ALL
# HMG-API를 먼저 지운 뒤(hmgapid 없음): 일반 삭제는 모드 폴더를 남긴다 → 그 폴더의 uninstall.sh로, purge는 /data/hmgapi째 없다 → 스틱 사본으로
: > $K/UNINSTALL
ts0() { : > $T/calls; rm -f $K/install.log; (env -u NX4_APP PATH=$P0 ROOT=$R HMGAPID=$T/nohmgapid NX4_USB_DIRS=$U NX4_APP_WAIT=4 BOOT_ID=$T/bootid UPTIME=$T/uptime sh $B/usb/troubleShooter) > $T/ts.out 2>&1; echo $? > $T/ts.rc; }
mkdir -p $HD/mods $R/data/nx4-kor/logs; cp -R $F $HD/mods/nx4-kor; rm -f $HD/installed.txt $T/stublog
ts0
check "USB 설치기: HMG-API를 먼저 지운 뒤(일반 삭제)에도 UNINSTALL이 됨: 남은 모드 폴더의 uninstall.sh로 되돌리고 모드 폴더·앱을 지움" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$HD/mods/nx4-kor " $T/stublog && grep -qx "pm uninstall io.github.jayparklab.nx4kor" $T/calls && [ ! -d $HD/mods/nx4-kor ] && [ ! -d $R/data/nx4-kor ] && grep -q "지웠습니다" $T/ts.out && grep -q "HMG-API가 없음" $K/install.log'
mv $HD $T/hd.purged; mkdir -p $R/data/nx4-kor/backup; rm -f $T/stublog; legoff
ts0
check "USB 설치기: HMG-API를 먼저 완전 삭제(--purge)했고 2.0.x 기록만 남았는데 스틱에 legacy-2.0이 없으면 지우지 않고 멈춤(2.0.x USB로 안내)" \
  '[ "$(cat $T/ts.rc)" = 1 ] && grep -q "2.0.x 릴리스 USB" $T/ts.out && [ -d $R/data/nx4-kor/backup ] && [ ! -f $T/stublog ]'
legon
ts0
check "USB 설치기: HMG-API를 먼저 완전 삭제(--purge)했고 2.0.x 기록만 남았으면 스틱의 legacy-2.0(사본)으로 바로 되돌림(HMG-API 명령 없음)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^legacy-uninstall NX4_APP=$R/data/local/tmp/nx4-kor-usb/old " $T/stublog && [ ! -d $R/data/nx4-kor ] && ! grep -q "^hmgapid" $T/calls'
rm -rf $R/data/nx4-kor; mkdir -p $R/data/nx4-kor/logs
ts0
check "USB 설치기: HMG-API를 먼저 완전 삭제(--purge)한 뒤에도 2.1.0 이후의 기록이 남았으면 스틱의 사본으로 정리" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "^scripts/preun.sh NX4_APP=$R/data/local/tmp/nx4-kor-usb/payload " $T/stublog && [ ! -d $R/data/nx4-kor ]'
mv $T/hd.purged $HD
rm -f $K/UNINSTALL $T/plan.out.* $T/plan.n
area_end
