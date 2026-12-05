#!/bin/sh
# tests/mod/reconnect.sh: svc/reconnect.sh --now(관리 앱 [무선 다시 붙이기]: 동글 켜기와 블루투스·AP 껐다 켜기 고르기, 폰 기다림)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh reconnect
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin reconnect
part "k2 reconnect.sh --now(무선 다시 붙이기)"
mkpkg; mkstatus
# [무선 다시 붙이기](#122, 2026-12-04): 관리 앱 버튼 → status.sh --take(statustake 영역) → svc/reconnect.sh --now <id>. 블루투스·프로젝션 AP
# 껐다 켜기는 hooks.jar의 ReconnectTool이 한다(그 도구의 테스트는 static 영역). 여기서는 도구를 가짜(NX4_RCTOOL)로 둔다
# 가짜 /proc/net: 카플레이 연결 줄 CPA(누르기 전부터 있던 것)·CPB(새로 붙은 것). lib.sh cp_count peers의 테스트는 status 영역(h)
RA=$T/ra; rm -rf $RA; mkdir -p $RA/procnet $RA/net
echo "fe800000000000000000000000000001 03 40 20 80 wlan0" > $RA/procnet/if_inet6
CPA="  0: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C350 01 00000000:00000000 00:00000000 00000000 0 0 1"
CPB="  1: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C351 01 00000000:00000000 00:00000000 00000000 0 0 1"
printf '%s\n' "  sl  local_address                         remote_address                        st" "$CPA" \
  "  2: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C352 06 00000000:00000000 00:00000000 00000000 0 0 1" \
  "  3: 000080FE000000000000000001000000:0050 000080FE000000000000000002000000:C353 01 00000000:00000000 00:00000000 00000000 0 0 1" > $RA/procnet/tcp6
# svc/reconnect.sh --now. 가짜 도구(fakerctool): 부른 것을 적고, RC_EXIT로 끝나며, RC_NEWCP면 폰이 새로 붙은 것처럼 새 연결 줄을 더함,
# RC_LATE면 스크립트가 도구의 결과 줄을 남긴 뒤(폰 기다림 중) 붙음(그때의 잠금 파일을 $RA/locks에 적음. RC_LATE=v4면 루프 앞
# cp_prep의 ifconfig까지 본 뒤(누르기 전 하나, 루프 앞 하나: $RA/ifcalls가 두 줄) wlan0에 IPv4 주소가 붙고 IPv4 연결, PR #145 리뷰 13),
# RC_UP이면 그때 부팅 뒤 초, RC_APGONE이면 hostapd가 내려간 채.
# RC_LATE의 뒤쪽 프로세스는 pid를 $T/rclate.pid에 남기고 rcreset이 거둔다(그 테스트가 실패해 결과 줄이 안 나와도 다음 테스트의 tcp6에
# 줄을 더하지 않게, 기다림 상한 10초, PR #145 리뷰 10)
# 가짜 ifconfig(가짜 busybox $T/rcbin/bb를 BB로 줄 때만. lib.sh가 PATH를 정해 두므로 PATH로는 바꿀 수 없음): 부른 것을 $RA/ifcalls에
# 적고, $RA/v4가 있으면 wlan0의 IPv4 주소(192.168.10.1)를 보임($RA/v4는 적기 전에 봄: 도우미가 두 줄째를 보고 주소를 붙여도 그
# 호출은 주소 없음). 다른 명령은 $T/bin/bb로 넘김
CPV4="  0: 010AA8C0:1B58 020AA8C0:C350 01 00000000:00000000 00:00000000 00000000 0 0 1"
cat > $T/bin/fakerctool <<E
#!/bin/sh
echo "rctool \$*" >> $RA/calls
[ -n "\$RC_UP" ] && echo "\$RC_UP 1.00" > $RA/uptime
[ -n "\$RC_APGONE" ] && : > $T/ps.out
[ -n "\$RC_NEWCP" ] && echo "$CPB" >> $RA/procnet/tcp6
if [ -n "\$RC_LATE" ]; then
  ( _w=0; until grep -q "껐다 켜기:" $RA/out 2>/dev/null || [ \$_w -ge 200 ]; do /bin/sleep 0.05; _w=\$((_w+1)); done
    { [ -e $RA/w/reconnect.pid ] && echo pid; cat $RA/w/reconnect.cpwait 2>/dev/null; } > $RA/locks
    if [ "\$RC_LATE" = v4 ]; then
      _w=0; until [ "\$(grep -c . $RA/ifcalls 2>/dev/null)" -ge 2 ] 2>/dev/null || [ \$_w -ge 200 ]; do /bin/sleep 0.05; _w=\$((_w+1)); done
      : > $RA/v4; echo "$CPV4" >> $RA/procnet/tcp
    else echo "$CPB" >> $RA/procnet/tcp6; fi ) >/dev/null 2>&1 &
  echo \$! > $T/rclate.pid
fi
echo "\${RC_LINE:-down in 1250 ms, projection AP on in 2500 ms (AP was 13, Bluetooth was 12), Bluetooth on in 1500 ms (asked 1 time)}"
exit \${RC_EXIT:-0}
E
mkdir -p $T/rcbin
cat > $T/rcbin/ifconfig <<E
#!/bin/sh
_v4=no; [ -e $RA/v4 ] && _v4=yes
echo "ifconfig \$*" >> $RA/ifcalls
[ \$_v4 = yes ] || exit 0
echo "\$1      Link encap:Ethernet"
echo "          inet addr:192.168.10.1  Bcast:192.168.10.255  Mask:255.255.255.0"
E
printf '#!/bin/sh\n[ "$1" = ifconfig ] && { shift; exec %s/rcbin/ifconfig "$@"; }\nexec %s/bin/bb "$@"\n' $T $T > $T/rcbin/bb
chmod +x $T/rcbin/ifconfig $T/rcbin/bb
# 가짜 상태 쓰기(bin/status.sh --once 자리): 불린 때 결과 파일이 이미 있었는지를 적는다(#111)
cat > $T/bin/rcstatus <<E
#!/bin/sh
echo "status rcres=\$([ -e $RA/rcres ] && echo yes || echo no)" >> $RA/status.calls
E
chmod +x $T/bin/fakerctool $T/bin/rcstatus
rcreset() {
  [ -s $T/rclate.pid ] && kill $(cat $T/rclate.pid) 2>/dev/null
  rm -f $T/rclate.pid
  rm -rf $RA; mkdir -p $RA/procnet $RA/net $RA/h/state $RA/h/wifi $RA/w $RA/proc
  echo "projection wireless-carplay-aa" > $RA/h/state/wifi.txt
  echo "fe800000000000000000000000000001 03 40 20 80 wlan0" > $RA/procnet/if_inet6
  : > $RA/procnet/tcp6; : > $RA/calls
  echo "500.00 1.00" > $RA/uptime
  echo "1234 root 0:00 hostapd -e /data/misc/wifi/entropy.bin /data/misc/wifi/hostapd.conf" > $T/ps.out
}
rcnow() { _rn=$1; shift; (env PATH=$P0 BB=$T/bin/bb NX4_APP=$TP NX4_ROOT=$RA/root W=$RA/w BOOT_ID=$T/bootid UPTIME=$RA/uptime PROC=$RA/proc HMGDATA=$RA/h \
   PROCNET=$RA/procnet SYSNET=$RA/net RCRES=$RA/rcres NX4_RCTOOL=$T/bin/fakerctool NX4_STATUS_CMD=$T/bin/rcstatus NX4_RC_WATCH=3 NX4_RC_POLL=0.1 \
   "$@" sh $TP/svc/reconnect.sh --now $_rn) > $RA/out 2>&1; echo $? > $RA/rc; }
rcv() { awk -F= -v k="$1" '$1 == k { print substr($0, length(k) + 2) }' $RA/rcres; }
rcreset; echo "$CPA" > $RA/procnet/tcp6; rcnow 8001 RC_NEWCP=1 RC_UP=523
check "reconnect.sh --now: 프로젝션 AP 요청이 있으면 도구(ReconnectTool reconnect)를 한 번 부르고, 누르기 전에 없던 연결이 생기면 code=ok·cp=누른 뒤 초(23)·tool=도구의 줄, 결과 id·boot(644), 다 끝나면 잠금(reconnect.pid)을 지움" \
  '[ "$(cat $RA/rc)" = 0 ] && [ "$(cat $RA/calls)" = "rctool reconnect" ] && [ "$(rcv id)" = 8001 ] && [ "$(rcv boot)" = test-boot-id ] && [ "$(rcv code)" = ok ] && [ "$(rcv cp)" = 23 ] && [ "$(rcv tool)" = "down in 1250 ms, projection AP on in 2500 ms (AP was 13, Bluetooth was 12), Bluetooth on in 1500 ms (asked 1 time)" ] && [ "$(ls -l $RA/rcres | cut -c1-10)" = "-rw-r--r--" ] && [ ! -e $RA/w/reconnect.pid ] && grep -q "누르기 전: 카플레이 연결 1개, hostapd 돎" $RA/out && grep -q "무선 카플레이가 다시 붙음(누른 뒤 23초)" $RA/out' || { cat $RA/out $RA/rcres; }
check "  결과를 쓰기 바로 앞에 상태 파일을 한 번 새로 씀(#111)" '[ "$(cat $RA/status.calls)" = "status rcres=no" ]' || cat $RA/status.calls
rcreset; echo "$CPA" > $RA/procnet/tcp6; rcnow 8002
check "  누르기 전의 연결(멈춘 옛 연결)만 남아 있으면 붙은 것으로 치지 않고 NX4_RC_WATCH번 본 뒤 code=nocp" \
  '[ "$(rcv code)" = nocp ] && [ -z "$(rcv cp)" ] && grep -q "폰이 다시 붙지 않음(3번 봄)" $RA/out' || { cat $RA/out $RA/rcres; }
rcreset; rcnow 8003 RC_LATE=1 NX4_RC_WATCH=200
check "  도구가 끝난 뒤 폰을 기다리는 동안 새로 붙어도 code=ok" '[ "$(rcv code)" = ok ] && [ "$(rcv cp)" = 0 ]' || { cat $RA/out $RA/rcres; }
check "  폰을 기다리는 동안 잠금은 reconnect.cpwait(이 스크립트의 pid·부팅)뿐이고 dongle.sh가 보는 reconnect.pid는 없음(동글 작업을 막지 않음, PR #145 리뷰 6), 끝나면 둘 다 지움" \
  '[ -s $RA/locks ] && ! grep -qx pid $RA/locks && grep -q "^[0-9][0-9]* test-boot-id$" $RA/locks && [ ! -e $RA/w/reconnect.cpwait ] && [ ! -e $RA/w/reconnect.pid ]' || { cat $RA/locks $RA/out; }
rcreset; mkdir -p $RA/proc/4242; echo "4242 test-boot-id" > $RA/w/reconnect.cpwait; rcnow 8013
check "  폰을 기다리는 다른 다시 붙이기(같은 부팅의 reconnect.cpwait, 살아 있음)가 있으면 도구를 부르지 않고 code=busy, 그 잠금은 둠" \
  '[ "$(rcv code)" = busy ] && [ ! -s $RA/calls ] && grep -qx "4242 test-boot-id" $RA/w/reconnect.cpwait && grep -q "다른 다시 붙이기가 도는 중(pid 4242)" $RA/out' || cat $RA/out
rcreset; rcnow 8014 RC_LATE=v4 NX4_RC_WATCH=9 NX4_RC_POLL=0.2 BB=$T/rcbin/bb
check "  AP가 막 켜져 wlan0의 IPv4 주소가 루프 앞 cp_prep 뒤에 붙어도 IPv4로 새로 붙은 연결을 셈(주소가 없으면 볼 때마다 다시 구함, PR #145 리뷰 8). 10번보다 적게 보므로 10번마다 다시 구하기로는 통과하지 못함(리뷰 13)" \
  '[ "$(rcv code)" = ok ] && [ "$(rcv cp)" = 0 ] && [ "$(grep -c "^ifconfig wlan0$" $RA/ifcalls)" -ge 3 ]' || { cat $RA/out $RA/rcres $RA/ifcalls; }
rcreset; : > $RA/v4; rcnow 8015 NX4_RC_WATCH=25 NX4_RC_POLL=0.01 BB=$T/rcbin/bb
check "  폰을 기다리는 동안 인터페이스·IPv4 주소(ifconfig)는 루프 앞 한 번과 10번마다만 다시 구함(누르기 전 1, 앞 1, 25번 보며 2: 모두 4번, PR #145 리뷰 8)" \
  '[ "$(rcv code)" = nocp ] && [ "$(grep -c "^ifconfig wlan0$" $RA/ifcalls)" = 4 ]' || { cat $RA/out; sort $RA/ifcalls | uniq -c; }
rcreset; cat $T/bootid > $RA/h/wifi/ap.boot; cat $T/bootid > $RA/h/wifi/ap.fail; rcnow 8004 RC_EXIT=1 RC_APGONE=1 RC_LINE="down in 1250 ms, projection AP didn't come on in 15000 ms (state 12)"
check "  AP가 다시 켜지지 않으면(도구 1) code=noap, 켜져 있던 AP가 내려간 채면 HMG-API 지기의 이번 부팅 기록(ap.boot·ap.fail)을 지워 다시 띄우게 함, 폰은 기다리지 않음" \
  '[ "$(rcv code)" = noap ] && [ ! -e $RA/h/wifi/ap.boot ] && [ ! -e $RA/h/wifi/ap.fail ] && grep -q "지기가 다시 띄움" $RA/out && ! grep -q "폰이 다시 붙지 않음" $RA/out && [ "$(rcv tool)" = "down in 1250 ms, projection AP didn'"'"'t come on in 15000 ms (state 12)" ]' || { cat $RA/out $RA/rcres; }
rcreset; : > $T/ps.out; cat $T/bootid > $RA/h/wifi/ap.boot; rcnow 8005 RC_EXIT=1
check "  누르기 전에 AP가 없었으면 code=noap이어도 지기 기록을 지우지 않음(우리가 끈 것이 아님)" '[ "$(rcv code)" = noap ] && [ -e $RA/h/wifi/ap.boot ] && grep -q "hostapd 없음" $RA/out' || cat $RA/out
rcreset; rcnow 8006 RC_EXIT=3
check "  블루투스가 다시 켜지지 않으면(도구 3) code=nobt" '[ "$(rcv code)" = nobt ]' || cat $RA/out
rcreset; cat $T/bootid > $RA/h/wifi/ap.boot; cat $T/bootid > $RA/h/wifi/ap.fail; rcnow 8016 RC_EXIT=3 RC_APGONE=1
check "  블루투스와 AP가 함께 다시 켜지지 않아도(도구 3) 켜져 있던 AP가 내려간 채면 지기 기록을 지움(PR #145 리뷰 4)" \
  '[ "$(rcv code)" = nobt ] && [ ! -e $RA/h/wifi/ap.boot ] && [ ! -e $RA/h/wifi/ap.fail ] && grep -q "지기가 다시 띄움" $RA/out' || cat $RA/out
rcreset; cat $T/bootid > $RA/h/wifi/ap.boot; rcnow 8017 RC_EXIT=137 RC_APGONE=1
check "  도구가 알 수 없는 종료 코드로 끝나도(VM이 죽음 등, 137) code=fail이고 켜져 있던 AP가 내려간 채면 지기 기록을 지움" \
  '[ "$(rcv code)" = fail ] && [ ! -e $RA/h/wifi/ap.boot ] && grep -q "(종료 코드 137)" $RA/out' || cat $RA/out
rcreset; rcnow 8007 RC_EXIT=4 RC_LINE="the car's own Wi-Fi client is on or set to restore: nothing done"
check "  차의 Wi-Fi 클라이언트가 켜져 있으면(도구 4) code=client, 도구의 줄을 결과에" '[ "$(rcv code)" = client ] && grep -q "^tool=the car" $RA/rcres' || cat $RA/out
rcreset; cat $T/bootid > $RA/h/wifi/ap.boot; rcnow 8008 RC_EXIT=5 RC_APGONE=1 RC_LINE="nothing done: ClassNotFoundException: android.os.ServiceManager"
check "  서비스를 못 찾거나 AP를 만지기 전에 던지면(도구 5) code=fail, 지기 기록은 둠(AP를 만지지 않음)" '[ "$(rcv code)" = fail ] && grep -q "(종료 코드 5)" $RA/out && [ -e $RA/h/wifi/ap.boot ]' || cat $RA/out
rcreset; : > $RA/h/state/wifi.txt; rcnow 8009
check "  공식 무선 모드의 프로젝션 AP 요청이 없으면 도구를 부르지 않고 code=noproj" '[ "$(rcv code)" = noproj ] && [ ! -s $RA/calls ] && [ ! -e $RA/w/reconnect.pid ]' || cat $RA/out
rcreset; mkdir -p $RA/proc/4242; echo "4242 test-boot-id" > $RA/w/reconnect.pid; rcnow 8010
check "  다른 다시 붙이기(같은 부팅의 reconnect.pid, 살아 있음)가 돌면 도구를 부르지 않고 code=busy, 그 잠금은 둠, 상태 파일도 쓰지 않음" \
  '[ "$(rcv code)" = busy ] && [ ! -s $RA/calls ] && grep -qx "4242 test-boot-id" $RA/w/reconnect.pid && [ ! -e $RA/status.calls ]' || cat $RA/out
rcreset; mkdir -p $RA/proc/4242; echo "4242 test-boot-id" > $RA/w/dongle.pid; rcnow 8011
check "  동글 작업(같은 부팅의 dongle.pid, 살아 있음)이 돌면 code=busy" '[ "$(rcv code)" = busy ] && [ ! -s $RA/calls ] && grep -q "동글 작업이 도는 중(pid 4242)" $RA/out' || cat $RA/out
rcreset; echo "4242 other-boot" > $RA/w/reconnect.pid; echo "4243 test-boot-id" > $RA/w/dongle.pid; rcnow 8012 RC_NEWCP=1
check "  지난 부팅의 잠금·죽은 pid의 잠금은 보지 않음" '[ "$(rcv code)" = ok ]' || cat $RA/out
rcreset; rcnow ""
check "  요청 id가 없으면 아무것도 하지 않음(결과 없음)" '[ "$(cat $RA/rc)" = 0 ] && [ ! -e $RA/rcres ] && [ ! -s $RA/calls ]' || cat $RA/out
# 동글 켜기(2026-12-05 [동글 켜기]를 합침): 칩이 없는 내비(WIFI_SEEN 없음, SDIO 비어 있음)이고 묶음에 동글 드라이버 목록(DONGLE_IDS)이
# 있는데 동글 쪽이 서지 않았으면(우리 드라이버 SYSMOD/bcmdhd/parameters/rtw_country_code, wlan0 IFF_UP, hostapd) svc/dongle.sh --now를
# 부른다. 가짜 dongle.sh(fakedgnow): 부른 것(인자·NX4_DG_PARENT·DGRES)을 적고, 부른 때의 잠금(reconnect.pid의 pid)을 $RA/dglock에,
# DG_CODE(기본 ok, none이면 결과 파일 없음)·DG_DRV로 결과를 DGRES에 쓴다. DG_NEWCP면 폰이 새로 붙은 것처럼 새 연결 줄을 더함,
# DG_LATE면 스크립트가 "AP가 섬" 줄을 남긴 뒤(폰 기다림 중) 붙음(그때의 잠금 파일을 $RA/locks에)
cat > $T/bin/fakedgnow <<E
#!/bin/sh
echo "dgnow \$* parent=\$NX4_DG_PARENT res=\$DGRES" >> $RA/calls
echo "\$NX4_DG_PARENT \$(cut -d' ' -f1 $RA/w/reconnect.pid 2>/dev/null)" > $RA/dglock
[ -n "\$DG_NEWCP" ] && echo "$CPB" >> $RA/procnet/tcp6
if [ -n "\$DG_LATE" ]; then
  ( _w=0; until grep -q "로 AP가 섬" $RA/out 2>/dev/null || [ \$_w -ge 200 ]; do /bin/sleep 0.05; _w=\$((_w+1)); done
    { [ -e $RA/w/reconnect.pid ] && echo pid; cat $RA/w/reconnect.cpwait 2>/dev/null; } > $RA/locks
    echo "$CPB" >> $RA/procnet/tcp6 ) >/dev/null 2>&1 &
  echo \$! > $T/rclate.pid
fi
[ "\$DG_CODE" = none ] && exit 0
{ echo "id=\$2"; echo "boot=test-boot-id"; echo "code=\${DG_CODE:-ok}"; [ -n "\$DG_DRV" ] && { echo "usb=0bda:b831"; echo "drv=\$DG_DRV"; }; :; } > \$DGRES
E
chmod +x $T/bin/fakedgnow
# rdg <id> [환경]: 동글 차(드라이버 목록 있음, 칩 없음)로 reconnect.sh --now. dgup: 동글 쪽이 섬(우리 드라이버, wlan0 올라옴)
rdg() { _id=$1; shift; printf '0bda:b831 rtl8831bu\n' > $RA/ids; mkdir -p $RA/nosdio
  rcnow $_id DONGLE_IDS=$RA/ids NX4_DGNOW=$T/bin/fakedgnow SYSMOD=$RA/sysmod SDIO=$RA/nosdio "$@"; }
dgup() { mkdir -p $RA/sysmod/bcmdhd/parameters $RA/net/wlan0; : > $RA/sysmod/bcmdhd/parameters/rtw_country_code; echo 0x1003 > $RA/net/wlan0/flags; }
rcreset; rdg 8101 DG_DRV=rtl8831bu DG_NEWCP=1
check "reconnect.sh 동글 켜기: 칩 없는 동글 차에서 동글 쪽이 서지 않았으면 블루투스·AP 도구는 부르지 않고 dongle.sh --now <id>를 한 번(결과는 \$W/reconnect.dg, NX4_DG_PARENT는 잠금을 쥔 이 스크립트의 pid), 폰이 붙으면 code=ok·way=dongle·usb·drv, 다 끝나면 잠금·reconnect.dg를 지움" \
  '[ "$(cat $RA/calls)" = "dgnow --now 8101 parent=$(cut -d" " -f1 $RA/dglock) res=$RA/w/reconnect.dg" ] && awk '"'"'$1 != "" && $1 == $2 { ok = 1 } END { exit !ok }'"'"' $RA/dglock && [ "$(rcv code)" = ok ] && [ "$(rcv way)" = dongle ] && [ "$(rcv usb)" = 0bda:b831 ] && [ "$(rcv drv)" = rtl8831bu ] && [ -n "$(rcv cp)" ] && [ -z "$(rcv tool)" ] && [ ! -e $RA/w/reconnect.pid ] && [ ! -e $RA/w/reconnect.cpwait ] && [ ! -e $RA/w/reconnect.dg ] && grep -q "동글을 켬(블루투스는 둠)" $RA/out && grep -q "동글 0bda:b831(rtl8831bu)로 AP가 섬" $RA/out' || { cat $RA/calls $RA/dglock $RA/out $RA/rcres; }
rcreset; rdg 8102 DG_DRV=rtl8831bu DG_LATE=1 NX4_RC_WATCH=200
check "  동글 켜기가 ok면 폰을 기다리고(늦게 붙어도 ok), 그동안 잠금은 reconnect.cpwait뿐(동글 작업을 막지 않음, 블루투스 쪽과 같음)" \
  '[ "$(rcv code)" = ok ] && [ "$(rcv way)" = dongle ] && [ -s $RA/locks ] && ! grep -qx pid $RA/locks && grep -q "^[0-9][0-9]* test-boot-id$" $RA/locks && [ ! -e $RA/w/reconnect.cpwait ]' || { cat $RA/locks $RA/out $RA/rcres; }
rcreset; rdg 8103 DG_CODE=restarted DG_DRV=rtl88x2bu
check "  동글 켜기가 restarted(이미 건 드라이버로 AP만 다시)여도 폰을 기다리고, 붙지 않으면 code=nocp·way=dongle·drv" \
  '[ "$(rcv code)" = nocp ] && [ "$(rcv way)" = dongle ] && [ "$(rcv drv)" = rtl88x2bu ] && grep -q "폰이 다시 붙지 않음(3번 봄)" $RA/out' || { cat $RA/out $RA/rcres; }
rcreset; rdg 8104 DG_CODE=nodongle
check "  동글 켜기가 ok가 아니면(nodongle) 그 code로 끝냄(way=dongle, 드라이버를 모르면 usb·drv 없음), 폰은 기다리지 않고 블루투스·AP 도구도 부르지 않음, 결과 앞에 상태 파일을 씀, 잠금을 지움" \
  '[ "$(rcv code)" = nodongle ] && [ "$(rcv way)" = dongle ] && [ -z "$(rcv drv)" ] && [ -z "$(rcv usb)" ] && ! grep -q rctool $RA/calls && ! grep -q "폰이 다시 붙지 않음" $RA/out && [ "$(cat $RA/status.calls)" = "status rcres=no" ] && [ ! -e $RA/w/reconnect.pid ] && [ ! -e $RA/w/reconnect.dg ] && grep -q "동글을 켜지 못함(nodongle): 끝냄" $RA/out' || { cat $RA/out $RA/rcres; }
rcreset; rdg 8105 DG_CODE=noap DG_DRV=rtl88x2bu
check "  noap(드라이버는 걸었지만 AP가 안 섬)이면 code=noap·way=dongle·usb·drv" '[ "$(rcv code)" = noap ] && [ "$(rcv way)" = dongle ] && [ "$(rcv usb)" = 0bda:b831 ] && [ "$(rcv drv)" = rtl88x2bu ]' || cat $RA/out $RA/rcres
rcreset; rdg 8106 DG_CODE=none
check "  dongle.sh가 결과를 남기지 않으면 code=fail·way=dongle" '[ "$(rcv code)" = fail ] && [ "$(rcv way)" = dongle ] && grep -q "동글 켜기의 결과가 없음" $RA/out' || cat $RA/out $RA/rcres
rcreset; rdg 8107 DG_CODE=busy
check "  dongle.sh가 busy(다른 동글 작업)면 code=busy, 이 스크립트가 쥔 잠금(reconnect.pid)은 지움, 상태 파일은 쓰지 않음" \
  '[ "$(rcv code)" = busy ] && [ "$(rcv way)" = dongle ] && [ ! -e $RA/w/reconnect.pid ] && [ ! -e $RA/status.calls ]' || cat $RA/out $RA/rcres
rcreset; rdg 8108 DG_CODE=chip RC_NEWCP=1
check "  dongle.sh가 칩을 보면(chip) 블루투스·AP 도구로 감(way=bt, usb·drv 없음)" \
  '[ "$(head -1 $RA/calls | cut -d" " -f1-3)" = "dgnow --now 8108" ] && [ "$(sed -n 2p $RA/calls)" = "rctool reconnect" ] && [ "$(rcv code)" = ok ] && [ "$(rcv way)" = bt ] && [ -z "$(rcv drv)" ] && [ -n "$(rcv tool)" ] && grep -q "Wi-Fi 칩이 보임" $RA/out' || { cat $RA/calls $RA/out $RA/rcres; }
rcreset; dgup; rdg 8109 RC_NEWCP=1
check "  동글 쪽이 섰으면(우리 드라이버, wlan0 올라옴, hostapd 돎) 동글 켜기 없이 블루투스·AP 껐다 켜기(way=bt)" \
  '[ "$(cat $RA/calls)" = "rctool reconnect" ] && [ "$(rcv code)" = ok ] && [ "$(rcv way)" = bt ]' || { cat $RA/calls $RA/out; }
rcreset; dgup; : > $T/ps.out; rdg 8110 DG_DRV=rtl8831bu DG_NEWCP=1
_dgnoap=$(head -1 $RA/calls | cut -d" " -f1); rcreset; mkdir -p $RA/sysmod/bcmdhd/parameters; : > $RA/sysmod/bcmdhd/parameters/rtw_country_code; rdg 8111 DG_DRV=rtl8831bu DG_NEWCP=1
check "  우리 드라이버가 올라 있어도 hostapd가 없거나 wlan0이 안 올라왔으면 동글 켜기(way=dongle)" '[ "$_dgnoap" = dgnow ] && [ "$(head -1 $RA/calls | cut -d" " -f1)" = dgnow ] && [ "$(rcv way)" = dongle ]' || { echo "  noap=$_dgnoap"; cat $RA/calls $RA/out; }
rcreset; mkdir -p $RA/h/public; : > $RA/h/public/wifi-chip; rdg 8112 RC_NEWCP=1
check "  칩을 본 적이 있는 내비(WIFI_SEEN)는 동글 드라이버 목록이 있어도 블루투스·AP 껐다 켜기(way=bt)" '[ "$(cat $RA/calls)" = "rctool reconnect" ] && [ "$(rcv way)" = bt ]' || { cat $RA/calls $RA/out; }
rcreset; mkdir -p $RA/proc/4242; echo "4242 test-boot-id" > $RA/w/dongle.pid; rdg 8113
check "  동글 작업(dongle.pid)이 돌면 동글 켜기도 하지 않고 code=busy(way=bt: 고르기 전)" '[ "$(rcv code)" = busy ] && [ ! -s $RA/calls ]' || cat $RA/out
# PR #145 리뷰 14: 동글 차가 차의 Wi-Fi 클라이언트로 붙어 있으면(wificlient: 우리 드라이버·wlan0은 있고 hostapd 없이 wpa_supplicant만 돎)
# 동글 켜기로 가지 않는다(가면 AP를 기다린 뒤 noap, ap.boot를 지움). 블루투스·AP 도구가 클라이언트를 보고 아무것도 하지 않음(종료 4)
rcreset; dgup; echo "555 wifi 0:00 /system/bin/wpa_supplicant -iwlan0 -Dnl80211" > $T/ps.out; cat $T/bootid > $RA/h/wifi/ap.boot
rdg 8114 RC_EXIT=4 RC_LINE="the car's own Wi-Fi client is on or set to restore: nothing done"
check "  동글 차가 차의 Wi-Fi 클라이언트로 붙어 있으면(wpa_supplicant만 돎) 동글 켜기 없이 블루투스·AP 도구로 감, code=client·way=bt, ap.boot는 그대로" \
  '[ "$(cat $RA/calls)" = "rctool reconnect" ] && [ "$(rcv code)" = client ] && [ "$(rcv way)" = bt ] && [ -z "$(rcv drv)" ] && [ -s $RA/h/wifi/ap.boot ] && grep -q "차의 Wi-Fi 클라이언트(wpa_supplicant)가 돎: 동글 켜기 없이" $RA/out' || { cat $RA/calls $RA/out $RA/rcres; }
rm -f $T/ps.out
area_end
