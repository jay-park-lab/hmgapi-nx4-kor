#!/bin/sh
# tests/mod/dongle.sh: USB Wi-Fi 동글(svc/dongle.sh)과 preun.sh 동글(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh dongle
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin dongle
part "l dongle.sh 부팅·지켜보기"
mkpkg; mkstatus
# --- svc/dongle.sh: USB Wi-Fi 동글 드라이버를 순정 자리에 걺(#48, #80 결정). 부팅 때 한 번, 상주 없음 ---
# 가짜 mount·umount: 받은 명령을 $T/mcalls에 적고, 가짜 mountinfo($MOUNTINFO)에 줄을 더하거나 뺀다. mountinfo의 4번째 칸은
# 원본 파일 시스템 안의 경로처럼 앞의 ${FAKEDATA}를 뗀다(차: /data의 /hmgapi/mods/nx4-kor/drivers/<드라이버>/bcmdhd.ko)
cat > $T/bin/mount <<E
#!/bin/sh
echo "mount \$*" >> $T/mcalls
[ -n "\$MOUNT_FAIL" ] && exit 1
[ "\$1" = -o ] && [ "\$2" = bind ] || exit 1
echo "99 20 179:13 \${3#\$FAKEDATA} \$4 rw,relatime shared:20 - ext4 /dev/block/data rw" >> "\$MOUNTINFO"
E
cat > $T/bin/umount <<E
#!/bin/sh
echo "umount \$*" >> $T/mcalls
[ -n "\$UMOUNT_FAIL" ] && exit 1
awk -v p="\$1" '\$5 == p { last = NR } { l[NR] = \$0 } END { for (i = 1; i <= NR; i++) if (i != last) print l[i] }' "\$MOUNTINFO" > "\$MOUNTINFO.t"
mv "\$MOUNTINFO.t" "\$MOUNTINFO"
E
# 가짜 AP 도구(hooks.jar ApTool 자리): 받은 인자를 적고 Android처럼 두 줄을 낸다
# APTOOL_UP: 껐다 켜기가 HAL에 우리 드라이버를 올려 AP가 뜬 것처럼 wlan0(올라옴)과 hostapd를 만든다
cat > $T/bin/fakeaptool <<E
#!/bin/sh
echo "aptool \$*" >> $T/mcalls
[ -n "\$APTOOL_FAIL" ] && { echo "projection AP didn't come on (state 14)"; exit 1; }
[ -n "\$APTOOL_UP" ] && { mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1234 root 0:00 hostapd x.conf" > $T/ps.out; }
echo "projection AP on"
echo "(it was 13)"
E
# 가짜 rmmod: 받은 명령과 그때의 initstate를 적고, 가짜 /proc/modules($PROCMOD)에서 그 줄을 뺀다(RMMOD_FAIL이면 실패)
cat > $T/bin/rmmod <<E
#!/bin/sh
echo "rmmod \$* \$(cat \$SYSMOD/\$1/initstate 2>/dev/null)" >> $T/mcalls
[ -n "\$RMMOD_FAIL" ] && exit 1
grep -v "^\$1 " "\$PROCMOD" > "\$PROCMOD.t"; mv "\$PROCMOD.t" "\$PROCMOD"
E
chmod +x $T/bin/mount $T/bin/umount $T/bin/fakeaptool $T/bin/rmmod
DM=$T/dm; DA=$DM/data/hmgapi/mods/nx4-kor
dgreset() {
  rm -rf $DM $T/dusb $T/dnet $T/dh $T/dsysmod $T/dslot $T/ddongle $T/mcalls $T/ps.out $T/dprocnet $T/dsdio $T/ddgres $T/dw $T/dproc $T/dnochip
  mkdir -p $DM/data/hmgapi/mods $T/dnet $T/dh/state $T/dh/wifi $T/dsysmod $T/dslot $T/dprocnet $T/dsdio
  echo "$DHDL" > $T/ddmesg   # 칩 없는 차: 순정 bcmdhd가 이번 부팅에 칩 켜기를 포기함
  cp -R $TP $DA
  for d in rtl88x2bu rtl8831bu; do mkdir -p $DA/drivers/$d; echo "fake $d" > $DA/drivers/$d/bcmdhd.ko; chmod 600 $DA/drivers/$d/bcmdhd.ko; done
  printf '0bda:b812 rtl88x2bu\n2357:012d rtl88x2bu\n0bda:b831 rtl8831bu\n0bda:b851 rtl8831bu\n' > $DA/drivers/usb-ids.txt
  echo stock > $T/dslot/bcmdhd.ko
  printf '%s\n' "20 1 179:12 / /system ro,relatime shared:20 - ext4 /dev/block/system ro" "21 1 179:13 / /data rw shared:21 - ext4 /dev/block/data rw" > $T/dmountinfo
  usbdev $T/dusb 1-1 1d74 3104; usbdev $T/dusb 4-1 0bda b831; echo 2 > $T/dusb/4-1/devnum   # 순정 LG 모뎀, 사용자 동글
  echo "projection wireless-carplay-aa" > $T/dh/state/wifi.txt
  : > $T/dmodules; : > $T/mcalls; : > $T/ps.out
  echo "3.00 1.00" > $T/duptime
}
dgrun() {
  (env PATH=$P0 BB=$T/bin/bb NX4_APP=$DA NX4_ROOT=$T/droot W=$T/dw BOOT_ID=$T/bootid UPTIME=$T/duptime WIFI_SEEN=$T/dseen SDIO=$T/dsdio NX4_DMESG=$T/ddmesg \
     SYSNET=$T/dnet HMGDATA=$T/dh USBDEV=$T/dusb KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/dmountinfo FAKEDATA=$DM/data PROCMOD=$T/dmodules \
     SYSMOD=$T/dsysmod PROCNET=$T/dprocnet DONGLE=$T/ddongle DGRES=$T/ddgres NOCHIP=$T/dnochip NX4_APTOOL=$T/bin/fakeaptool NX4_DONGLE_POLL=0.1 NX4_DONGLE_SPOLL=0.1 \
     NX4_DONGLE_FTRIES=100 NX4_DONGLE_STRIES=200 NX4_DONGLE_LIVE=3 NX4_DONGLE_WLAN=1 NX4_DONGLE_AP=1 NX4_DONGLE_WATCH=0 \
     "$@" sh $DA/svc/dongle.sh) > $T/dg.out 2>&1; echo $? > $T/dg.rc
}
# dgours: HAL이 이 자리의 우리 드라이버를 올린 것처럼 /sys/module/bcmdhd/parameters/rtw_country_code를 만든다(lib.sh ours_loaded)
dgours() { mkdir -p $T/dsysmod/bcmdhd/parameters; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; }
# dgcycle: 서비스가 동글을 건 뒤(기록이 생긴 뒤, 최대 10초) HAL이 우리 드라이버를 올리고(dgours), 포트 전원을 껐다 켠 것처럼 동글이
# 떨어졌다(0.3초) 장치 번호 3으로 다시 붙고, 그 뒤 wlan0이 생김($1: flags, 기본 0x1003 올라옴). 우리 것이 올라 있어야 다시 붙은
# 동글에 wlan0이 생기므로 서비스는 wlan0을 기다린다. 기록을 기다리는 것은 바쁜 PC에서 서비스가 늦게 시작해 이미 바뀐 장치 번호를
# 처음 값으로 읽지 않게 하려는 것(PR #99 리뷰 중 그렇게 멈춤)
dgcycle() { ( _w=0; until [ -s $T/ddongle ] || [ $_w -ge 200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; dgours; /bin/sleep 0.2; rm -rf $T/dusb/4-1; /bin/sleep 0.3; usbdev $T/dusb 4-1 0bda b831; echo 3 > $T/dusb/4-1/devnum; mkdir -p $T/dnet/wlan0; echo ${1:-0x1003} > $T/dnet/wlan0/flags ) & }
mounted() { awk -v p=$T/dslot/bcmdhd.ko '$5 == p { r = $4 } END { print r }' $T/dmountinfo; }
dgreset; echo "1234 root 0:00 hostapd -e /data/misc/wifi/entropy.bin /data/misc/wifi/hostapd.conf" > $T/ps.out; dgcycle; _dc=$!; dgrun; wait $_dc
check "dongle.sh: 꽂힌 동글(0bda:b831)에 맞는 rtl8831bu를 순정 자리에 bind mount(644), 기록 한 줄(부팅 id·USB ID·드라이버·부팅 뒤 초, 644), 포트 끄고 켜기(장치 번호 2→3) 뒤 wlan0 올라옴·hostapd 돎이면 AP는 두고 끝남" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && [ "$(mounted)" = /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko ] && [ "$(ls -l $DA/drivers/rtl8831bu/bcmdhd.ko | cut -c1-10)" = "-rw-r--r--" ] && [ "$(cat $T/ddongle)" = "test-boot-id 0bda:b831 rtl8831bu 3" ] && [ "$(ls -l $T/ddongle | cut -c1-10)" = "-rw-r--r--" ] && grep -q "동글 0bda:b831(4-1): rtl8831bu 드라이버를 $T/dslot/bcmdhd.ko에 걺(부팅 뒤 3초)" $T/dg.out && grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 2 → 3" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out && ! grep -q aptool $T/mcalls' || { cat $T/dg.out $T/mcalls; }
dgreset; cat $T/bootid > $T/dh/wifi/ap.boot; dgcycle 0x1002; _dc=$!; dgrun; wait $_dc
check "  다시 붙은 뒤 AP가 없고(wlan0 내려감, hostapd 없음) HMG-API가 이번 부팅에 띄웠다고 적었으면(ap.boot) AP를 한 번 껐다 켬(ApTool restart), 그 결과를 한 줄로" \
  '[ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "AP가 없음(HMG-API 지기는 이번 부팅에 띄웠다고 적음, wlan0 내려감, hostapd 없음): AP를 껐다 켬" $T/dg.out && grep -q "AP 껐다 켜기: projection AP on (it was 13) (종료 코드 0)" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo other-boot > $T/dh/wifi/ap.boot; dgcycle 0x1002; _dc=$!; dgrun APTOOL_UP=1; wait $_dc
check "  HMG-API 지기가 아직 띄우지 못했어도(ap.boot가 지난 부팅 것) 기다린 뒤 AP가 없으면 맡기지 않고 직접 껐다 켬(지기가 AP를 켜진 것으로 보고 손대지 않는 경우, #107), 뜨면 ok" \
  '[ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "AP가 없음(HMG-API 지기는 아직 띄우지 못함, wlan0 내려감, hostapd 없음): AP를 껐다 켬" $T/dg.out && grep -q "AP 떠 있음(wlan0 올라옴, hostapd 돎)$" $T/dg.out && ! grep -q "맡김" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; cat $T/bootid > $T/dh/wifi/ap.boot; cat $T/bootid > $T/dh/wifi/ap.fail; dgcycle 0x1002; _dc=$!; dgrun; wait $_dc
check "  껐다 켰는데도 NX4_DONGLE_AP초 뒤 AP가 없으면 ap.boot·ap.fail을 지워 지기가 다시 시도하게 함(#107)" \
  '[ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && [ ! -e $T/dh/wifi/ap.boot ] && [ ! -e $T/dh/wifi/ap.fail ] && grep -q "AP가 아직 없음(1초): HMG-API 지기의 이번 부팅 기록(ap.boot)을 지워 지기가 다시 시도하게 함" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "80.00 1.00" > $T/duptime; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out; dgrun
check "  부팅 뒤 NX4_DONGLE_SETTLE(75)초가 지나면 포트 끄고 켜기를 기다리지 않고 AP를 봄(늦게 시작해도 끝이 있음)" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "부팅 뒤 80초까지 동글이 다시 붙지 않음" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out' || cat $T/dg.out
dgreset; echo "80.00 1.00" > $T/duptime; dgours; dgrun NX4_DONGLE_WLAN=0 APTOOL_UP=1
check "  우리 드라이버가 올라 있는데 wlan0이 생기지 않아도 맡기고 끝내지 않고 AP를 껐다 켜 HAL이 드라이버를 다시 올리게 함(#107), 뜨면 ok" \
  '[ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "우리 드라이버가 올라 있음: wlan0을 기다림(0초까지)" $T/dg.out && grep -q "wlan0이 생기지 않음(0초): AP를 껐다 켜 HAL이 드라이버를 다시 올리게 함" $T/dg.out && grep -q "AP가 없음(HMG-API 지기는 아직 띄우지 못함, wlan0 없음, hostapd 없음)" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out' || cat $T/dg.out $T/mcalls
# 12-02·03 차 기록: HAL은 AP를 껐다 켤 때에야 우리 드라이버를 올려(12-03 드라이버 등록 줄 65.8초, 껐다 켠 뒤) wlan0 20초 기다림이
# wlan0을 본 적 없이 첫 무선 연결만 늦췄다. 우리 것이 안 올라왔으면 기다리지 않는다. 기다리면 NX4_DONGLE_WLAN(8)초가 걸려 시간으로도 봄
dgreset; echo "80.00 1.00" > $T/duptime; _dw0=$(date +%s); dgrun NX4_DONGLE_WLAN=8 APTOOL_UP=1; _dw1=$(date +%s)
check "  우리 드라이버가 아직 올라오지 않았으면(/sys/module/bcmdhd/parameters/rtw_country_code 없음) wlan0을 기다리지 않고 곧바로 AP를 껐다 켬, 고른 쪽을 한 줄로, 뜨면 ok" \
  '[ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "우리 드라이버가 아직 올라오지 않음: wlan0을 기다리지 않음(AP를 껐다 켜면 HAL이 올림)" $T/dg.out && ! grep -q "wlan0을 기다림" $T/dg.out && ! grep -q "wlan0이 생기지 않음" $T/dg.out && grep -q "AP가 없음(HMG-API 지기는 아직 띄우지 못함, wlan0 없음, hostapd 없음): AP를 껐다 켬" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out && [ $((_dw1 - _dw0)) -lt 8 ]' || { echo "  걸린 시간 $((_dw1 - _dw0))초"; cat $T/dg.out $T/mcalls; }
dgreset; echo "80.00 1.00" > $T/duptime; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate; dgrun RMMOD_FAIL=1 NX4_DONGLE_WLAN=8 APTOOL_UP=1
check "  올라 있는 것이 순정 bcmdhd(rtw_country_code 없음, 내리지 못해 남음)면 우리 것이 아니니 wlan0을 기다리지 않고 껐다 켬" \
  'grep -q "먼저 올라 있던 bcmdhd(stock)를 내리지 못함" $T/dg.out && grep -q "우리 드라이버가 아직 올라오지 않음: wlan0을 기다리지 않음" $T/dg.out && ! grep -q "wlan0이 생기지 않음" $T/dg.out && [ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ]' || cat $T/dg.out $T/mcalls
# wlan0은 서비스가 기다리는 갈래 줄을 남긴 뒤에 만든다(정한 시간에 기대면 바쁜 PC에서 갈래보다 먼저 생겨 거짓으로 실패, PR #137 리뷰 1).
# 앞 시험의 출력을 읽지 않게 dg.out을 먼저 지운다
dgreset; echo "80.00 1.00" > $T/duptime; dgours; echo "1 root 0:00 hostapd x.conf" > $T/ps.out; rm -f $T/dg.out
( _w=0; until grep -q "우리 드라이버가 올라 있음" $T/dg.out 2>/dev/null || [ $_w -ge 200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags ) & _dc=$!; dgrun NX4_DONGLE_WLAN=5; wait $_dc
check "  우리 드라이버가 올라 있으면(포트 전원을 껐다 켜기 전에 HAL이 올림) wlan0을 기다리고, 그사이 생겨 AP가 떠 있으면 껐다 켜지 않음" \
  '! grep -q aptool $T/mcalls && grep -q "우리 드라이버가 올라 있음: wlan0을 기다림(5초까지)" $T/dg.out && ! grep -q "wlan0이 생기지 않음" $T/dg.out && grep -q "AP 떠 있음(wlan0 올라옴, hostapd 돎): 할 일 없음" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; : > $T/dseen; dgrun
check "  Wi-Fi 칩이 있는 내비(public/wifi-chip)면 아무것도 걸지 않음" '[ ! -s $T/mcalls ] && [ ! -e $T/ddongle ] && grep -q "Wi-Fi 칩이 있는 내비: 할 일 없음" $T/dg.out' || cat $T/dg.out
rm -f $T/dseen
dgreset; rm -f $DA/drivers/usb-ids.txt; dgrun
check "  묶음에 동글 드라이버가 없으면(NX4_DRIVERS 없이 만든 묶음) 아무것도 하지 않음" '[ ! -s $T/mcalls ] && grep -q "이 묶음에 동글 드라이버가 없음" $T/dg.out' || cat $T/dg.out
dgreset; rm -rf $T/dusb/4-1; echo "30.00 1.00" > $T/duptime; dgrun
check "  우리 드라이버가 받는 동글이 없으면(LG 모뎀만) 부팅 뒤 NX4_DONGLE_FIND(30)초에 끝냄(차의 데이터 포트 장치는 11.5~12초에 보임, PR #99 리뷰 1)" '[ "$(cat $T/dg.rc)" = 0 ] && [ ! -s $T/mcalls ] && [ ! -e $T/ddongle ] && grep -q "우리 드라이버가 받는 동글이 없음(부팅 뒤 30초)" $T/dg.out' || cat $T/dg.out
dgreset; rm -rf $T/dusb/4-1; dgrun NX4_DONGLE_FTRIES=3
check "  부팅 뒤 초가 멈춰 있어도(3초) 찾기는 NX4_DONGLE_FTRIES번 뒤 끝남" '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "우리 드라이버가 받는 동글이 없음(부팅 뒤 3초)" $T/dg.out' || cat $T/dg.out
dgreset; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out; dgrun NX4_DONGLE_STRIES=3
check "  부팅 뒤 초가 멈춰 있어도 포트 끄고 켜기 기다림은 NX4_DONGLE_STRIES번 뒤 끝나고 AP를 봄" '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "부팅 뒤 3초까지 동글이 다시 붙지 않음" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out' || cat $T/dg.out
dgreset; rm -rf $T/dusb/4-1; ( /bin/sleep 0.4; usbdev $T/dusb 4-1 2357 012d; echo 2 > $T/dusb/4-1/devnum ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
check "  부팅 뒤 FIND초 전이면 기다리다 늦게 보인 동글(TP-Link 2357:012d)에 rtl88x2bu를 걺" 'grep -qx "mount -o bind $DA/drivers/rtl88x2bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && grep -q "동글 2357:012d(4-1): rtl88x2bu" $T/dg.out' || cat $T/dg.out
dgreset; echo "99 20 179:13 /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko rw shared:20 - ext4 /dev/block/data rw" >> $T/dmountinfo; dgrun NX4_DONGLE_SETTLE=0
check "  이미 같은 드라이버가 걸려 있으면(서비스가 다시 돎) mount를 다시 하지 않음" '! grep -q "^mount" $T/mcalls && grep -q "rtl8831bu 드라이버를" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "99 20 179:13 /hmgapi/mods/nx4-kor/drivers/rtl88x2bu/bcmdhd.ko $T/dslot/bcmdhd.ko rw shared:20 - ext4 /dev/block/data rw" >> $T/dmountinfo; dgrun NX4_DONGLE_SETTLE=0
check "  이 모드의 다른 드라이버가 걸려 있으면 풀고 맞는 것을 걺" 'grep -qx "umount $T/dslot/bcmdhd.ko" $T/mcalls && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && [ "$(mounted)" = /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko ]' || cat $T/dg.out $T/mcalls
dgreset; echo "99 20 179:13 /data/other-mod/bcmdhd.ko $T/dslot/bcmdhd.ko rw shared:20 - ext4 /dev/block/data rw" >> $T/dmountinfo; dgrun NX4_DONGLE_SETTLE=0
check "  다른 것(다른 모드 등)이 걸려 있으면 건드리지 않음" '[ ! -s $T/mcalls ] && [ ! -e $T/ddongle ] && grep -q "다른 것이 걸려 있어 건드리지 않음" $T/dg.out' || cat $T/dg.out
dgreset; dgrun MOUNT_FAIL=1 NX4_DONGLE_SETTLE=0
check "  mount가 실패하면 알리고 끝냄(기록 없음)" '[ "$(cat $T/dg.rc)" = 0 ] && [ ! -e $T/ddongle ] && grep -q "rtl8831bu 드라이버를 $T/dslot/bcmdhd.ko에 걸지 못함" $T/dg.out' || cat $T/dg.out
dgreset; : > $T/dh/state/wifi.txt; dgrun
check "  프로젝션 AP를 요청한 모드가 없으면 걸기만 하고 끝냄(포트 끄고 켜기를 기다리지 않음)" '[ -s $T/ddongle ] && grep -q "프로젝션 AP를 요청한 모드가 없음: 걸기만 하고 끝냄" $T/dg.out && ! grep -q "다시 붙" $T/dg.out' || cat $T/dg.out
# 순정 bcmdhd가 먼저 올라 칩을 찾는 중(initstate coming, 차: 9.8~18초) → 끝난 뒤(live) 내림. HAL은 올라 있는 모듈을 다시 올리지 않으므로
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 1.2; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
check "  순정 bcmdhd(rtw_country_code 매개변수 없음)가 먼저 올라 칩을 찾는 중이면 끝나기(initstate live)를 기다려 rmmod 한 번(다음 Wi-Fi 요청에 HAL이 우리 것을 올림, PR #99 리뷰 1)" \
  '[ "$(grep -c "^rmmod" $T/mcalls)" = 1 ] && grep -qx "rmmod bcmdhd live" $T/mcalls && ! grep -q "^bcmdhd " $T/dmodules && grep -q "먼저 올라 있던 bcmdhd(stock)를 내림" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters $T/dprocnet/rtl88x2bu; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; echo live > $T/dsysmod/bcmdhd/initstate; dgrun NX4_DONGLE_SETTLE=0
check "  이 모드의 다른 드라이버(rtl88x2bu, /proc/net/rtl88x2bu)가 올라 있고 꽂힌 동글은 rtl8831bu면 내림" 'grep -qx "rmmod bcmdhd live" $T/mcalls && grep -q "먼저 올라 있던 bcmdhd(rtl88x2bu)를 내림" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters $T/dprocnet/rtl8851bu; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; dgrun NX4_DONGLE_SETTLE=0
check "  올라 있는 것이 꽂힌 동글의 드라이버(rtl8831bu, /proc/net/rtl8851bu)면 내리지 않음" '! grep -q "^rmmod" $T/mcalls && ! grep -q "먼저 올라 있던" $T/dg.out' || cat $T/dg.out
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate; dgrun RMMOD_FAIL=1 NX4_DONGLE_SETTLE=0
check "  내리지 못하면 이번 부팅에는 우리 것이 올라가지 않을 수 있다고 알리고 이어 감" '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "먼저 올라 있던 bcmdhd(stock)를 내리지 못함(live): HAL이 그것을 둔 채라" $T/dg.out' || cat $T/dg.out
# 칩이 있는 내비인데 HMG-API 표시 파일이 아직 없음: 서비스가 볼 때는 SDIO가 비었다가, 순정이 칩 찾기를 하는 동안(coming) 칩이 보임(PR #99 리뷰 8)
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 0.8; mkdir -p $T/dsdio/mmc1:0001:1; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
check "  칩 찾기가 끝날 때 Wi-Fi 칩(SDIO)이 보이면 순정 bcmdhd를 내리지 않고 건 것을 풀고 기록을 지움(표시 파일이 아직 없는 칩 차, PR #99 리뷰 8)" \
  '! grep -q "^rmmod" $T/mcalls && grep -qx "umount $T/dslot/bcmdhd.ko" $T/mcalls && [ -z "$(mounted)" ] && [ ! -e $T/ddongle ] && grep -q "Wi-Fi 칩이 보임" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 0.8; mkdir -p $T/dsdio/mmc1:0001:1; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun UMOUNT_FAIL=1 NX4_DONGLE_SETTLE=0; wait $_dc
check "  그때 건 것을 풀지 못하면 그렇다고 남김(재부팅하면 풀림, PR #99 리뷰 12)" '! grep -q "^rmmod" $T/mcalls && grep -q "두었지만 건 것을 풀지 못함(재부팅하면 풀림)" $T/dg.out && [ ! -e $T/ddongle ]' || cat $T/dg.out
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate; dgrun NX4_DONGLE_SETTLE=0
check "  순정 bcmdhd가 이번 부팅에 칩 켜기를 포기한 줄이 없으면 내리지 않음(동작 중일 수 있음)" '! grep -q "^rmmod" $T/mcalls && grep -q "칩 켜기를 포기한 줄이 없음: 내리지 않음" $T/dg.out' || cat $T/dg.out
dgreset; ( /bin/sleep 0.3; rm -rf $T/dusb/4-1 ) & _dc=$!; echo "3.00 1.00" > $T/duptime; ( /bin/sleep 0.8; echo "80.00 1.00" > $T/duptime ) & _du=$!; dgrun; wait $_dc $_du
check "  기다리는 동안 동글이 빠지면 끝냄(다시 꽂으면 켬)" '! grep -q aptool $T/mcalls && grep -q "동글이 빠짐: 끝냄" $T/dg.out' || cat $T/dg.out
dgreset; cat $T/bootid > $T/dh/wifi/ap.boot; cat $T/bootid > $T/dh/wifi/ap.fail; dgcycle 0x1002; _dc=$!; dgrun APTOOL_FAIL=1; wait $_dc
check "  AP를 껐다 켜지 못하면 HMG-API 지기의 이번 부팅 기록(ap.boot·ap.fail)을 지워 지기가 다시 시도하게 함(PR #99 리뷰 4)" \
  'grep -q "(종료 코드 1)" $T/dg.out && [ ! -e $T/dh/wifi/ap.boot ] && [ ! -e $T/dh/wifi/ap.fail ] && grep -q "지기가 다시 시도함" $T/dg.out' || cat $T/dg.out
# --- 6. 다시 붙는 동글 지켜보기(#107): 부팅 일이 끝난 뒤 NX4_DONGLE_WATCH초마다 USB 목록만 보고, 동글이 새로 붙거나 장치 번호가
# 바뀌면 --auto로 [무선 다시 붙이기]의 동글 켜기와 같은 일. 테스트는 NX4_DONGLE_WATCHN번만 돈다
dgreset; cat $T/bootid > $T/dnochip; rm -rf $T/dusb/4-1; echo "30.00 1.00" > $T/duptime
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; usbdev $T/dusb 4-1 0bda b831; echo 5 > $T/dusb/4-1/devnum ) & _dc=$!
dgrun NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=40 APTOOL_UP=1; wait $_dc
check "dongle.sh 6: 부팅 때 동글이 없었으면 지켜보다가, 나중에 꽂은 동글에 버튼 없이 드라이버를 걸고 AP를 껐다 켜 띄움(결과 파일은 버튼의 것이라 쓰지 않음), 칩 없음 기록을 지움, dongle.pid를 놓음" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "우리 드라이버가 받는 동글이 없음(부팅 뒤 30초)" $T/dg.out && grep -q "다시 붙는 동글을 지켜봄(0.2초마다 USB 장치 목록만 봄)" $T/dg.out && grep -q "동글 0bda:b831(4-1, 장치 번호 5)가 새로 붙음(부팅 뒤 30초): 켬" $T/dg.out && grep -q "\[다시 붙음\] 켜기 시작(부팅 뒤 30초)" $T/dg.out && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && [ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "AP 떠 있음(wlan0 올라옴, hostapd 돎)$" $T/dg.out && [ ! -e $T/ddgres ] && [ ! -e $T/dnochip ] && [ ! -e $T/dw/dongle.pid ] && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ]' || { cat $T/dg.out $T/mcalls; }
# 부팅 때 꽂혀 있어 AP까지 뜬 뒤, 뺐다 다시 꽂음(장치 번호 2 → 7): 한 번만 켜고(AP가 떠 있으면 할 일 없음), 빠진 것도 남김
dgreset; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out
# 빼기는 지켜보기가 시작된 뒤에(그 줄이 나온 뒤) 한다: 바쁜 PC에서 부팅 일이 늦게 끝나도 빠진 때를 보게
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; rm -rf $T/dusb/4-1; /bin/sleep 0.8; usbdev $T/dusb 4-1 0bda b831; echo 7 > $T/dusb/4-1/devnum ) & _dc=$!
dgrun NX4_DONGLE_SETTLE=0 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=40; wait $_dc
check "  부팅 뒤 뺐다 다시 꽂으면(장치 번호 바뀜) 한 번 다시 켬(AP가 떠 있으면 할 일 없음), 빠진 때도 남김, 다시 켠 뒤 같은 동글로 되풀이하지 않음" \
  'grep -q "동글이 빠짐(다시 꽂으면 켬)" $T/dg.out && grep -q "동글 0bda:b831(4-1, 장치 번호 7)가 새로 붙음" $T/dg.out && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ] && [ "$(grep -c "할 일 없음" $T/dg.out)" -ge 2 ] && ! grep -q aptool $T/mcalls' || cat $T/dg.out
dgreset; : > $T/dseen; dgrun NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=3
check "  Wi-Fi 칩이 있는 내비, 동글 드라이버가 없는 묶음, 다른 것이 자리에 걸린 경우에는 지켜보지 않음" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "Wi-Fi 칩이 있는 내비: 할 일 없음" $T/dg.out && ! grep -q "지켜봄" $T/dg.out && grep -q "chip|nodrivers|other|fail) ;; \*) replug_watch" $DA/svc/dongle.sh' || cat $T/dg.out
rm -f $T/dseen
# 칩 있는 내비인데 HMG-API 표시 파일이 아직 없는 첫 부팅: 1의 확인 때는 SDIO 칩이 안 보였다가(약 10초에 보임) 동글을 찾는 동안
# 보이면, 지켜보기 전에 다시 보고 남지 않음(PR #113 리뷰 1)
# 차례를 시각 하나에 기대지 않게(PR #113 리뷰 7): 찾기는 부팅 뒤 초가 3에 멈춰 있어 끝나지 않고 돈다. 서비스가 dongle.pid를 쓴 뒤
# (1의 칩 확인은 바로 그 뒤) 칩을 만들고, 칩을 만든 뒤에야 부팅 뒤 초를 30으로 바꿔 찾기를 끝낸다. 그래서 지켜보기 전에는 늘 칩이 있다
dgreset; rm -rf $T/dusb/4-1
( _w=0; until [ -s $T/dw/dongle.pid ] || [ $_w -ge 200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done
  /bin/sleep 0.5; mkdir -p $T/dsdio/mmc1:0001:1; echo "30.00 1.00" > $T/duptime ) & _dc=$!
dgrun NX4_DONGLE_FTRIES=1000000 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=3; wait $_dc
check "  1에서 못 본 SDIO 칩이 동글을 찾는 동안 보이면(표시 파일이 아직 없는 칩 차의 첫 부팅) 지켜보지 않고 끝남(PR #113 리뷰 1)" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "우리 드라이버가 받는 동글이 없음(부팅 뒤 30초)" $T/dg.out && grep -q "Wi-Fi 칩이 보임: 다시 붙는 동글을 지켜보지 않음" $T/dg.out && ! grep -q "지켜봄(" $T/dg.out' || cat $T/dg.out
# 동글 켜기 결과 앞의 상태 쓰기는 status.sh --once: 상태 파일만 쓰고 설치 대기를 남기지 않음(PR #113 리뷰 3)
# status.sh --once를 실제로 돌린다(설치 진행 중 기록도 둠): 상태 파일은 쓰고, 설치 대기 pid는
# 남기지 않음(PR #113 리뷰 8). 틀려서 설치 대기가 떴으면 테스트가 끝내 둔다(감시자는 #82에서 없앰)
rm -rf $T/ow $T/once.txt $T/oprog; mkdir -p $T/ow; echo "state=run" > $T/oprog
(env PATH=$P0 BB=$T/bin/bb APP=$TP W=$T/ow HMGDATA=$SH PROG=$T/oprog BOOT_ID=$T/bootid UPTIME=$T/suptime \
   WIFI_SEEN=$T/wifiseen SDIO=$T/nosdio SYSNET=$T/sysnet PROCNET=$T/procnet PROC=$T/sproc STATUS=$T/once.txt SRC=$T/softap.conf \
   HMGINST=$T/sinst HMGLOG=$T/shlog HOOKSTARTS=$T/shook/starts NX4_DMESG=$T/sdmesg NOCHIP=$T/snochip USBDEV=$T/susb \
   NX4_APLOG=$T/ow/ap.log sh $TP/bin/status.sh --once) > $T/once.out 2>&1
/bin/sleep 0.3
[ -s $T/ow/wait.pid ] && kill $(cut -d' ' -f1 $T/ow/wait.pid) 2>/dev/null
_once=$(ls $T/ow | tr '\n' ' ')
# 같은 환경에서 인자 없이 돌리면 설치 대기 pid를 남긴다(이 테스트가 늘 통과하는 것이 아님을 보임). 띄운 설치 대기는 끝낸다
rm -rf $T/ow2; mkdir -p $T/ow2
(env PATH=$P0 BB=$T/bin/bb APP=$TP W=$T/ow2 HMGDATA=$SH PROG=$T/oprog BOOT_ID=$T/bootid UPTIME=$T/suptime \
   WIFI_SEEN=$T/wifiseen SDIO=$T/nosdio SYSNET=$T/sysnet PROCNET=$T/procnet PROC=$T/sproc STATUS=$T/once2.txt SRC=$T/softap.conf \
   HMGINST=$T/sinst HMGLOG=$T/shlog HOOKSTARTS=$T/shook/starts NX4_DMESG=$T/sdmesg NOCHIP=$T/snochip USBDEV=$T/susb \
   NX4_APLOG=$T/ow2/ap.log sh $TP/bin/status.sh) > $T/once2.out 2>&1
/bin/sleep 0.5
[ -s $T/ow2/wait.pid ] && kill $(cut -d' ' -f1 $T/ow2/wait.pid) 2>/dev/null
check "  결과 앞의 상태 쓰기는 status.sh --once: 실제로 돌리면 상태 파일만 쓰고 설치 대기를 남기지 않음(인자 없이 돌리면 남김), 감시자 파일은 어느 쪽도 쓰지 않음(#82), dongle.sh가 그것을 부름(PR #113 리뷰 3·8)" \
  'grep -q "^verdict=" $T/once.txt && [ ! -e $T/ow/wait.pid ] && [ -s $T/ow2/wait.pid ] && ! ls $T/ow $T/ow2 | grep -q watch && grep -q "APP=\$NX4_APP sh \$NX4_APP/bin/status.sh --once" $DA/svc/dongle.sh' || { cat $T/once.out; echo "ow: $_once"; ls $T/ow2; }
# 지켜보기는 셸 안에서만 USB 목록을 읽는다(글롭·read, 외부 명령 없음): 5초마다 프로세스를 띄우지 않게
_usg=$(sed -n '/^usb_sig() {/,/^}/p' $DA/svc/dongle.sh)
check "  지켜보기의 USB 목록 읽기(usb_sig)는 외부 명령 없이 셸 안에서만(글롭과 read), 기본 5초마다" \
  'echo "$_usg" | grep -q "read -r _un" && ! echo "$_usg" | grep -qE "\\\$\(|cat |\\\$BB|ls " && grep -q "^WATCH=\${NX4_DONGLE_WATCH:-5}$" $DA/svc/dongle.sh' || echo "$_usg"
part "l2 dongle.sh --now(동글 켜기)"
# --- svc/dongle.sh --now <요청 id>: 동글 켜기(#60. 2026-12-05부터 관리 앱 [무선 다시 붙이기]의 svc/reconnect.sh가 부름). 결과(DGRES)와
# 누르기 전·뒤 기록($W/dongle-*.txt) ---
dgv() { awk -F= -v k="$1" '$1 == k { print substr($0, length(k) + 2) }' $T/ddgres; }
# 부팅 뒤 오래(500초) 지나 꽂은 동글, 순정 bcmdhd가 부팅 때 포기한 채 남음, AP 없음 → 걸고, 순정을 내리고, AP를 껐다 켜 뜸
dgreset; echo "500.00 1.00" > $T/duptime; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate
printf '%s\n' "$DHDL" "<6>[  400.100000] usb 4-1: new high-speed USB device number 2 using ehci-platform" "<6>[  400.200000] usb 4-1: SerialNumber: 00e04c000001" "<6>[  401.000000] wlan0: authenticated with 12:34:56:ab:cd:ef" > $T/ddmesg
# 동글 인터페이스에 붙은 드라이버(sysfs의 driver 링크)
mkdir -p $T/dusbdrv/rtl8851bu; mkdir -p $T/dusb/4-1/4-1:1.0; ln -s $T/dusbdrv/rtl8851bu $T/dusb/4-1/4-1:1.0/driver
dgnow() { _dn=$1; shift; (env PATH=$P0 BB=$T/bin/bb NX4_APP=$DA NX4_ROOT=$T/droot W=$T/dw BOOT_ID=$T/bootid UPTIME=$T/duptime WIFI_SEEN=$T/dseen SDIO=$T/dsdio NX4_DMESG=$T/ddmesg \
     SYSNET=$T/dnet HMGDATA=$T/dh USBDEV=$T/dusb KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/dmountinfo FAKEDATA=$DM/data PROCMOD=$T/dmodules \
     SYSMOD=$T/dsysmod PROCNET=$T/dprocnet DONGLE=$T/ddongle DGRES=$T/ddgres NOCHIP=$T/dnochip NX4_APTOOL=$T/bin/fakeaptool NX4_DONGLE_POLL=0.1 NX4_DONGLE_SPOLL=0.1 \
     NX4_DONGLE_FTRIES=20 NX4_DONGLE_STRIES=200 NX4_DONGLE_LIVE=3 NX4_DONGLE_WLAN=1 NX4_DONGLE_AP=1 NX4_STATUS_CMD=$T/bin/fakestatus \
     "$@" sh $DA/svc/dongle.sh --now $_dn) > $T/dg.out 2>&1; echo $? > $T/dg.rc; }
# 가짜 상태 쓰기(bin/status.sh 자리, #111): 불린 때 결과 파일이 이미 있었는지와 그때 hostapd가 돌았는지를 적는다
cat > $T/bin/fakestatus <<E
#!/bin/sh
echo "status dgres=\$([ -e $T/ddgres ] && echo yes || echo no) ap=\$(grep -q hostapd $T/ps.out 2>/dev/null && echo yes || echo no)" >> $T/dstatus.calls
E
chmod +x $T/bin/fakestatus
dgnow 777001 APTOOL_UP=1
check "dongle.sh --now: 오래전에 꽂은 동글에 드라이버를 걸고, 포기한 순정 bcmdhd를 내리고, AP가 없으니 껐다 켬(뜸), 결과 id·boot·code=ok·usb·drv(644)" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && grep -qx "rmmod bcmdhd live" $T/mcalls && grep -qx "aptool restart" $T/mcalls && [ "$(dgv id)" = 777001 ] && [ "$(dgv boot)" = test-boot-id ] && [ "$(dgv code)" = ok ] && [ "$(dgv usb)" = 0bda:b831 ] && [ "$(dgv drv)" = rtl8831bu ] && [ "$(ls -l $T/ddgres | cut -c1-10)" = "-rw-r--r--" ] && grep -q "동글이 붙은 지 오래됨(부팅 뒤 400초)" $T/dg.out && ! grep -q "다시 붙지 않음" $T/dg.out' || { cat $T/dg.out $T/mcalls; }
check "  누르기 전·뒤 기록(\$W/dongle-before.txt·after.txt): USB 장치와 붙은 드라이버·자리·bcmdhd·/proc/modules·wlan0·hostapd·커널 줄, 일련번호 줄은 빼고 MAC 꼴 값은 가림(PR #100 리뷰 3), 다 끝나면 dongle.pid를 지움" \
  'grep -q "^usb 4-1 0bda:b831 devnum=2 speed= driver=rtl8851bu$" $T/dw/dongle-before.txt && grep -qx "bcmdhd 1234567 0 - Live 0xbf000000" $T/dw/dongle-before.txt && grep -qx -- "-- /proc/modules" $T/dw/dongle-before.txt && ! grep -qi "serialnumber" $T/dw/dongle-before.txt $T/dw/dongle-after.txt && ! grep -q "00e04c000001" $T/dw/dongle-after.txt && grep -q "usb 4-1: new high-speed USB device number 2" $T/dw/dongle-after.txt &&grep -qx "slot=none" $T/dw/dongle-before.txt && grep -q "^bcmdhd=stock initstate=live" $T/dw/dongle-before.txt && grep -qx "hostapd=no" $T/dw/dongle-before.txt && grep -qx "slot=rtl8831bu" $T/dw/dongle-after.txt && grep -q "^wlan0=yes flags=0x1003" $T/dw/dongle-after.txt && grep -qx "hostapd=yes" $T/dw/dongle-after.txt && grep -q "authenticated with xx:xx:xx:xx:xx:xx" $T/dw/dongle-after.txt && ! grep -q "12:34:56" $T/dw/dongle-after.txt && [ ! -e $T/dw/dongle.pid ]' || { cat $T/dw/dongle-before.txt $T/dw/dongle-after.txt; }
check "  결과를 쓰기 바로 앞에 상태 파일을 한 번 새로 씀(그때 AP가 떠 있음): 관리 앱이 결과를 받고 다시 읽은 판정 띠가 결과와 맞게(#111)" \
  '[ "$(cat $T/dstatus.calls)" = "status dgres=no ap=yes" ]' || cat $T/dstatus.calls
rm -f $T/dstatus.calls
# 막 꽂은 동글(부팅 뒤 497초에 붙음, 지금 500초): 순정이 약 8초 뒤 포트 전원을 껐다 켬 → 다시 붙을 때까지 기다림
dgreset; echo "500.00 1.00" > $T/duptime; printf '%s\n' "$DHDL" "<6>[  497.100000] usb 4-1: new high-speed USB device number 2 using ehci-platform" > $T/ddmesg
dgcycle; _dc=$!; dgnow 777002 APTOOL_UP=1; wait $_dc
check "  막 꽂은 동글이면 순정의 포트 끄고 켜기(장치 번호가 바뀜)를 붙은 때+20초까지 기다린 뒤 AP를 봄" 'grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 2 → 3" $T/dg.out && [ "$(dgv code)" = ok ]' || cat $T/dg.out
dgreset; echo "500.00 1.00" > $T/duptime; : > $T/ddmesg; dgnow 777003 APTOOL_UP=1
check "  붙은 때를 모르면(커널 줄 없음) 기다리지 않음" 'grep -q "동글이 붙은 때를 모름" $T/dg.out && [ "$(dgv code)" = ok ]' || cat $T/dg.out
dgreset; rm -rf $T/dusb/4-1; dgnow 777004 NX4_DONGLE_FTRIES=3
check "  동글이 없으면 code=nodongle(찾기는 지금부터 NX4_DONGLE_NOWFIND초·횟수 상한), 아무것도 걸지 않음" '[ "$(dgv code)" = nodongle ] && [ "$(dgv id)" = 777004 ] && [ ! -s $T/mcalls ] && [ -s $T/dw/dongle-after.txt ]' || cat $T/dg.out
dgreset; echo "500.00 1.00" > $T/duptime; : > $T/ddmesg; dgnow 777005 APTOOL_FAIL=1
check "  AP를 껐다 켜지 못하면 code=noap, 지기의 이번 부팅 기록을 지움" '[ "$(dgv code)" = noap ] && grep -q "(종료 코드 1)" $T/dg.out' || cat $T/dg.out
dgreset; echo "500.00 1.00" > $T/duptime; : > $T/ddmesg; dgnow 777006
check "  AP를 껐다 켰는데도 wlan0·hostapd가 없으면 code=noap, ap.boot를 지워 지기가 다시 시도하게 함" '[ "$(dgv code)" = noap ] && grep -q "AP가 아직 없음(1초): HMG-API 지기의 이번 부팅 기록(ap.boot)을 지워" $T/dg.out' || cat $T/dg.out
dgreset; : > $T/dh/state/wifi.txt; dgnow 777007
check "  프로젝션 AP 요청이 없으면 걸기만 하고 code=noproj" '[ "$(dgv code)" = noproj ] && grep -q "^mount" $T/mcalls && ! grep -q aptool $T/mcalls' || cat $T/dg.out
dgreset; : > $T/dseen; dgnow 777008
check "  Wi-Fi 칩이 있는 내비면 code=chip" '[ "$(dgv code)" = chip ] && [ ! -s $T/mcalls ]' || cat $T/dg.out
rm -f $T/dseen
dgreset; mkdir -p $T/dw $T/dproc/4242; echo "4242 test-boot-id" > $T/dw/dongle.pid; dgnow 777009 PROC=$T/dproc
check "  부팅 서비스(같은 부팅의 dongle.pid, 살아 있음)가 도는 중이면 하지 않고 code=busy" '[ "$(dgv code)" = busy ] && [ ! -s $T/mcalls ] && grep -qx "4242 test-boot-id" $T/dw/dongle.pid' || cat $T/dg.out
dgreset; mkdir -p $T/dw; echo "4242 other-boot" > $T/dw/dongle.pid; dgnow 777010 PROC=$T/dproc APTOOL_UP=1
check "  지난 부팅의 dongle.pid는 보지 않음" '[ "$(dgv code)" = ok ]' || cat $T/dg.out
dgreset; echo "500.00 1.00" > $T/duptime; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate
: > $T/ddmesg; cat $T/bootid > $T/unochip.dg; dgnow 777011 APTOOL_UP=1 NOCHIP=$T/unochip.dg
check "  순정의 포기한 줄이 링 버퍼에서 밀려났어도 nochip.sh의 이번 부팅 칩 없음 기록이 있으면 순정을 내림, AP를 띄우면 그 기록을 지움(관리 앱이 실제 AP를 봄, #107)" \
  'grep -qx "rmmod bcmdhd live" $T/mcalls && [ "$(dgv code)" = ok ] && [ ! -e $T/unochip.dg ] && grep -q "동글로 AP를 띄워 이번 부팅의 칩 없음 기록을 지움" $T/dg.out' || cat $T/dg.out
rm -f $T/unochip.dg
# 동글 켜기·다시 붙음(dongle.sh --now·--auto)은 다른 [무선 다시 붙이기](#122)가 도는 동안 하지 않는다(AP를 둘이 함께 만지지 않게)
dgreset; mkdir -p $T/dw $T/dproc/4242; echo "4242 test-boot-id" > $T/dw/reconnect.pid; dgnow 777020 PROC=$T/dproc
check "dongle.sh --now: [무선 다시 붙이기](같은 부팅의 reconnect.pid, 살아 있음)가 돌면 하지 않고 code=busy, dongle.pid를 쥐지 않음" \
  '[ "$(dgv code)" = busy ] && [ ! -s $T/mcalls ] && [ ! -e $T/dw/dongle.pid ] && grep -q "\[무선 다시 붙이기\]가 도는 중(pid 4242)" $T/dg.out' || cat $T/dg.out
dgreset; mkdir -p $T/dw $T/dproc/4242; echo "4242 test-boot-id" > $T/dw/reconnect.cpwait; dgnow 777021 PROC=$T/dproc APTOOL_UP=1
check "  [무선 다시 붙이기]가 폰만 기다리는 동안(reconnect.cpwait, AP를 만지지 않음)은 막지 않고 켬(PR #145 리뷰 6)" '[ "$(dgv code)" = ok ] && ! grep -q "\[무선 다시 붙이기\]가 도는 중" $T/dg.out' || cat $T/dg.out
# 2026-12-05 [동글 켜기]를 [무선 다시 붙이기]에 합침: svc/reconnect.sh가 자기 잠금(reconnect.pid)을 쥔 채 dongle.sh --now를 부르고,
# 자기 pid를 NX4_DG_PARENT로 준다. dongle.sh는 그 pid의 잠금으로는 막지 않는다
dgreset; mkdir -p $T/dw $T/dproc/4242; echo "4242 test-boot-id" > $T/dw/reconnect.pid; dgnow 777022 PROC=$T/dproc APTOOL_UP=1 NX4_DG_PARENT=4242
check "dongle.sh --now: [무선 다시 붙이기]가 부른 것이면(NX4_DG_PARENT가 reconnect.pid의 pid) 그 잠금으로 막지 않고 켬, 그 잠금은 그대로 둠" \
  '[ "$(dgv code)" = ok ] && grep -qx "4242 test-boot-id" $T/dw/reconnect.pid && ! grep -q "\[무선 다시 붙이기\]가 도는 중" $T/dg.out && grep -q "\[무선 다시 붙이기\]의 동글 켜기 777022" $T/dg.out' || cat $T/dg.out
dgreset; mkdir -p $T/dw $T/dproc/4242; echo "4242 test-boot-id" > $T/dw/reconnect.pid; dgnow 777023 PROC=$T/dproc APTOOL_UP=1 NX4_DG_PARENT=4243
check "  NX4_DG_PARENT가 잠금의 pid와 다르면 그대로 busy" '[ "$(dgv code)" = busy ] && [ ! -s $T/mcalls ]' || cat $T/dg.out
# 진짜 reconnect.sh → 진짜 dongle.sh: 동글 차(묶음에 드라이버 목록, 칩 없음, 동글 쪽이 서지 않음)에서 누르면 동글을 켜고 그 결과를
# \$W/reconnect.dg로 받아 [무선 다시 붙이기]의 결과(RCRES)로 낸다. 블루투스·AP 도구(NX4_RCTOOL)는 부르지 않는다.
# rcself는 자기 pid를 가짜 /proc(PROC)에 만들고 같은 pid로 reconnect.sh가 된다(exec): dongle.sh가 reconnect.sh의 잠금을 살아 있는 것으로
# 보므로, reconnect.sh가 NX4_DG_PARENT로 자기 잠금을 넘기지 않으면 busy가 되어 이 테스트가 실패한다
dgreset; echo "500.00 1.00" > $T/duptime; : > $T/ddmesg; rm -f $T/drcres $T/drccalls $T/drcpid
printf '#!/bin/sh\necho "rctool $*" >> %s/drccalls\n' $T > $T/bin/drctool; chmod +x $T/bin/drctool
printf '#!/bin/sh\nmkdir -p %s/dproc/$$\necho $$ > %s/drcpid\nexec sh "$@"\n' $T $T > $T/bin/rcself; chmod +x $T/bin/rcself
(env PATH=$P0 BB=$T/bin/bb NX4_APP=$DA NX4_ROOT=$T/droot W=$T/dw BOOT_ID=$T/bootid UPTIME=$T/duptime WIFI_SEEN=$T/dseen SDIO=$T/dsdio NX4_DMESG=$T/ddmesg \
   SYSNET=$T/dnet HMGDATA=$T/dh USBDEV=$T/dusb KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/dmountinfo FAKEDATA=$DM/data PROCMOD=$T/dmodules \
   SYSMOD=$T/dsysmod PROCNET=$T/dprocnet DONGLE=$T/ddongle NOCHIP=$T/dnochip NX4_APTOOL=$T/bin/fakeaptool NX4_DONGLE_POLL=0.1 NX4_DONGLE_SPOLL=0.1 \
   NX4_DONGLE_FTRIES=20 NX4_DONGLE_STRIES=200 NX4_DONGLE_LIVE=3 NX4_DONGLE_WLAN=1 NX4_DONGLE_AP=1 NX4_STATUS_CMD=$T/bin/fakestatus \
   RCRES=$T/drcres NX4_RCTOOL=$T/bin/drctool NX4_RC_WATCH=2 NX4_RC_POLL=0.1 PROC=$T/dproc APTOOL_UP=1 \
   $T/bin/rcself $DA/svc/reconnect.sh --now 777030) > $T/drc.out 2>&1
_drc() { awk -F= -v k="$1" '$1 == k { print substr($0, length(k) + 2) }' $T/drcres; }
check "reconnect.sh → dongle.sh(둘 다 진짜): 동글 차에서 누르면 동글을 켜고(드라이버 걸기·AP 껐다 켜기) 폰을 기다림, 결과는 [무선 다시 붙이기]의 것(id·way=dongle·usb·drv, 폰이 안 붙어 nocp), 블루투스·AP 도구는 부르지 않음, 잠금·reconnect.dg·dongle.pid를 지움, dongle.sh는 살아 있는 부른 쪽 잠금(NX4_DG_PARENT)을 막지 않음" \
  '[ -s $T/drcpid ] && [ -d $T/dproc/$(cat $T/drcpid) ] && [ "$(_drc id)" = 777030 ] && [ "$(_drc code)" = nocp ] && [ "$(_drc way)" = dongle ] && [ "$(_drc usb)" = 0bda:b831 ] && [ "$(_drc drv)" = rtl8831bu ] && [ ! -e $T/drccalls ] && grep -qx "aptool restart" $T/mcalls && grep -q "\[무선 다시 붙이기\]의 동글 켜기 777030" $T/drc.out && [ ! -e $T/dw/reconnect.pid ] && [ ! -e $T/dw/reconnect.cpwait ] && [ ! -e $T/dw/reconnect.dg ] && [ ! -e $T/dw/dongle.pid ] && [ ! -e $T/ddgres ]' || { cat $T/drc.out $T/drcres; }
rm -f $T/drcres $T/drccalls $T/dstatus.calls $T/drcpid
rm -f $T/ps.out
# lib.sh dongle_present(nochip·관리 앱 판정): 만든 곳 패턴(0bda·2357) 밖이어도 이 묶음의 드라이버가 받는 USB ID면 동글로 봄(PR #99 리뷰 2)
dgreset; rm -rf $T/dusb/4-1; usbdev $T/dusb 4-1 0b05 1841; echo "0b05:1841 rtl88x2bu" >> $DA/drivers/usb-ids.txt
_dp1=$(env PATH=$P0 BB=$T/bin/bb APP=$DA USBDEV=$T/dusb sh -c '. $APP/svc/lib.sh; dongle_present && echo yes || echo no')
rm -f $DA/drivers/usb-ids.txt
_dp2=$(env PATH=$P0 BB=$T/bin/bb APP=$DA USBDEV=$T/dusb sh -c '. $APP/svc/lib.sh; dongle_present && echo yes || echo no')
check "lib.sh dongle_present: 만든 곳이 0bda·2357이 아니어도(ASUS 0b05:1841) drivers/usb-ids.txt에 있으면 동글로 봄, 목록이 없으면 보지 않음" '[ "$_dp1" = yes ] && [ "$_dp2" = no ]' || echo "  $_dp1 $_dp2"

part "m preun.sh 동글"
# preun.sh: 지울 때 이 모드가 순정 자리에 건 mount를 풀고 기록을 지운다. 업데이트 때는 둔다. 다른 것이 걸려 있으면 두고
pumount() { printf '%s\n' "21 1 179:13 / /data rw shared:21 - ext4 /dev/block/data rw" "99 20 179:13 $1 $T/dslot/bcmdhd.ko rw shared:20 - ext4 /dev/block/data rw" > $T/umountinfo; echo x > $T/udongle; : > $T/mcalls; }
pureset; pumount /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko; prun KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/umountinfo DONGLE=$T/udongle
check "preun.sh: 지울 때 이 모드가 건 동글 드라이버 mount를 풀고 기록을 지움" \
  'grep -qx "umount $T/dslot/bcmdhd.ko" $T/mcalls && [ ! -e $T/udongle ] && grep -q "USB Wi-Fi 동글 드라이버(rtl8831bu)를 순정 자리에서 풂" $T/pu.out && ! grep -q "bcmdhd.ko" $T/umountinfo' || cat $T/pu.out
pureset; pumount /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko; prun NX4_UPDATE=1 KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/umountinfo DONGLE=$T/udongle
check "  업데이트 때는 mount와 기록을 둠(다음 부팅에 새 판이 다시 걺)" '[ ! -s $T/mcalls ] && [ -e $T/udongle ]' || cat $T/pu.out
pureset; pumount /hmgapi/stage/package-prev/drivers/rtl8831bu/bcmdhd.ko//deleted; prun KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/umountinfo DONGLE=$T/udongle
check "  같은 부팅에 업데이트해 원본이 옮겨져 지워졌어도(stage/package-prev/…//deleted) 이 모드 것으로 보고 풂(PR #99 리뷰 6)" 'grep -qx "umount $T/dslot/bcmdhd.ko" $T/mcalls && grep -q "(rtl8831bu)를 순정 자리에서 풂" $T/pu.out' || cat $T/pu.out
pureset; pumount /data/other-mod/bcmdhd.ko; prun KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/umountinfo DONGLE=$T/udongle
check "  다른 것이 걸려 있으면 풀지 않음" '[ ! -s $T/mcalls ] && ! grep -q "동글 드라이버" $T/pu.out' || cat $T/pu.out
pureset; pumount /hmgapi/mods/nx4-kor/drivers/rtl88x2bu/bcmdhd.ko; prun UMOUNT_FAIL=1 KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/umountinfo DONGLE=$T/udongle
check "  풀지 못하면 알리고(재부팅하면 풀림) 지우기는 이어 감" '[ "$(cat $T/pu.rc)" = 0 ] && grep -q "rtl88x2bu)를 순정 자리에서 풀지 못함(재부팅하면 풀림)" $T/pu.out && grep -qx "NX4 KOR를 지웠습니다." $T/pu.out' || cat $T/pu.out
rm -f $T/umountinfo $T/udongle $T/mcalls
area_end
