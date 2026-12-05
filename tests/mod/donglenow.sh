#!/bin/sh
# tests/mod/donglenow.sh: svc/dongle.sh --now(관리 앱 [무선 다시 붙이기]의 동글 켜기)와 preun.sh 동글(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh donglenow
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin donglenow
part "l2 dongle.sh --now(동글 켜기)"
mkpkg; mkstatus; mkdongle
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
# 그 기다림 중 장치 번호(devnum)만 없는 동글이 잠깐 보임(빠지는 순간, #149): 차주에게 code=gone("동글이 빠짐")을 답하지 않음
dgreset; echo "500.00 1.00" > $T/duptime; printf '%s\n' "$DHDL" "<6>[  497.100000] usb 4-1: new high-speed USB device number 2 using ehci-platform" > $T/ddmesg
dgnonum 4; _dc=$!; dgnow 777012 APTOOL_UP=1; wait $_dc
check "  포트 끄고 켜기를 기다리는 중 장치 번호만 없는 동글이 보여도 code=gone으로 끝내지 않고 새 번호(2 → 4)를 기다림(#149)" 'grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 2 → 4," $T/dg.out && [ "$(dgv code)" = ok ] && [ "$(dgv id)" = 777012 ]' || cat $T/dg.out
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
