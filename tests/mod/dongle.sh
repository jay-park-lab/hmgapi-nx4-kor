#!/bin/sh
# tests/mod/dongle.sh: svc/dongle.sh 부팅: 동글에 드라이버 걸기·포트 끄고 켜기·AP 띄우기·찾기(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh dongle
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin dongle
part "l dongle.sh 부팅(걸기·포트 끄고 켜기·AP)"
mkpkg; mkstatus; mkdongle
# --- svc/dongle.sh: USB Wi-Fi 동글 드라이버를 순정 자리에 걺(#48, #80 결정). 부팅 때 한 번, 상주 없음 ---
dgreset; echo "1234 root 0:00 hostapd -e /data/misc/wifi/entropy.bin /data/misc/wifi/hostapd.conf" > $T/ps.out; dgcycle; _dc=$!; dgrun; wait $_dc
check "dongle.sh: 꽂힌 동글(0bda:b831)에 맞는 rtl8831bu를 순정 자리에 bind mount(644), 기록 한 줄(부팅 id·USB ID·드라이버·부팅 뒤 초, 644), 포트 끄고 켜기(장치 번호 2→3) 뒤 wlan0 올라옴·hostapd 돎이면 AP는 두고 끝남" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && [ "$(mounted)" = /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko ] && [ "$(ls -l $DA/drivers/rtl8831bu/bcmdhd.ko | cut -c1-10)" = "-rw-r--r--" ] && [ "$(cat $T/ddongle)" = "test-boot-id 0bda:b831 rtl8831bu 3" ] && [ "$(ls -l $T/ddongle | cut -c1-10)" = "-rw-r--r--" ] && grep -q "동글 0bda:b831(4-1): rtl8831bu 드라이버를 $T/dslot/bcmdhd.ko에 걺(부팅 뒤 3초)" $T/dg.out && grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 2 → 3" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out && ! grep -q aptool $T/mcalls' || { cat $T/dg.out $T/mcalls; }
# 빠지는 순간: 장치 번호(devnum)만 없는 동글이 잠깐 보인 뒤 번호 4로 다시 붙음(#149). 고치기 전에는 그것을 다시 붙음으로 보고 번호가 빈
# 줄을 내거나, 바로 뒤 찾기에서 장치가 없으면 "동글이 빠짐: 끝냄"으로 끝났다
dgreset; echo "1234 root 0:00 hostapd -e /data/misc/wifi/entropy.bin /data/misc/wifi/hostapd.conf" > $T/ps.out; dgnonum 4; _dc=$!; dgrun; wait $_dc
check "  포트 끄고 켜기 중 장치 번호(devnum)만 없는 동글이 보여도 다시 붙음으로 보지 않고 새 번호(2 → 4)를 기다린 뒤 AP를 봄(#149)" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 2 → 4," $T/dg.out && ! grep -q "동글이 빠짐" $T/dg.out && grep -q "AP 떠 있음" $T/dg.out' || { cat $T/dg.out; }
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
dgreset; rm -rf $T/dusb/4-1; ( /bin/sleep 0.4; usbdev $T/dusb 4-1 2357 012d 2 ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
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
# 동글은 서비스가 그것에 드라이버를 건 뒤(기록이 생긴 뒤, 최대 10초)에 빼고, 뺀 뒤에 부팅 뒤 초를 80으로 올려 포트 끄고 켜기 기다림을
# 끝낸다. 정한 시간(0.3초·0.8초)에 하면 바쁜 PC에서 서비스가 동글을 찾기 전에 빠져 "받는 동글이 없음"으로 끝나 거짓으로 실패했다
# (PR #151 재리뷰). 앞 시험의 기록을 읽지 않게 dgreset이 기록을 지운 뒤에 띄운다. 도는 서비스가 읽는 duptime은 옆 이름에 쓴 뒤 mv로
# 한 번에 바꾼다(규칙 7, PR #155 리뷰 1)
dgreset; ( _w=0; until [ -s $T/ddongle ] || [ $_w -ge 200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; usbgone $T/dusb 4-1; echo "80.00 1.00" > $T/duptime.n; mv $T/duptime.n $T/duptime ) & _dc=$!; dgrun; wait $_dc
check "  기다리는 동안 동글이 빠지면 끝냄(다시 꽂으면 켬)" '[ -s $T/ddongle ] && grep -q "rtl8831bu 드라이버를" $T/dg.out && ! grep -q aptool $T/mcalls && grep -q "동글이 빠짐: 끝냄" $T/dg.out' || cat $T/dg.out
dgreset; cat $T/bootid > $T/dh/wifi/ap.boot; cat $T/bootid > $T/dh/wifi/ap.fail; dgcycle 0x1002; _dc=$!; dgrun APTOOL_FAIL=1; wait $_dc
check "  AP를 껐다 켜지 못하면 HMG-API 지기의 이번 부팅 기록(ap.boot·ap.fail)을 지워 지기가 다시 시도하게 함(PR #99 리뷰 4)" \
  'grep -q "(종료 코드 1)" $T/dg.out && [ ! -e $T/dh/wifi/ap.boot ] && [ ! -e $T/dh/wifi/ap.fail ] && grep -q "지기가 다시 시도함" $T/dg.out' || cat $T/dg.out
area_end
