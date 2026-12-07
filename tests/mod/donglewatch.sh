#!/bin/sh
# tests/mod/donglewatch.sh: svc/dongle.sh 다시 붙는 동글 지켜보기(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh donglewatch
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin donglewatch
part "l3 dongle.sh 지켜보기"
mkpkg; mkstatus; mkdongle
# --- 6. 다시 붙는 동글 지켜보기(#107): 부팅 일이 끝난 뒤 NX4_DONGLE_WATCH초마다 USB 목록만 보고, 동글이 새로 붙거나 장치 번호가
# 바뀌면 --auto로 [무선 다시 붙이기]의 동글 켜기와 같은 일. 테스트는 NX4_DONGLE_WATCHN번만 돈다
# 차처럼 꽂으면 붙은 커널 줄이 남고(장치 번호 5), --auto가 켜는 동안 순정이 포트 전원을 껐다 켠다. 그때 장치 번호(devnum)만 없는
# 동글이 잠깐 보인 뒤 번호 6으로 다시 붙는다(dgnonum, #149)
dgreset; cat $T/bootid > $T/dnochip; rm -rf $T/dusb/4-1; echo "30.00 1.00" > $T/duptime
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; printf '%s\n' "$DHDL" "<6>[   30.100000] usb 4-1: new high-speed USB device number 5 using ehci-platform" > $T/ddmesg; usbdev $T/dusb 4-1 0bda b831 5 ) & _dp=$!
dgnonum 6; _dc=$!
dgrun NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=40 APTOOL_UP=1; wait $_dp; wait $_dc
check "dongle.sh 6: 부팅 때 동글이 없었으면 지켜보다가, 나중에 꽂은 동글에 버튼 없이 드라이버를 걸고 AP를 껐다 켜 띄움(결과 파일은 버튼의 것이라 쓰지 않음), 칩 없음 기록을 지움, dongle.pid를 놓음" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "우리 드라이버가 받는 동글이 없음(부팅 뒤 30초)" $T/dg.out && grep -q "다시 붙는 동글을 지켜봄(0.2초마다 USB 장치 목록만 봄)" $T/dg.out && grep -q "동글 0bda:b831(4-1, 장치 번호 5)가 새로 붙음(부팅 뒤 30초): 켬" $T/dg.out && grep -q "\[다시 붙음\] 켜기 시작(부팅 뒤 30초)" $T/dg.out && grep -qx "mount -o bind $DA/drivers/rtl8831bu/bcmdhd.ko $T/dslot/bcmdhd.ko" $T/mcalls && [ "$(grep -c "^aptool restart$" $T/mcalls)" = 1 ] && grep -q "AP 떠 있음(wlan0 올라옴, hostapd 돎)$" $T/dg.out && [ ! -e $T/ddgres ] && [ ! -e $T/dnochip ] && [ ! -e $T/dw/dongle.pid ] && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ]' || { cat $T/dg.out $T/mcalls; }
check "  --auto(다시 붙음 켜기)도 포트 끄고 켜기 중 장치 번호만 없는 동글을 다시 붙음으로 보지 않고 새 번호(5 → 6)를 기다림, 켠 뒤 그 동글로 다시 켜지 않음(#149)" \
  'grep -q "\[다시 붙음\] 켜기 시작" $T/dg.out && grep -q "동글이 다시 붙음(포트 전원 껐다 켬, 장치 번호 5 → 6," $T/dg.out && ! grep -q "동글이 빠짐" $T/dg.out && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ]' || cat $T/dg.out
# 부팅 때 꽂혀 있어 AP까지 뜬 뒤, 뺐다 다시 꽂음(장치 번호 2 → 7): 한 번만 켜고(AP가 떠 있으면 할 일 없음), 빠진 것도 남김
dgreset; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out
# 빼기는 지켜보기가 시작된 뒤에(그 줄이 나온 뒤) 한다: 바쁜 PC에서 부팅 일이 늦게 끝나도 빠진 때를 보게
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; usbgone $T/dusb 4-1; /bin/sleep 0.8; usbdev $T/dusb 4-1 0bda b831 7 ) & _dc=$!
dgrun NX4_DONGLE_SETTLE=0 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=40; wait $_dc
check "  부팅 뒤 뺐다 다시 꽂으면(장치 번호 바뀜) 한 번 다시 켬(AP가 떠 있으면 할 일 없음), 빠진 때도 남김, 다시 켠 뒤 같은 동글로 되풀이하지 않음" \
  'grep -q "동글이 빠짐(다시 꽂으면 켬)" $T/dg.out && grep -q "동글 0bda:b831(4-1, 장치 번호 7)가 새로 붙음" $T/dg.out && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ] && [ "$(grep -c "할 일 없음" $T/dg.out)" -ge 2 ] && ! grep -q aptool $T/mcalls' || cat $T/dg.out
# 부팅 일이 끝나 지켜보는 중에 포트 전원이 껐다 켜짐: 떨어질 때 장치 번호(devnum)만 없는 동글이 0.6초 보인 뒤 번호 7로 다시 붙음(dgnonum).
# 번호 없는 동글은 "새로 붙음"으로 보지 않고, 번호 7이 보일 때 한 번만 켬(#149). 지켜보기는 0.2초마다 보므로 그 0.6초를 보통 읽는다.
# 못 보고 지나가도 결과는 같다(규칙 7)
dgreset; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  dgnonum 7; wait ) & _dc=$!
dgrun NX4_DONGLE_SETTLE=0 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=25; wait $_dc
check "  지켜보는 중 장치 번호만 없는 동글이 보여도 새로 붙음으로 보지 않고, 새 번호(2 → 7)가 보일 때 한 번만 켬(#149)" \
  'grep -q "동글 0bda:b831(4-1, 장치 번호 7)가 새로 붙음" $T/dg.out && ! grep -q "장치 번호 )" $T/dg.out && [ "$(grep -c "새로 붙음" $T/dg.out)" = 1 ] && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ]' || cat $T/dg.out
# 지켜보기의 기준을 정하는 순간에 동글의 장치 번호를 못 읽음(붙는 중): 부팅 일은 그 동글로 AP까지 봤으므로, 번호가 읽히면 그것을
# 기준으로 삼고 켜지 않음(#149). 번호는 지켜보기가 시작된 뒤에 생긴다
dgreset; rm -f $T/dusb/4-1/devnum; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; echo 2 > $T/dusb/4-1/devnum ) & _dc=$!
dgrun NX4_DONGLE_SETTLE=0 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=20; wait $_dc
check "  기준을 정할 때 장치 번호를 못 읽은 동글은, 번호가 읽히면(2) 그것을 기준으로 삼고 새로 붙음으로 보지 않음(#149)" \
  '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "지켜봄" $T/dg.out && grep -q "동글 0bda:b831(4-1)의 장치 번호를 이제 읽음(2): 켜지 않고 지켜보기의 기준으로 삼음" $T/dg.out && ! grep -q "새로 붙음" $T/dg.out && ! grep -q "켜기 시작" $T/dg.out' || cat $T/dg.out
# 기준을 정할 때 장치 번호를 못 읽은 동글이 그대로 빠짐(빠지는 중이었음): 빠진 것을 알아채 "동글이 빠짐"을 남기고, 나중에 같은 포트에
# 다시 꽂으면(번호 9) 기준으로 삼지 않고 켬(PR #152 리뷰 1). 빼기는 지켜보기가 시작된 뒤에, 다시 꽂기는 "동글이 빠짐" 줄이 나온 뒤에
# 한다: 한 주기 안에 다시 꽂히면 빠진 때를 못 보는 것이 설계이므로, 바쁜 PC에서도 시각에 기대지 않게(규칙 7, PR #152 리뷰 3).
# 고치기 전 코드는 그 줄을 내지 않아 기다림 상한(10초) 뒤에야 꽂고, 그때는 지켜보기가 끝나 있어 실패한다
dgreset; rm -f $T/dusb/4-1/devnum; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1 root 0:00 hostapd x.conf" > $T/ps.out
( _w=0; until grep -q "지켜봄" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  /bin/sleep 0.5; usbgone $T/dusb 4-1
  _w=0; until grep -q "동글이 빠짐" $T/dg.out 2>/dev/null || [ $_w -ge 100 ]; do /bin/sleep 0.1; _w=$((_w+1)); done
  usbdev $T/dusb 4-1 0bda b831 9 ) & _dc=$!
dgrun NX4_DONGLE_SETTLE=0 NX4_DONGLE_WATCH=0.2 NX4_DONGLE_WATCHN=25; wait $_dc
check "  기준을 정할 때 장치 번호를 못 읽은 동글이 그대로 빠지면 빠짐을 남기고, 나중에 다시 꽂으면(9) 켬(PR #152 리뷰 1)" \
  'grep -q "동글이 빠짐(다시 꽂으면 켬)" $T/dg.out && grep -q "동글 0bda:b831(4-1, 장치 번호 9)가 새로 붙음" $T/dg.out && ! grep -q "이제 읽음" $T/dg.out && [ "$(grep -c "켜기 시작" $T/dg.out)" = 1 ]' || cat $T/dg.out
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
  'grep -q "^verdict=" $T/once.txt && [ ! -e $T/ow/wait.pid ] && [ -s $T/ow2/wait.pid ] && ! { ls $T/ow; ls $T/ow2; } | grep -q watch && grep -q "APP=\$NX4_APP sh \$NX4_APP/bin/status.sh --once" $DA/svc/dongle.sh' || { cat $T/once.out; echo "ow: $_once"; ls $T/ow2; }
# 지켜보기는 셸 안에서만 USB 목록을 읽는다(글롭·read, 외부 명령 없음): 5초마다 프로세스를 띄우지 않게
_usg=$(sed -n '/^usb_sig() {/,/^}/p' $DA/svc/dongle.sh)
check "  지켜보기의 USB 목록 읽기(usb_sig)는 외부 명령 없이 셸 안에서만(글롭과 read), 기본 5초마다" \
  'echo "$_usg" | grep -q "read -r _un" && ! echo "$_usg" | grep -qE "\\\$\(|cat |\\\$BB|ls " && grep -q "^WATCH=\${NX4_DONGLE_WATCH:-5}$" $DA/svc/dongle.sh' || echo "$_usg"
area_end
