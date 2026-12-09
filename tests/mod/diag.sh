#!/bin/sh
# tests/mod/diag.sh: 진단 수집(svc/diag.sh)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh diag
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin diag
part "f 진단 수집(svc/diag.sh)"
mkstick
# 다음 테스트가 쓰는 상태(같은 판의 nx4-kor·공식 무선 모드·map)로 되돌린다
gfresh; ts $U; pset plan-same
# 진단 기록: /system/lib(하위 폴더·링크), 내비의 busybox, 이 모드의 기록. 비밀번호가 든 파일(Wi-Fi 설정, 백업 폴더)은 넣지 않음
mkdir -p $R/system/lib/hw $R/system/bin $R/data/nx4-kor/logs $R/data/nx4-kor/backup $R/data/local/tmp/nx4-kor $HD/logs/nx4-kor $R/data/misc/wifi
echo core > $R/system/lib/libCarPlayCore.so; echo hw > $R/system/lib/hw/gralloc.so; ln -s libCarPlayCore.so $R/system/lib/liblink.so
# 순정 iAP2 라이브러리와 Java 쪽 앱(#90: 진단 기록이 iap2/에 그대로 복사함. 이름은 대소문자를 가리지 않음, PR #95 리뷰 3),
# 복사하지 않고 이름만 files.txt에 남는 CarPlay 설정 파일, 이름이 맞지 않아 복사하지 않는 앱
mkdir -p $R/system/app $R/system/etc
printf 'iap2session\000lane\n' > $R/system/lib/libiap2session.so
printf 'dex\000Iap2InitInformationMsg\n' > $R/system/app/Iap2ServerApp.odex; echo settings > $R/system/app/Settings.apk
echo carplay > $R/system/etc/carplay_conf.xml
# 순정 framework 파일과 텔레매틱스 앱(2026-12-09부터 모으지 않음): 사본 대상(STOCK_FILES)에 없으니 stock/에 들지 않아야 한다
mkdir -p $R/system/framework $R/system/priv-app
printf 'dex\000Lcom/hkmc/telematics/hscan/tm_interface/ITM_HSCANService;\000' > $R/system/framework/com.hkmc.ext.hcan.odex
printf 'dex\000Lcom/hkmc/telematics/service/TMService;\000' > $R/system/app/TMService.odex; echo valet > $R/system/priv-app/ValetMode.apk
mkdir -p $R/system/onebin/ax1_kr; echo "-/system/etc/permissions/ax1.xml" > $R/system/onebin/ax1_kr/featurexml.cfg
# 이미 모은 순정 파일 목록(svc/stock-md5.txt를 대신함): Iap2ServerApp.odex, ax1_kr의 featurexml.cfg. 주석·틀린 줄은 무시.
# 사본 대상은 비어 있는 것(제품 기본)으로 돌리고, 사본 모으기는 SKF로 대상을 준 회에서 본다
SKF=
m5() { md5sum < "$1" | cut -d" " -f1; }
{ echo "# 이미 모은 것"; echo "$(m5 $R/system/app/Iap2ServerApp.odex)  /system/app/Iap2ServerApp.odex"
  echo "$(m5 $R/system/onebin/ax1_kr/featurexml.cfg)  /system/onebin/ax1_kr/featurexml.cfg"; echo "nothex  /x"; echo "abc  /short"; } > $T/stock-md5
# #126 A: 순정 차량 서비스 덤프(dumpsys). "이름: 숫자" 꼴만 남고 글자 값(VIN 꼴)·전화번호 꼴·기호가 든 이름은 빠져야 한다.
# 탭으로 들여 쓴 줄도 남고(PR #129 리뷰 7), 10진 10자리·16진 9자리 이상인 값(IMEI·전화번호·MAC 꼴)은 빠지되 9자리·8자리는 남는다(리뷰 8).
# bcm은 서비스가 없고, datc는 두 줄을 낸 뒤 37초 멈춘다(NX4_DSYS_WAIT=1초 뒤 죽이고 받은 데까지 거름, 리뷰 9)
mkdir -p $T/ddumps
printf '%s\n' 'USM' '  ASSISTANCE_WARNINGVOLUME : 2' 'mRearBelt[0]=1' 'SeatBeltReminder = 0x1F' 'VIN : KMHVINX12345' 'phone=010-1234-5678' 'Odo/km: 1234' 'imei: 356938035643809' 'phoneNumber = 01012345678' 'btAddr = 0x001122334455' 'odoMeter: 123456789' 'flags = 0xFFFFFFFF' > $T/ddumps/com.hkmc.micom.usm
printf '\tseatBelt[2]: 0\n' >> $T/ddumps/com.hkmc.micom.usm
echo "Can't find service: com.hkmc.micom.bcm" > $T/ddumps/com.hkmc.micom.bcm
printf 'DATC\nTEMP: 22\n' > $T/ddumps/com.hkmc.micom.datc; echo 37 > $T/ddumps/com.hkmc.micom.datc.sleep
printf 'HEV\nSOC: 55\n' > $T/ddumps/com.hkmc.micom.hev
cp $T/bin/bb $R/system/bin/busybox
echo aplog > $R/data/nx4-kor/logs/ap.log; echo svclog > $HD/logs/nx4-kor/ap.log; echo hmgapi-install > $HD/install.log; mkdir -p $HD/logs/hmgapi; echo hmgapiwifi > $HD/logs/hmgapi/wifi.log; echo hmgapilog > $HD/logs/hmgapi/log.log; echo hmgapilog1 > $HD/logs/hmgapi/log.log.1
echo mapcar > $R/data/local/tmp/nx4-kor/map-car.txt; echo status > $R/data/local/tmp/nx4-kor-status.txt
echo "wpa_passphrase=SECRETPW" > $R/data/misc/wifi/softap.conf; echo SECRETPW > $R/data/nx4-kor/backup/softap.conf
mkdir -p $R/system/etc/permissions $R/system/onebin/nx4hev_kr; : > $R/system/etc/permissions/com.hkmc.software.wifi.module.xml
echo "-/system/etc/permissions/com.hkmc.software.wifihotspot.xml" > $R/system/onebin/nx4hev_kr/featurexml.cfg
echo "feature:com.hkmc.software.wifi.module" > $T/features
# 동글 준비 정보(#48): 커널(/proc, /sys/module), 차 커널 설정, 순정 Wi-Fi 드라이버·HAL·hostapd, USB 장치, 네트워크 장치, 커널 로그.
# 일련번호·MAC은 들어가지 않아야 한다(SERIALX, MACX)
mkdir -p $R/proc/sys/kernel $R/sys/module/module/parameters $R/sys/module/tcc_dwc_otg/parameters $R/sys/module/cfg80211 $R/system/wifi \
  $R/sys/bus/usb/devices/1-1 $R/sys/bus/usb/devices/usb1 $R/sys/bus/usb/drivers/rtl88x2bu/1-1:1.0 $R/sys/class/net/wlan0
echo 3.18.24-tcc > $R/proc/sys/kernel/osrelease; echo 0 > $R/proc/sys/kernel/modules_disabled; echo N > $R/sys/module/module/parameters/sig_enforce
echo "Linux version 3.18.24-tcc (gcc version 4.7)" > $R/proc/version; echo "bcmdhd 1234 0 - Live 0x00000000" > $R/proc/modules
echo 1 > $R/sys/module/tcc_dwc_otg/parameters/vbus_control_enable
printf 'CONFIG_CFG80211=y\nCONFIG_MODVERSIONS=n\n' > $T/kconfig; gzip -c $T/kconfig > $R/proc/config.gz
printf 'dhd\nvermagic=3.18.24-tcc SMP preempt mod_unload ARMv7 p2v8 \nlicense=GPL\n' > $R/system/wifi/bcmdhd.ko; echo fw > $R/system/wifi/fw_bcmdhd.bin
printf 'wifi_load_driver\n/system/wifi/bcmdhd.ko\niface_name=\nwifi_check_module_info\nunrelated text\n' > $R/system/lib/libhardware_legacy.so
# #80 차 확인(mount.txt): init·이 설치기·system_server·이름에 hmgapi가 든 프로세스 모두의 ppid·시작 시각·mount 이름공간·SELinux
# 도메인, init과 이름공간이 다른 프로세스, mountinfo, SELinux, avc 줄.
# 이름공간 링크는 ls -l로 읽으므로 대상 이름만 가진 링크로 흉내 낸다. system_server는 다른 이름공간에 둔다.
# HMG-API 데몬(245)은 실제 모양(comm hmgapid, ppid 1)으로 두고, /proc 사전 순으로 그보다 앞서는 미끼를 둔다(PR #84 리뷰 1):
# 다른 이름공간의 hmgapid 클라이언트(12345, ppid 777), 차량 서비스 hmgapi.vehicle(1532), 이름에 공백·글롭 문자가 든 것(1600, 리뷰 4).
# 명령줄에만 hmgapid가 든 300(app_process)은 적지 않는다. 888은 이름공간 링크가 없다(읽지 못함, 리뷰 3)
for _p in 1 self 200 245 300 400 777 888 999 1532 1600 12345; do mkdir -p $R/proc/$_p/ns $R/proc/$_p/attr; done
for _p in 1 self 245 300 400 1532 1600 999; do ln -s 'mnt:[4026531840]' $R/proc/$_p/ns/mnt; done
ln -s 'mnt:[4026532001]' $R/proc/200/ns/mnt
for _p in 777 12345; do ln -s 'mnt:[4026532999]' $R/proc/$_p/ns/mnt; done
for _p in 1:init self:sh 200:system_server 245:hmgapid 300:app_process 400:zygote 777:com.example.app 888:kthreadx 999:deniedproc 1532:hmgapi.vehicle "1600:hmgapi w *" 12345:hmgapid; do
  echo "${_p#*:}" > "$R/proc/${_p%%:*}/comm"
done
echo hmgapid > $R/proc/300/cmdline
# stat: 1 pid, 2 (comm), 3 state, 4 ppid, 22 시작 시각(1/100초)
mkstat() { printf '%s (%s) S %s %s%s 100 0\n' "$1" "$2" "$3" "$(printf '0 %.0s' $(seq 1 17))" "$4" > "$R/proc/$5/stat"; }
mkstat 1 init 0 0 1; mkstat 4242 sh 1 99900 self; mkstat 200 system_server 150 1234 200; mkstat 245 hmgapid 1 810 245
mkstat 1532 hmgapi.vehicle 300 4100 1532; mkstat 1600 'hmgapi w *' 5 5000 1600; mkstat 12345 hmgapid 777 60000 12345
for _p in 1:u:r:init:s0 200:u:r:system_server:s0 245:u:r:init:s0; do echo "${_p#*:}" > $R/proc/${_p%%:*}/attr/current; done
_mi='1 0 179:2 / / ro,relatime shared:1 - ext4 /dev/root ro
20 1 179:3 / /system ro,relatime shared:2 - ext4 /dev/block/system ro
21 1 179:4 / /data rw,nosuid shared:3 - ext4 /dev/block/data rw
22 1 0:5 / /dev rw,nosuid shared:4 - tmpfs tmpfs rw'
printf '%s\n' "$_mi" > $R/proc/1/mountinfo; printf '%s\n' "$_mi" > $R/proc/self/mountinfo; printf '%s\n' "$_mi" > $R/proc/245/mountinfo
printf '%s\n' "$_mi" | sed 's/shared:\([0-9]\)/master:\1/' > $R/proc/200/mountinfo
printf '%s\n' "$_mi" | sed 's/shared:\([0-9]\)/master:9/' > $R/proc/12345/mountinfo
mkdir -p $R/sys/fs/selinux; echo 0 > $R/sys/fs/selinux/enforce
printf '#!/bin/sh\necho Permissive\n' > $T/bin/getenforce; chmod +x $T/bin/getenforce
printf 'driver=nl80211\n' > $R/system/bin/hostapd
for f in idVendor:0bda idProduct:b812 speed:480 bMaxPower:500mA bDeviceClass:00 manufacturer:Realtek product:802.11ac_NIC serial:SERIALX; do echo ${f#*:} > $R/sys/bus/usb/devices/1-1/${f%%:*}; done
for f in idVendor:1d6b idProduct:0002 speed:480; do echo ${f#*:} > $R/sys/bus/usb/devices/usb1/${f%%:*}; done
echo MACX > $R/sys/class/net/wlan0/address
STOP_SUBMIT='<4>[  501.006700] rtl8831bu: role-stop role=0 stage=submit phl=12 usb=0 removing=1 surprise=1 unloading=0 disp=63'
# 커널 오류와 그 호출 스택(#122): 이 줄들은 USB·Wi-Fi 낱말이 없어도 남아야 한다
KOOPS1='<0>[  502.100000] Unable to handle kernel NULL pointer dereference at virtual address 00000010'
KOOPS2='<0>[  502.100100] PC is at nx4_log_role_stop_failure+0x20/0x90 [bcmdhd]'
KOOPS3='<4>[  502.100200] [<c0123456>] (rtw_phl_wifi_role_stop+0x30/0x90 [bcmdhd]) from [<c0234567>] (khubd+0x10/0x20)'
# 낱말이 없는 호출 스택 프레임도 남아야 스택이 끊기지 않는다(PR #123 리뷰 2)
KOOPS4='<4>[  502.100300] [<c0345678>] (kthread+0x10/0x20) from [<c0456789>] (ret_from_fork+0x14/0x38)'
STOP_COMPLETE='<4>[  520.790100] rtl8831bu: role-stop role=0 stage=completion phl=8 usb=7 removing=1 surprise=0 unloading=1 disp=31'
# MAC이 든 줄(순정 bcmdhd, Realtek, 대시 꼴)은 빠져야 한다(PR #66 리뷰 1)
printf '%s\n' "<6>[   30.1] usb 1-1: new high-speed USB device number 2 using ehci-tcc" "<6>[   30.2] usb 1-1: SerialNumber: SERIALX" "<6>[   31.0] hmgapi-hook: something else" \
  "<4>[   32.0] dhd_attach: Broadcom Dongle Host Driver mac=00:90:4c:11:22:33" "<4>[   33.0] RTW: rtw_macaddr_cfg MAC Address  = 00:e0:4c:aa:bb:cc" \
  "<4>[   34.0] wlan0: link up 00-e0-4c-dd-ee-ff" "<4>[   35.0] RTW: rtw_ndev_init(wlan0) if1" \
  "$STOP_SUBMIT" "$STOP_COMPLETE" "<4>[   36.0] rtl88x2bu: hwaddr 00e04c445566" "<4>[   37.0] rtl88x2bu: probe 00E04C778899 done" \
  '<5>[   38.0] type=1400 audit(1795680663.510:42): avc: denied { module_load } for pid=245 comm="hmgapid" scontext=u:r:init:s0 tcontext=u:object_r:system_file:s0 tclass=system' \
  '<5>[   38.1] type=1400 audit(1795680663.520:43): avc: denied { read } for pid=777 comm="com.example.app" laddr=00:e0:4c:aa:bb:cc tclass=file' \
  "$KOOPS1" "$KOOPS2" "$KOOPS3" "$KOOPS4" "<4>[   40.4] oops frame with MAC phl_x 00:e0:4c:12:34:56 dropped" "<6>[   41.0] mmc0: unrelated card line" > $T/ddmesg
# 순정 iAP2 로그(#90, logcat -d): iAP2·길안내·차선 줄만 iap2/logcat-iap2.txt에 남고, 다른 앱 줄은 빠지고, 일련번호·MAC 꼴이 든 iAP2 줄은
# 시각·태그만 남아야 한다(16진 패킷 덤프에 5204가 들면 그렇다고). 차의 logcat처럼 버퍼마다 머리줄(--------- beginning of …)이 있다(PR #129 리뷰 2·4)
LC_RG='12-03 09:26:01.400  1146  1160 D Iap2Service: Iap2SvcStartRouteGuidanceUpdate componentName[0] RouteGuidanceComponent0'
LC_CMD='12-03 09:26:01.500   900   910 D libiap2session: iAP2ControlSessionHandler 3 sessionType 1 cmd 0x5204'
LC_LANE='12-03 09:26:01.600   900   910 D CarPlay: LaneGuidanceInformation index 1 lanes 3'
printf '%s\n' '--------- beginning of /dev/log/main' "$LC_RG" "$LC_CMD" "$LC_LANE" '12-03 09:26:02.000   500   510 I ActivityManager: Start proc com.example.app' \
  '--------- beginning of /dev/log/system' '12-03 09:26:03.000   900   910 D Iap2Identification: SerialNumber SERIALX' \
  '12-03 09:26:04.000   900   910 D iAP2Bt: peer 00:11:22:33:44:55 connected' '12-03 09:26:05.000   900   910 D libiap2session: iAP2 rx 40400012520400a1b2c3d4e5f6' > $T/dlogcat
collect_usb() {
  mkdir -p "$R/data/data/io.github.jayparklab.nx4kor/files" "$HD/public" "$R/proc"
  echo 123 > "$R/data/data/io.github.jayparklab.nx4kor/files/diag.req"
  echo "test $U vfat rw 0 0" > "$R/proc/mounts"
  : > "$T/calls"; : > "$T/pubs"; : > "$T/order"; : > "$T/tb-sleep.pids"; echo "500.00 1.00" > $T/dguptime
  env $TSX PATH=$T/tb:$P0 ROOT=$R HMGAPID=$T/bin/hmgapid NX4_USB_DIRS="$U" BOOT_ID=$T/bootid UPTIME=$T/dguptime NX4_STOCK_MD5=$T/stock-md5 NX4_STOCK_FILES="$SKF" sh "$B/mod/svc/diag.sh" > "$T/diag.log" 2>&1
  echo $? > "$T/ts.rc"
}
# $T/pubs(진단 결과를 쓸 때마다의 내용)를 한 번에 한 줄 "상태 pct 단계 took"으로(값이 없으면 -)
pubs_rows() {
  _ps=
  while IFS= read -r _pl; do
    case "$_pl" in
      ---) echo "$_ps $_pp $_pt $_pk"; _ps= ;;
      *) if [ -z "$_ps" ]; then set -- $_pl; _ps=$2; _pp=-; _pt=-; _pk=-
         else case "$_pl" in pct=*) _pp=${_pl#pct=} ;; step=*) _pt=${_pl#step=} ;; took=*) _pk=${_pl#took=} ;; esac; fi ;;
    esac
  done < $T/pubs
}
# 이 회는 진단 기록만 본다. backup이 있어 설치기가 2.0.x 되돌리기 길을 타지 않게 legacy-2.0을 치워(가드에서 아무것도 바꾸지 않고 멈춤)
# 진단 기록에 백업 폴더가 들어가지 않는지만 본다(PR #52 리뷰 10). 끝나면 backup을 지운다
rm -rf $K/diag; legoff
_dt0=$(date +%s)
# 이 회만 Car Report를 만드는 동안 60초가 흐른 것처럼 한다(부팅 뒤 500초 → 560초, 가짜 hmgapid engine report)
echo "560.00 1.00" > $T/dguptime.next
TSX="NX4_DMESG=$T/ddmesg NX4_LOGCAT=$T/dlogcat NX4_DUMPSYS=$T/ddumps NX4_DSYS_WAIT=1"; collect_usb; TSX=
_dt=$(( $(date +%s) - _dt0 ))
pubs_rows > $T/pubrows
check "관리 앱 진단 진행(2026-12-03): 결과 파일 첫 줄 아래 pct·step·took. 단계 7개를 차례로 알리고 단계·%가 줄지 않음, 끝날 때만 running이 아님" \
  '[ "$(head -n 1 $T/pubrows)" = "running 0 1/7 0" ] && [ "$(cut -d" " -f3 $T/pubrows | uniq | tr "\n" " ")" = "1/7 2/7 3/7 4/7 5/7 6/7 7/7 " ] && cut -d" " -f2 $T/pubrows | sort -c -n && [ "$(grep -vc "^running " $T/pubrows)" = 1 ] && [ "$(tail -n 1 $T/pubrows)" = "done 100 7/7 60" ]' || cat $T/pubrows
check "  USB 저장(7단계)은 항목마다 %를 올리고(75→95%), sync를 기다리는 동안 96% \"마무리\", 그 뒤에만 done(관리 앱이 \"이제 USB를 빼도 됩니다\"를 보임)" \
  '[ "$(awk "\$1 == \"running\" && \$2 > 75 && \$2 < 96" $T/pubrows | cut -d" " -f2 | sort -u | wc -l)" -ge 3 ] && grep -qx "running 96 7/7 60" $T/pubrows && grep -qx "123 running USB에 쓰기를 마무리하고 있습니다." $T/pubs && grep -q "^123 done NX4/diag/" "$HD/public/nx4-kor-diag.txt" && grep -qx "pct=100" "$HD/public/nx4-kor-diag.txt" && grep -qx "step=7/7" "$HD/public/nx4-kor-diag.txt" && grep -qx "took=60" "$HD/public/nx4-kor-diag.txt"' || { cat $T/pubrows; cat "$HD/public/nx4-kor-diag.txt"; }
check "  끝 차례: 96% 마무리 → sync → 이름 바꾸기 → sync → done(완료 뒤에는 USB에 쓰는 일이 없음, PR #134 리뷰 3)" \
  '[ "$(tail -n 5 $T/order | tr "\n" " ")" = "PUB running 96 SYNC REN SYNC PUB done 100 " ] && [ "$(grep -c "^PUB done" $T/order)" = 1 ]' || cat $T/order
check "  단계마다 시작을 diag.log에 부팅 뒤 초와 함께 남김(차의 기록으로 단계별 걸린 시간을 보고 %를 고치려고), 끝도 남김" \
  '[ "$(grep -c "^진단 단계 " $T/diag.log)" = 7 ] && grep -qx "진단 단계 1/7(0%): USB를 확인하고 있습니다. (부팅 뒤 500초)" $T/diag.log && grep -qx "진단 단계 2/7(2%): 내비 상태를 모으고 있습니다. (부팅 뒤 500초)" $T/diag.log && grep -qx "진단 단계 6/7(65%): HMG-API 상태와 기록을 모으고 있습니다. (부팅 뒤 500초)" $T/diag.log && grep -qx "진단 단계 7/7(75%): USB에 저장하고 있습니다. (부팅 뒤 560초)" $T/diag.log && grep -q "^진단 끝: NX4/diag/[0-9-]* (부팅 뒤 560초)$" $T/diag.log' || grep "^진단" $T/diag.log
check "관리 앱 진단 수집: 순정 기능(pm list features), /system/etc/permissions 목록, onebin의 featurexml.cfg 사본은 없음(2026-12-09)" \
  'grep -qx "feature:com.hkmc.software.wifi.module" $(dg)/features.txt && grep -q "com.hkmc.software.wifi.module.xml" $(dg)/permissions-ls.txt && ! ls $(dg)/featurexml-*.cfg >/dev/null 2>&1' || ls $(dg)
rm -f $T/features
CORE5=$(md5sum < $R/system/lib/libCarPlayCore.so | cut -d" " -f1)
check "관리 앱 진단 수집: NX4/diag/<시각>/에 /system/lib 아래 모든 파일(하위 폴더·링크 포함)의 md5와 경로, ls -lR" \
  '[ "$(ls $K/diag | wc -l)" -eq 1 ] && grep -q "^$CORE5  .*/system/lib/libCarPlayCore.so$" $(dg)/system-lib-md5.txt && grep -q "^$CORE5  .*/system/lib/liblink.so$" $(dg)/system-lib-md5.txt && grep -q "  .*/system/lib/hw/gralloc.so$" $(dg)/system-lib-md5.txt && [ "$(wc -l < $(dg)/system-lib-md5.txt)" -eq 5 ] && grep -q "liblink.so -> libCarPlayCore.so" $(dg)/system-lib-ls.txt' || cat $(dg)/system-lib-md5.txt
check "관리 앱 진단 수집(#90): 이름에 iap2가 든 순정 라이브러리·앱은 사본 없이 이름만 iap2/files.txt에(2026-12-09), iap2/에는 공개하지 말라는 README.txt와 iap2·carplay 파일 목록" \
  '[ ! -e $(dg)/stock ] && ! ls -R $(dg) | grep -q -e "^libiap2session.so$" -e "^Iap2ServerApp.odex$" && [ "$(ls $(dg)/iap2 | wc -l)" -eq 3 ] && grep -q "공개 이슈나 저장소에 올리지 마세요" $(dg)/iap2/README.txt && ! grep -q "stock 폴더" $(dg)/iap2/README.txt && grep -qx /system/lib/libiap2session.so $(dg)/iap2/files.txt && grep -qx /system/app/Iap2ServerApp.odex $(dg)/iap2/files.txt && grep -qx /system/lib/libCarPlayCore.so $(dg)/iap2/files.txt && grep -qx /system/etc/carplay_conf.xml $(dg)/iap2/files.txt && ! grep -q Settings.apk $(dg)/iap2/files.txt && [ ! -f $(dg)/iap2/none.txt ] && grep -q "이름에 iap2가 든 순정 라이브러리·앱 2개가 있음(iap2/files.txt, 사본은 모으지 않음)" $T/diag.log' || { ls -laR $(dg); cat $(dg)/iap2/files.txt; }
check "관리 앱 진단 수집(#90): 순정 iAP2 로그(logcat)의 iAP2·길안내·차선 줄만 iap2/logcat-iap2.txt에, 다른 앱 줄은 뺌, 일련번호·MAC 꼴이 든 iAP2 줄은 시각·태그만(5204가 들면 그렇다고), 버퍼 머리줄은 세지 않고 전체·남긴·내용을 뺀 줄 수와 첫·끝 줄의 날짜·시각, 거르지 않은 logcat은 USB에 남기지 않음" \
  'LG=$(dg)/iap2/logcat-iap2.txt; grep -Fxq "$LC_RG" $LG && grep -Fxq "$LC_CMD" $LG && grep -Fxq "$LC_LANE" $LG && [ "$(grep -vc "^#" $LG)" = 6 ] && ! grep -q -e ActivityManager -e SERIALX -e 00:11:22 -e a1b2c3 -e beginning $LG && grep -Fxq "12-03 09:26:03.000   900   910 D Iap2Identification: (일련번호·MAC 꼴이 있어 내용을 뺌)" $LG && grep -Fxq "12-03 09:26:04.000   900   910 D iAP2Bt: (일련번호·MAC 꼴이 있어 내용을 뺌)" $LG && grep -Fxq "12-03 09:26:05.000   900   910 D libiap2session: (일련번호·MAC 꼴이 있어 내용을 뺌, 5204가 듦)" $LG && grep -qx "# 전체 7줄 중 6줄(그중 일련번호·MAC 꼴이라 내용을 뺀 줄 3)" $LG && grep -qx "# 첫 줄 시각: 12-03 09:26:01.400" $LG && grep -qx "# 끝 줄 시각: 12-03 09:26:05.000" $LG && ! grep -rq "Start proc com.example.app" $(dg) && grep -q "순정 iAP2 로그를 모음(iap2/logcat-iap2.txt)" $T/diag.log' || cat $(dg)/iap2/logcat-iap2.txt
check "관리 앱 진단 수집(#126 A): 순정 차량 서비스 4개(com.hkmc.micom.usm·bcm·datc·hev)의 dumpsys에서 \"이름: 숫자\" 꼴의 줄만 micom-dumpsys.txt에(배열 이름·16진·탭 들여쓰기 포함), 글자 값·전화번호 꼴·기호가 든 이름은 뺌, 10진 10자리·16진 9자리 이상인 값은 빼고 그 줄 수를 적음(9·8자리는 남김), 서비스가 없으면 그렇다고 적음" \
  'MD=$(dg)/micom-dumpsys.txt; grep -qx "== com.hkmc.micom.usm: 전체 13줄 중 숫자 줄 6, 긴 숫자 값 3줄은 뺌" $MD && grep -Fxq "ASSISTANCE_WARNINGVOLUME : 2" $MD && grep -Fxq "mRearBelt[0]=1" $MD && grep -Fxq "SeatBeltReminder = 0x1F" $MD && grep -Fxq "seatBelt[2]: 0" $MD && grep -Fxq "odoMeter: 123456789" $MD && grep -Fxq "flags = 0xFFFFFFFF" $MD && ! grep -q -e VINX -e 010-1234 -e Odo -e 356938 -e 01012345678 -e 0x0011 $MD && grep -q "^== com.hkmc.micom.bcm: 서비스가 없음" $MD && grep -qx "== com.hkmc.micom.hev: 전체 2줄 중 숫자 줄 1" $MD && grep -qx "SOC: 55" $MD && grep -q "순정 차량 서비스 4개의 숫자 줄을 모음(micom-dumpsys.txt)" $T/diag.log' || cat $(dg)/micom-dumpsys.txt
check "관리 앱 진단 수집(#126 A, PR #129 리뷰 9): 끝나지 않는 dumpsys는 NX4_DSYS_WAIT초(차에서 10초)만 기다리고 죽인 뒤 받은 데까지 거름(진단 전체가 37초를 기다리지 않음, 멈춘 프로세스가 남지 않음), 시간 안에 끝나지 않았다고 적음" \
  'MD=$(dg)/micom-dumpsys.txt; [ "$(cat $T/ts.rc)" = 0 ] && [ $_dt -lt 30 ] && grep -qx "== com.hkmc.micom.datc: 1초 안에 끝나지 않아 기다리지 않음. 받은 2줄 중 숫자 줄 1" $MD && grep -qx "TEMP: 22" $MD && [ "$(grep -vc -e "^#" -e "^==" $MD)" = 8 ] && grep -q "순정 차량 서비스 덤프 1개가 1초 안에 끝나지 않아 기다리지 않음" $T/diag.log && tbsleep_ran 37 && ! tbsleep_alive 37' || { echo "걸린 시간 ${_dt}초"; cat $(dg)/micom-dumpsys.txt; }
check "관리 앱 진단 수집(stock/, 2026-12-09): 사본 대상(STOCK_FILES)이 비어 있으면 stock/ 폴더를 만들지 않고 순정 파일을 하나도 복사하지 않음(framework·텔레매틱스 앱·featurexml.cfg·커널 설정 포함), 전의 framework/ 폴더도 없음, 기록에 순정 파일 줄 없음" \
  '[ ! -e $(dg)/stock ] && [ ! -e $(dg)/framework ] && [ ! -e $(dg)/dongle/config.gz ] && [ ! -e $(dg)/dongle/config.txt ] && ! ls -R $(dg) | grep -q -e "\.odex$" -e "\.apk$" -e "^featurexml" && ! grep -q -e "순정 파일" -e "framework odex" -e 텔레매틱스 $T/diag.log && grep -qx "STOCK_FILES=\${NX4_STOCK_FILES-}" $B/mod/svc/diag.sh' || { ls -laR $(dg); grep "순정 파일" $T/diag.log; }
_bad5=$(grep -v "^#" $B/mod/svc/stock-md5.txt | grep -vcE "^[0-9a-f]{32}  /[^ ]+$")
check "  저장소의 이미 모은 순정 파일 목록(mod/svc/stock-md5.txt): 줄마다 \"<md5 32자>  <차의 경로>\", 빈 파일의 md5와 이제 모으지 않는 framework 파일은 없음, 설치된 모드의 svc/에 들어가고 진단은 그것을 기본으로 읽음" \
  '[ "$_bad5" = 0 ] && ! grep -q "^d41d8cd98f00b204e9800998ecf8427e" $B/mod/svc/stock-md5.txt && grep -q "^fc7cb675b46a44bd893a1edc054c5e71  /system/lib/libiap2session.so$" $B/mod/svc/stock-md5.txt && ! grep -q " /system/framework/" $B/mod/svc/stock-md5.txt && cmp -s $B/mod/svc/stock-md5.txt $HD/mods/nx4-kor/svc/stock-md5.txt && grep -qx "STOCK_MD5=\${NX4_STOCK_MD5:-\$INST/svc/stock-md5.txt}" $B/mod/svc/diag.sh' || echo "틀린 줄 ${_bad5}개"
check "관리 앱 진단 수집: info.txt(판·공식 무선 모드 판·getprop·내비 busybox 유무·wifi_ap_on), HMG-API 상태·Car Report 복사, 이 모드와 HMG-API 기록(설치·Wi-Fi 지기·log.log와 넘긴 .1)" \
  'grep -qx "installed_mod: $V" $(dg)/info.txt && grep -qx "usb_mod: $V" $(dg)/info.txt && grep -qx "installed_wireless: $WV" $(dg)/info.txt && grep -qx "usb_wireless: $WV" $(dg)/info.txt && grep -q "^ro.build.product: NX4.KOR" $(dg)/info.txt && grep -qx "system_busybox: yes" $(dg)/info.txt && grep -qx "md5_busybox: $R/system/bin/busybox" $(dg)/info.txt && grep -qx "wifi_ap_on: 1" $(dg)/info.txt && grep -qx "hmgapid engine status" $T/calls && [ -f $(dg)/hmgapi-status.txt ] && grep -q "^saved: " $(dg)/car-report.txt && [ -f $(dg)/car-report-test.json ] && [ -f $(dg)/car-report-test.md ] && grep -qx aplog $(dg)/logs/ap.log && grep -qx svclog $(dg)/logs/service/ap.log && grep -qx hmgapi-install $(dg)/logs/hmgapi-install.log && grep -qx hmgapiwifi $(dg)/logs/hmgapi-wifi.log && grep -qx hmgapilog $(dg)/logs/hmgapi-log.log && grep -qx hmgapilog1 $(dg)/logs/hmgapi-log.log.1 && grep -qx mapcar $(dg)/logs/map-car.txt && grep -qx status $(dg)/logs/nx4-kor-status.txt && grep -q "^123 done NX4/diag/" "$HD/public/nx4-kor-diag.txt"' || cat $(dg)/info.txt
check "관리 앱 진단 수집: 비밀번호가 든 파일(softap.conf, 백업 폴더)은 넣지 않음(이 회는 설치기가 아무것도 바꾸지 않음)" '! grep -rq SECRETPW $K/diag && ! engcalls'
DG=$(dg)/dongle
check "관리 앱 진단 수집(동글 준비, #48): kernel.txt(커널 판·modules_disabled·sig_enforce·cfg80211·vbus 매개변수·boot_id), /proc/modules" \
  'grep -qx "osrelease: 3.18.24-tcc" $DG/kernel.txt && grep -q "^version: Linux version 3.18.24-tcc" $DG/kernel.txt && grep -qx "modules_disabled: 0" $DG/kernel.txt && grep -qx "sig_enforce: N" $DG/kernel.txt && grep -qx "cfg80211: yes" $DG/kernel.txt && grep -qx "tcc_dwc_otg/parameters/vbus_control_enable: 1" $DG/kernel.txt && grep -qx "boot_id: test-boot-id" $DG/kernel.txt && grep -q "^bcmdhd " $DG/modules.txt' || cat $DG/kernel.txt
KCG5=$(md5sum < $R/proc/config.gz | cut -d" " -f1); KCS=$(sha256sum < $T/kconfig | cut -d" " -f1)
check "관리 앱 진단 수집(동글 준비): 차 커널 설정(/proc/config.gz)은 사본 없이(2026-12-09) gz의 md5와 푼 것의 md5·sha256만, 이미 모은 것과 다르면 그렇다고 적고 기록에도(PR #159 리뷰 5), 잠깐 쓴 사본은 작업 폴더에서 지움" \
  '[ ! -e $DG/config.gz ] && [ ! -e $DG/config.txt ] && grep -qx "config.gz md5: $KCG5" $DG/config-sum.txt && grep -qx "config.txt md5: $(m5 $T/kconfig)" $DG/config-sum.txt && grep -qx "config.txt sha256: $KCS" $DG/config-sum.txt && grep -qx "config.gz: 이미 모은 것과 다름: 커널이 바뀌었을 수 있음(diag.sh STOCK_FILES에 /proc/config.gz를 더해 다시 모음)" $DG/config-sum.txt && grep -q "커널 설정(/proc/config.gz)이 이미 모은 것과 다름(dongle/config-sum.txt)" $T/diag.log && ! find $R/data/nx4-kor/diag-jobs -name "config.*" | grep -q .' || cat $DG/config-sum.txt
KO5=$(md5sum < $R/system/wifi/bcmdhd.ko | cut -d" " -f1)
check "관리 앱 진단 수집(동글 준비): /system/wifi 목록·md5, 순정 bcmdhd.ko의 vermagic, HAL·hostapd의 드라이버 문자열(관계없는 줄은 뺌)" \
  'grep -q "fw_bcmdhd.bin" $DG/system-wifi-ls.txt && grep -qx "$KO5  /system/wifi/bcmdhd.ko" $DG/system-wifi-md5.txt && grep -q "^/system/wifi/bcmdhd.ko: vermagic=3.18.24-tcc SMP preempt mod_unload ARMv7 p2v8" $DG/ko-vermagic.txt && grep -qx "== /system/lib/libhardware_legacy.so" $DG/wifi-strings.txt && grep -qx "iface_name=" $DG/wifi-strings.txt && grep -qx "/system/wifi/bcmdhd.ko" $DG/wifi-strings.txt && grep -qx "driver=nl80211" $DG/wifi-strings.txt && ! grep -q "unrelated" $DG/wifi-strings.txt' || cat $DG/wifi-strings.txt $DG/ko-vermagic.txt
check "관리 앱 진단 수집(동글 준비): USB 장치(ID·속도·전력·제품), 드라이버에 붙은 인터페이스, 네트워크 장치, 커널 로그의 USB·Wi-Fi 줄. 일련번호·MAC은 넣지 않음" \
  'grep -q "^1-1 0bda:b812 speed=480 maxpower=500mA class=00 manufacturer=Realtek product=802.11ac_NIC$" $DG/usb.txt && grep -q "^usb1 1d6b:0002 " $DG/usb.txt && grep -q "1-1" $DG/usb-ls.txt && grep -qx "== rtl88x2bu" $DG/usb-drivers.txt && grep -qx "1-1:1.0" $DG/usb-drivers.txt && grep -q "wlan0" $DG/net-ls.txt && grep -q "new high-speed USB device" $DG/dmesg-usb-wifi.txt && grep -q "rtw_ndev_init(wlan0)" $DG/dmesg-usb-wifi.txt && ! grep -q "hmgapi-hook" $DG/dmesg-usb-wifi.txt && ! grep -rqi -e SERIALX -e MACX -e 11:22:33 -e aa:bb:cc -e dd-ee-ff -e 445566 -e 778899 $K/diag && grep -q "동글 준비 정보를 모음" $T/diag.log' || cat $DG/usb.txt $DG/dmesg-usb-wifi.txt
check "#117 진단 USB에 역할 정지 제출·완료 실패와 분리·언로드 상태가 보존됨" \
  'grep -Fxq "$STOP_SUBMIT" "$DG/dmesg-usb-wifi.txt" && grep -Fxq "$STOP_COMPLETE" "$DG/dmesg-usb-wifi.txt"'
check "진단 USB에 커널 오류(Unable to handle·PC is at)와 호출 스택(bcmdhd 모듈·khubd)이 남고, MAC이 든 줄과 관계없는 줄은 빠짐(#122)" \
  'grep -Fxq "$KOOPS1" "$DG/dmesg-usb-wifi.txt" && grep -Fxq "$KOOPS2" "$DG/dmesg-usb-wifi.txt" && grep -Fxq "$KOOPS3" "$DG/dmesg-usb-wifi.txt" && grep -Fxq "$KOOPS4" "$DG/dmesg-usb-wifi.txt" && ! grep -q "oops frame with MAC" "$DG/dmesg-usb-wifi.txt" && ! grep -q "mmc0: unrelated" "$DG/dmesg-usb-wifi.txt"'
check "관리 앱 진단 수집(동글 준비, #80): mount.txt에 SELinux(getenforce·enforce), init·설치기·system_server의 ppid·시작 시각·mount 이름공간·SELinux 도메인, 그 /·/system·/data mountinfo 줄(전파 표시)" \
  'grep -qx "selinux_getenforce: Permissive" $DG/mount.txt && grep -qx "selinux_enforce: 0" $DG/mount.txt && grep -qxF "proc init: pid=1 comm=init ppid=0 start=0.0s ns=mnt:[4026531840] se=u:r:init:s0" $DG/mount.txt && grep -qxF "proc self: pid=self comm=sh ppid=1 start=999.0s ns=mnt:[4026531840] se=?" $DG/mount.txt && grep -qxF "proc system_server: pid=200 comm=system_server ppid=150 start=12.3s ns=mnt:[4026532001] se=u:r:system_server:s0" $DG/mount.txt && grep -qx "== mountinfo system_server(200)" $DG/mount.txt && grep -q "^20 1 179:3 / /system ro,relatime master:2 " $DG/mount.txt && grep -q "^21 1 179:4 / /data .*shared:3" $DG/mount.txt && ! grep -q " /dev rw" $DG/mount.txt && grep -qx "wifi_check_module_info" $DG/wifi-strings.txt' || cat $DG/mount.txt
check "  HMG-API: 이름에 hmgapi가 든 프로세스를 모두 적고 데몬(comm hmgapid, ppid 1)에만 데몬 표시, mountinfo는 데몬 것. 사전 순으로 앞선 클라이언트·차량 서비스를 데몬으로 고르지 않음, 명령줄만 맞는 것은 적지 않음, 이름의 공백·글롭에도 시작 시각이 맞음(PR #84 리뷰 1·4)" \
  'grep -qxF "proc hmgapi: pid=245 comm=hmgapid ppid=1 start=8.1s ns=mnt:[4026531840] se=u:r:init:s0 데몬" $DG/mount.txt && grep -qxF "proc hmgapi: pid=12345 comm=hmgapid ppid=777 start=600.0s ns=mnt:[4026532999] se=?" $DG/mount.txt && grep -qxF "proc hmgapi: pid=1532 comm=hmgapi.vehicle ppid=300 start=41.0s ns=mnt:[4026531840] se=?" $DG/mount.txt && grep -qxF "proc hmgapi: pid=1600 comm=hmgapi w * ppid=5 start=50.0s ns=mnt:[4026531840] se=?" $DG/mount.txt && [ "$(grep -c " 데몬$" $DG/mount.txt)" = 1 ] && ! grep -q "^proc hmgapi: pid=300 " $DG/mount.txt && grep -qx "== mountinfo hmgapid 데몬(245)" $DG/mount.txt && ! grep -q "master:9" $DG/mount.txt' || cat $DG/mount.txt
check "  init과 이름공간이 다른 프로세스 목록(링크를 못 읽으면 ls 오류 문구), avc 줄(MAC 꼴이 든 줄은 뺌)(PR #84 리뷰 2·3)" \
  'sed -n "/^== mount 이름공간이 init/,/^== mountinfo init/p" $DG/mount.txt > $T/nsdiff && grep -qxF "pid=200 comm=system_server ns=mnt:[4026532001]" $T/nsdiff && grep -qxF "pid=777 comm=com.example.app ns=mnt:[4026532999]" $T/nsdiff && grep -qxF "pid=12345 comm=hmgapid ns=mnt:[4026532999]" $T/nsdiff && grep -q "^pid=888 comm=kthreadx ns=읽지 못함(.*888/ns/mnt" $T/nsdiff && ! grep -qE "^pid=(1|245|300|400|999|1532|1600) " $T/nsdiff && grep -qx "== avc(커널 기록, 앞 50줄)" $DG/mount.txt && grep -q "avc: denied { module_load } for pid=245 comm=\"hmgapid\"" $DG/mount.txt && ! grep -q "aa:bb:cc" $DG/mount.txt' || cat $DG/mount.txt
# 셸이 파일을 못 열 때의 문구(self·12345·1532·1600에는 attr/current가 없음)가 mount.txt에 섞이지 않음(PR #84 리뷰 5)
check "  파일을 못 연 셸 문구(attr/current·comm·stat)가 mount.txt에 섞이지 않음(PR #84 리뷰 5)" \
  '! grep -qE "attr/current|/comm|/stat|line [0-9]+:|cannot open" $DG/mount.txt' || cat $DG/mount.txt
# 같은 부팅의 다음 진단(PR #129 리뷰 11): 위 회에서 멈춘 datc는 덤프하지 않고 건너뛰었다고 적는다(dumpsys를 죽여도 서비스 쪽 dump()
# 바인더 스레드는 남으므로 누를 때마다 하나씩 묶이지 않게). 다른 서비스와 나머지 진단은 그대로 모은다. 지난 부팅 줄(usm)은 보지 않고,
# 이번에 새로 멈춘 hev를 적을 때 이번 부팅 줄만 남긴다. 끝나면 적어 둔 파일과 멈춤 픽스처를 지운다(뒤 회에 영향 없게)
_st=$R/data/nx4-kor/diag-dumpsys-stuck; _st1=$(cat $_st 2>/dev/null)
echo "old-boot-id com.hkmc.micom.usm" >> $_st; echo 38 > $T/ddumps/com.hkmc.micom.hev.sleep
rm -rf $K/diag; _dt0=$(date +%s)
TSX="NX4_DMESG=$T/ddmesg NX4_LOGCAT=$T/dlogcat NX4_DUMPSYS=$T/ddumps NX4_DSYS_WAIT=1"; collect_usb; TSX=
_dt=$(( $(date +%s) - _dt0 ))
check "관리 앱 진단 수집(#126 A, PR #129 리뷰 11): 끝나지 않은 서비스는 부팅 id와 함께 적어 두고, 같은 부팅의 다음 진단에서는 그 서비스만 덤프하지 않음(건너뛰었다고 적음), 다른 서비스와 나머지 진단(iap2)은 그대로 모음, 지난 부팅 줄은 보지 않고 새로 적을 때 뺌" \
  'MD=$(dg)/micom-dumpsys.txt; [ "$_st1" = "test-boot-id com.hkmc.micom.datc" ] && [ "$(cat $T/ts.rc)" = 0 ] && [ $_dt -lt 30 ] && grep -qx "== com.hkmc.micom.datc: 이번 부팅에서 전에 덤프가 끝나지 않아 건너뜀(서비스 쪽 dump()가 아직 묶여 있을 수 있음, 재부팅 뒤 다시 모음)" $MD && ! grep -qx "TEMP: 22" $MD && grep -qx "== com.hkmc.micom.usm: 전체 13줄 중 숫자 줄 6, 긴 숫자 값 3줄은 뺌" $MD && grep -qx "== com.hkmc.micom.hev: 1초 안에 끝나지 않아 기다리지 않음. 받은 2줄 중 숫자 줄 1" $MD && [ "$(wc -l < $_st)" -eq 2 ] && grep -qx "test-boot-id com.hkmc.micom.datc" $_st && grep -qx "test-boot-id com.hkmc.micom.hev" $_st && ! grep -q old-boot-id $_st && grep -q "순정 차량 서비스 1개는 이번 부팅에서 전에 덤프가 끝나지 않아 건너뜀" $T/diag.log && [ -f $(dg)/iap2/files.txt ] && [ -f $(dg)/iap2/logcat-iap2.txt ] && tbsleep_ran 38 && ! tbsleep_alive 37 38' || { echo "걸린 시간 ${_dt}초, 처음 적힌 줄: $_st1"; cat $(dg)/micom-dumpsys.txt; cat $_st; }
rm -f $_st $T/ddumps/com.hkmc.micom.datc.sleep $T/ddumps/com.hkmc.micom.hev.sleep
# 차의 툴박스 ls처럼 링크 대상을 못 읽으면 아무것도 찍지 않는 경우(거절, PR #84 리뷰 3): 999의 이름공간 링크만 그렇게 흉내 낸다
printf '#!/bin/sh\nfor a; do case "$a" in */proc/999/ns/mnt) exit 1 ;; esac; done\nexec /bin/ls "$@"\n' > $T/bin/ls; chmod +x $T/bin/ls
rm -rf $K/diag; TSX="NX4_DMESG=$T/ddmesg"; collect_usb; TSX=; rm -f $T/bin/ls; DG=$(dg)/dongle
check "  툴박스 ls가 링크 대상을 못 읽어 아무것도 찍지 않으면(거절) \"링크는 있음\"으로 적고 \"없음\"으로 적지 않음(PR #84 리뷰 3)" \
  'grep -qxF "pid=999 comm=deniedproc ns=읽지 못함(링크는 있음, 대상을 못 읽음: 거절일 수 있음)" $DG/mount.txt && ! grep -q "ns=없음" $DG/mount.txt && grep -qxF "proc system_server: pid=200 comm=system_server ppid=150 start=12.3s ns=mnt:[4026532001] se=u:r:system_server:s0" $DG/mount.txt' || cat $DG/mount.txt
legon; rm -rf $R/data/nx4-kor/backup
# 내비의 busybox에 strings·sha256sum·gunzip이 없으면 빈 값 대신 까닭을 적음(PR #66 리뷰 2)
printf '#!/bin/sh\ncase "$1" in strings|sha256sum|gunzip) echo "$1: applet not found" >&2; exit 127 ;; esac\ncommand -v "$1" >/dev/null 2>&1 || exit 127\nexec "$@"\n' > $R/system/bin/busybox
rm -rf $K/diag; collect_usb; DG=$(dg)/dongle
check "관리 앱 진단 수집(동글 준비): busybox에 gunzip·sha256sum·strings가 없으면 config.gz md5는 남기고, 풀지 못함·vermagic·문자열을 못 읽음을 적음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "config.gz md5: $KCG5" $DG/config-sum.txt && grep -q "^config.txt: busybox로 풀지 못함" $DG/config-sum.txt && [ ! -f $DG/config.txt ] && grep -q "strings나 grep" $DG/ko-vermagic.txt && grep -q "strings나 grep" $DG/wifi-strings.txt && grep -qx "$KO5  /system/wifi/bcmdhd.ko" $DG/system-wifi-md5.txt && grep -q "strings·grep이 없어" $T/diag.log' || cat $DG/config-sum.txt $DG/ko-vermagic.txt
# gunzip은 있고 sha256sum만 없으면 sha256 줄에 까닭을 적음
printf '#!/bin/sh\ncase "$1" in sha256sum) exit 127 ;; esac\ncommand -v "$1" >/dev/null 2>&1 || exit 127\nexec "$@"\n' > $R/system/bin/busybox
rm -rf $K/diag; collect_usb; DG=$(dg)/dongle
check "관리 앱 진단 수집(동글 준비): sha256sum만 없으면 푼 것의 md5는 남기고 sha256 줄에 까닭을 적음" \
  '[ ! -e $DG/config.txt ] && grep -qx "config.txt md5: $(m5 $T/kconfig)" $DG/config-sum.txt && grep -qx "config.txt sha256: busybox에 sha256sum이 없음" $DG/config-sum.txt && grep -q "vermagic=3.18.24-tcc" $DG/ko-vermagic.txt' || cat $DG/config-sum.txt
cp $T/bin/bb $R/system/bin/busybox
# md5를 셀 busybox: 내비에 없으면 설치된 모드의 것. 모두 없으면 그렇다고 적음
rm $R/system/bin/busybox; cp $T/bin/bb $HD/mods/nx4-kor/bin/busybox
collect_usb
check "관리 앱 진단 수집: 누를 때마다 새 폴더, 내비에 busybox가 없으면 설치된 모드의 busybox로 md5" \
  '[ "$(ls $K/diag | wc -l)" -eq 2 ] && grep -rqx "md5_busybox: $HD/mods/nx4-kor/bin/busybox" $K/diag && grep -rqx "system_busybox: no" $K/diag' || { cat "$T/diag.log" "$HD/public/nx4-kor-diag.txt"; ls -la "$K/diag"; }
rm -rf $K/diag $HD/mods/nx4-kor/bin/busybox; cp $T/bin/bb $K/install/payload/bin/busybox
sha256sum < "$T/bin/bb" | cut -d' ' -f1 > "$HD/mods/nx4-kor/bin/diag-busybox.sha256"
collect_usb
check "USB에만 배포 busybox가 있어도 시스템 라이브러리 md5, 커널 설정·해시, 모듈 vermagic을 수집" \
  'grep -q "^$CORE5  .*/system/lib/libCarPlayCore.so$" $(dg)/system-lib-md5.txt && grep -qx "config.txt md5: $(m5 $T/kconfig)" $(dg)/dongle/config-sum.txt && grep -q "$KCS" $(dg)/dongle/config-sum.txt && grep -q "vermagic=3.18.24-tcc" $(dg)/dongle/ko-vermagic.txt && [ ! -e $(dg)/busybox ]'
# 사본 대상(STOCK_FILES)을 주면 그 경로(글롭)만 stock/<차의 경로>에 모으고, md5가 이미 모은 목록에 있으면 list.txt에만 적는다.
# 없는 경로·맞는 것이 없는 글롭은 건너뛴다. 이 뒤 회들도 같은 대상을 쓴다(libIAP2bad.so는 대문자 이름이라 둘째 글롭)
SKF='/system/lib/lib*ap2*.so /system/lib/libIAP2*.so /system/app/Iap2*.odex /system/onebin/*/featurexml.cfg /proc/config.gz /system/lib/nothere.so'
rm -rf $K/diag; collect_usb
check "관리 앱 진단 수집(stock/, STOCK_FILES): 대상의 새 파일만 stock/<차의 경로>에 복사(libiap2session.so, nx4hev_kr featurexml.cfg, config.gz), 이미 모은 것(Iap2ServerApp.odex, ax1_kr featurexml.cfg)은 복사하지 않고 list.txt에 있음, 대상이 아닌 것(TMService.odex, framework)은 없음, 합계를 기록에(새로 3개, 이미 2개), 목록의 주석·틀린 줄은 무시" \
  'S=$(dg)/stock; [ "$(cat $T/ts.rc)" = 0 ] && cmp -s $R/system/lib/libiap2session.so $S/system/lib/libiap2session.so && cmp -s $R/system/onebin/nx4hev_kr/featurexml.cfg $S/system/onebin/nx4hev_kr/featurexml.cfg && cmp -s $R/proc/config.gz $S/proc/config.gz && [ ! -e $S/system/app/Iap2ServerApp.odex ] && [ ! -e $S/system/onebin/ax1_kr ] && [ ! -e $S/system/app/TMService.odex ] && [ ! -e $S/system/framework ] && grep -qx "$(m5 $R/system/lib/libiap2session.so) 모음 /system/lib/libiap2session.so" $S/list.txt && grep -qx "$(m5 $R/system/app/Iap2ServerApp.odex) 있음 /system/app/Iap2ServerApp.odex" $S/list.txt && grep -qx "$(m5 $R/system/onebin/ax1_kr/featurexml.cfg) 있음 /system/onebin/ax1_kr/featurexml.cfg" $S/list.txt && grep -qx "$KCG5 모음 /proc/config.gz" $S/list.txt && [ "$(wc -l < $S/list.txt)" -eq 5 ] && grep -q "공개 이슈나 저장소에 올리지 마세요" $S/README.txt && [ ! -f $S/no-md5.txt ] && ! ls $(dg)/featurexml-*.cfg >/dev/null 2>&1 && [ ! -e $(dg)/dongle/config.gz ] && grep -q "순정 파일 새로 3개를 모으고(stock/), 이미 모은 2개는 목록에만 적음(stock/list.txt)" $T/diag.log && grep -q "^123 done NX4/diag/" "$HD/public/nx4-kor-diag.txt"' || { ls -laR $(dg)/stock; cat $(dg)/stock/list.txt; grep "순정 파일" $T/diag.log; }
# PR #159 리뷰 4: /proc 파일을 cp가 크기 0으로 보아 빈 사본을 만드는 때를 흉내 낸다. 이 회만 가짜 cat이 libiap2session.so에서
# 아무것도 내지 않고 0으로 끝난다(다른 것은 진짜 cat). 목록에 커널 설정 md5를 더해 config-sum.txt의 "같음"도 본다(리뷰 5)
printf '#!/bin/sh\ncase "$1" in */libiap2session.so) exit 0 ;; esac\nexec /bin/cat "$@"\n' > $T/bin/cat; chmod 755 $T/bin/cat
cp $T/stock-md5 $T/stock-md5.bak; echo "$KCG5  /proc/config.gz" >> $T/stock-md5
rm -rf $K/diag; collect_usb; rm -f $T/bin/cat; mv $T/stock-md5.bak $T/stock-md5
check "관리 앱 진단 수집(stock/, PR #159 리뷰 4·5): 사본의 md5가 원본과 다르면(빈 사본) 실패로 적고 사본을 지워 partial로 알림, 이미 모은 커널 설정이면 config-sum.txt에 같다고 적고 stock/list.txt에 있음" \
  'S=$(dg)/stock; [ "$(cat $T/ts.rc)" = 0 ] && grep -qx "$(m5 $R/system/lib/libiap2session.so) 실패 /system/lib/libiap2session.so" $S/list.txt && [ ! -e $S/system/lib/libiap2session.so ] && cmp -s $R/system/onebin/nx4hev_kr/featurexml.cfg $S/system/onebin/nx4hev_kr/featurexml.cfg && grep -qx "순정 파일 1개를 복사하지 못함(stock/list.txt의 실패)" $(dg)/collection-errors.txt && grep -q "^123 partial NX4/diag/" "$HD/public/nx4-kor-diag.txt" && grep -qx "$KCG5 있음 /proc/config.gz" $S/list.txt && [ ! -e $S/proc ] && grep -qx "config.gz: 이미 모은 것과 같음(svc/stock-md5.txt)" $(dg)/dongle/config-sum.txt && ! grep -q "커널 설정(/proc/config.gz)이 이미 모은 것과 다름" $T/diag.log' || { ls -laR $(dg)/stock; cat $(dg)/stock/list.txt $(dg)/dongle/config-sum.txt; }
# PR #159 리뷰 6: /proc/config.gz를 읽지 못해 빈 내용이면 config-sum.txt에 읽지 못했다고 적고(커널이 바뀐 것으로 적지 않음),
# 사본 대상이어도 빈 사본은 실패로 친다. 빈 순정 파일(/system의 것)은 그대로 모은다
cp $R/proc/config.gz $T/config.gz.keep; : > $R/proc/config.gz; : > $R/system/onebin/ax1_kr/empty.cfg
SKF0=$SKF; SKF="$SKF /system/onebin/ax1_kr/empty.cfg"; rm -rf $K/diag; collect_usb; SKF=$SKF0
mv $T/config.gz.keep $R/proc/config.gz; rm -f $R/system/onebin/ax1_kr/empty.cfg
check "관리 앱 진단 수집(동글 준비·stock/, PR #159 리뷰 6): 빈 /proc/config.gz는 읽지 못했다고 적고 다르다고 적지 않음, 빈 /proc 사본은 실패(partial), 빈 /system 파일은 모음" \
  'S=$(dg)/stock; [ "$(cat $T/ts.rc)" = 0 ] && grep -qx "config.gz: 읽지 못함(빈 내용): 견주지 못함" $(dg)/dongle/config-sum.txt && ! grep -q "이미 모은 것과 다름" $(dg)/dongle/config-sum.txt && grep -q "/proc/config.gz를 읽지 못함(빈 내용, dongle/config-sum.txt)" $T/diag.log && grep -qx "d41d8cd98f00b204e9800998ecf8427e 실패 /proc/config.gz" $S/list.txt && [ ! -e $S/proc/config.gz ] && grep -qx "d41d8cd98f00b204e9800998ecf8427e 모음 /system/onebin/ax1_kr/empty.cfg" $S/list.txt && [ -f $S/system/onebin/ax1_kr/empty.cfg ] && grep -q "^123 partial NX4/diag/" "$HD/public/nx4-kor-diag.txt"' || { cat $(dg)/stock/list.txt $(dg)/dongle/config-sum.txt; }
# 이미 모은 순정 파일 목록이 없으면(설치된 모드에 svc/stock-md5.txt가 없음) 모두 모음
mv $T/stock-md5 $T/stock-md5.off; rm -rf $K/diag; collect_usb; mv $T/stock-md5.off $T/stock-md5
check "  이미 모은 순정 파일 목록이 없으면 그렇다고 기록에 남기고 대상을 모두 모음(Iap2ServerApp.odex·ax1_kr featurexml.cfg도 복사, 있음 줄 없음), 커널 설정은 견주지 못했다고 적음" \
  '[ "$(cat $T/ts.rc)" = 0 ] && cmp -s $R/system/app/Iap2ServerApp.odex $(dg)/stock/system/app/Iap2ServerApp.odex && [ -f $(dg)/stock/system/onebin/ax1_kr/featurexml.cfg ] && ! grep -q " 있음 " $(dg)/stock/list.txt && grep -qF "이미 모은 순정 파일 목록($T/stock-md5)이 없어 모두 모음" $T/diag.log && grep -qx "config.gz: 이미 모은 목록(svc/stock-md5.txt)이 없어 견주지 못함" $(dg)/dongle/config-sum.txt' || cat $(dg)/stock/list.txt $(dg)/dongle/config-sum.txt
rm -rf $K/diag
echo '# changed' >> "$K/install/payload/bin/busybox"
collect_usb
check "USB 사본이 설치 모드가 기록한 SHA-256과 다르면 쓰지 않음" 'grep -qx "md5_busybox: none" $(dg)/info.txt'
rm -rf "$K/diag"
cat > "$T/bin/cp" <<'CPEOF'
#!/bin/sh
case "$1" in
  */payload/bin/busybox) echo incomplete > "$2"; exit 1 ;;
  */car-report-test.json) [ ! -e "${2%/*}/../busybox" ] || exit 1 ;;
esac
exec /bin/cp "$@"
CPEOF
chmod 755 "$T/bin/cp"
collect_usb
check "USB BusyBox 복사 실패 시 Car Report 수집 전에 불완전한 사본을 지우고 기본 진단을 완료" \
  'grep -qx "md5_busybox: none" $(dg)/info.txt && grep -q "^123 done " "$HD/public/nx4-kor-diag.txt" && cmp -s "$HD/public/reports/car-report-test.json" $(dg)/car-report-test.json && [ -f $(dg)/car-report-test.md ] && grep -qx hmgapilog1 $(dg)/logs/hmgapi-log.log.1'
rm "$T/bin/cp"
rm -rf $K/diag $K/install/payload/bin/busybox
rm -f $R/system/lib/libiap2session.so $R/system/app/Iap2ServerApp.odex
collect_usb
check "관리 앱 진단 수집: md5를 셀 busybox가 없으면 그렇다고 적고(이름·크기는 ls -lR) 설치기는 그대로 끝남" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qx "md5_busybox: none" $(dg)/info.txt && grep -q "busybox가 없음" $(dg)/system-lib-md5.txt && grep -q "libCarPlayCore.so" $(dg)/system-lib-ls.txt && grep -q "busybox가 없어" $T/diag.log'
check "관리 앱 진단 수집(#90): 이름에 iap2가 든 라이브러리·앱이 없으면 iap2/none.txt에 적고(README.txt는 그대로) 설치기는 그대로 끝남" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "apk·odex가 없음" $(dg)/iap2/none.txt && [ -f $(dg)/iap2/README.txt ] && [ ! -f $(dg)/iap2/failed.txt ] && grep -q "이름에 iap2가 든 순정 라이브러리·앱이 없음(iap2/none.txt)" $T/diag.log'
check "관리 앱 진단 수집(동글 준비): busybox가 없으면 커널 설정의 md5·문자열이 빠졌다고 적음(사본은 dongle/에 두지 않음)" \
  '[ ! -e $(dg)/dongle/config.gz ] && [ ! -f $(dg)/dongle/config.txt ] && grep -q "busybox가 없음" $(dg)/dongle/config-sum.txt && grep -q "busybox가 없어" $(dg)/dongle/system-wifi-md5.txt && grep -q "0bda:b812" $(dg)/dongle/usb.txt'
check "관리 앱 진단 수집(stock/): busybox가 없으면 md5로 거르지 못해 대상을 모두 복사하고(md5 칸은 -, no-md5.txt), 덤프가 없으면 비었다고 적음" \
  'S=$(dg)/stock; [ "$(cat $T/ts.rc)" = 0 ] && [ -f $S/system/onebin/ax1_kr/featurexml.cfg ] && grep -qxe "- 모음 /system/onebin/ax1_kr/featurexml.cfg" $S/list.txt && [ ! -e $S/system/priv-app ] && [ ! -e $S/system/framework ] && [ ! -f $S/no-grep.txt ] && grep -q "거르지 못하고" $S/no-md5.txt && grep -q "순정 파일을 거르지 못하고 모두 모음(stock/no-md5.txt)" $T/diag.log && grep -qx "== com.hkmc.micom.usm: 덤프가 비어 있음" $(dg)/micom-dumpsys.txt' || { ls -laR $(dg)/stock; cat $(dg)/stock/list.txt; }
# PR #95 리뷰 4·6: 도중에 실패한 순정 파일 복사(USB가 꽉 찬 때 등)는 덜 쓴 사본을 지우고 stock/list.txt(실패)와 기록에 남김.
# 이 회만 가짜 cat이 libIAP2bad.so(대문자 이름) 복사에서 사본을 반쯤 쓰고 실패한다(순정 사본은 cat으로 옮김, PR #159 리뷰 4).
# 다른 것은 진짜 cat으로 넘긴다
echo bad > $R/system/lib/libIAP2bad.so
printf '#!/bin/sh\ncase "$1" in */libIAP2bad.so) echo partial; exit 1 ;; esac\nexec /bin/cat "$@"\n' > $T/bin/cat; chmod 755 $T/bin/cat
rm -f $R/proc/config.gz; rm -rf $K/diag; collect_usb
rm -f $T/bin/cat
check "관리 앱 진단 수집(동글 준비): /proc/config.gz가 없으면 그렇다고 적고 설치기는 그대로 끝남" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -q "config.gz 없음" $(dg)/dongle/config-sum.txt && grep -q "/proc/config.gz가 없음" $T/diag.log'
check "관리 앱 진단 수집(#90): 도중에 실패한 복사(대문자 이름 libIAP2bad.so)는 덜 쓴 사본을 지우고 stock/list.txt에 실패·기록에 적고(none.txt 없음), collection-errors.txt에 적어 결과를 완료가 아닌 partial로 알림(PR #158 리뷰 1·4)" \
  '[ "$(cat $T/ts.rc)" = 0 ] && grep -qxe "- 실패 /system/lib/libIAP2bad.so" $(dg)/stock/list.txt && [ ! -e $(dg)/stock/system/lib/libIAP2bad.so ] && [ ! -f $(dg)/iap2/none.txt ] && grep -q "순정 파일 1개를 복사하지 못함(stock/list.txt의 실패)" $T/diag.log && grep -qx "순정 파일 1개를 복사하지 못함(stock/list.txt의 실패)" $(dg)/collection-errors.txt && grep -q "^123 partial NX4/diag/" "$HD/public/nx4-kor-diag.txt"' || { ls -laR $(dg)/stock; cat $(dg)/stock/list.txt "$HD/public/nx4-kor-diag.txt"; }
rm -f $R/system/lib/libIAP2bad.so; SKF=
# Interrupted jobs, unrelated directories and completed reports on the same stick.
oldpart=.20000101-000000-77.partial
mkdir -p "$K/diag/$oldpart" "$K/diag/.user.partial" "$K/diag/20000101-000000" "$R/data/nx4-kor/diag-jobs/999999-77"
echo "nx4-diag-v1 999999 77 $oldpart" > "$K/diag/$oldpart/.nx4-diag-job"
echo previous-boot > "$R/data/nx4-kor/diag-jobs/999999-77/boot"
echo keep > "$K/diag/20000101-000000/info.txt"
echo keep > "$K/diag/.user.partial/info.txt"
echo fresh > "$R/data/local/tmp/nx4-kor-new-producer.txt"
echo nested > "$R/data/local/tmp/nx4-kor/new-format.txt"
ln -s "$T/features" "$R/data/local/tmp/nx4-kor-foreign.txt"
cat > "$T/bin/cp" <<'CPEOF'
#!/bin/sh
case "$1" in */car-report-test.md) echo partial > "$2"; echo 'test read failure' >&2; exit 1 ;; esac
exec /bin/cp "$@"
CPEOF
chmod 755 "$T/bin/cp"
collect_usb
saved=$U/$(head -n 1 "$HD/public/nx4-kor-diag.txt" | cut -d' ' -f3)
check "Car Report 복사 일부 실패 시 나머지 자료와 오류 사유를 USB에 보존하고 앱에는 부분 완료" \
  'grep -q "^123 partial NX4/diag/" "$HD/public/nx4-kor-diag.txt" && [ -f "$saved/car-report-test.json" ] && [ ! -e "$saved/car-report-test.md" ] && grep -q "car-report-test.md 복사 실패.*test read failure" "$saved/collection-errors.txt" && grep -qx hmgapilog1 "$saved/logs/hmgapi-log.log.1"'
check "새 파일명의 진단 로그도 두 경로에서 수집하고 링크는 누락 사유에 기록" \
  'grep -qx fresh "$saved/logs/nx4-kor-new-producer.txt" && grep -qx nested "$saved/logs/new-format.txt" && [ ! -L "$saved/logs/nx4-kor-foreign.txt" ] && grep -q "nx4-kor-foreign.txt 일반 파일이 아님" "$saved/collection-errors.txt"'
check "전원 차단으로 남은 서비스 작업만 회수하고 완료 보고서와 사용자의 임시 폴더 보존" \
  '[ ! -e "$K/diag/$oldpart" ] && [ ! -e "$R/data/nx4-kor/diag-jobs/999999-77" ] && grep -qx keep "$K/diag/20000101-000000/info.txt" && grep -qx keep "$K/diag/.user.partial/info.txt"'
rm "$T/bin/cp" "$R/data/local/tmp/nx4-kor-foreign.txt"
# Start with an ordinary blank stick; simulate a full USB after the first write.
U_OLD=$U
U=$T/blank-stick
mkdir "$U"
# 저장은 항목마다 cp -R <항목> .<시각>-<id>.partial/<항목>(2026-12-03 진행 화면)
cat > "$T/bin/cp" <<'CPEOF'
#!/bin/sh
case "$3" in .*.partial/*) echo partial > "${3%/*}/incomplete"; exit 1 ;; esac
exec /bin/cp "$@"
CPEOF
chmod 755 "$T/bin/cp"
collect_usb
check "USB 쓰기 실패 시 오류를 알리고 중간 사본을 정리함" 'grep -q "^123 error 저장에 실패" "$HD/public/nx4-kor-diag.txt" && [ -z "$(ls -A "$U/NX4/diag")" ]'
rm "$T/bin/cp"
collect_usb
check "같은 USB에 다시 시도하면 설치 파일 없이 진단 완료" 'grep -q "^123 done NX4/diag/" "$HD/public/nx4-kor-diag.txt" && [ -f "$U/$(head -n 1 "$HD/public/nx4-kor-diag.txt" | cut -d " " -f3)/info.txt" ]'
# 12-03 차: 저장 도중 USB를 빼자 마운트 줄은 남은 채 cp가 "Transport endpoint is not connected"로 멈췄다. 그때처럼 logs 폴더를 복사할 때
# USB의 NX4 폴더가 보이지 않게 하고(마운트 줄은 그대로) cp가 실패하면, 관리 앱에 "USB가 빠졌습니다"를 알리고 멈춘 단계·%를 남김
rm -rf "$U/NX4/diag"/*
cat > "$T/bin/cp" <<CPEOF
#!/bin/sh
case "\$3" in .*.partial/logs) mv "$U/NX4" "$U/NX4.gone"; echo "cp: \$3: Transport endpoint is not connected" >&2; exit 1 ;; esac
exec /bin/cp "\$@"
CPEOF
chmod 755 "$T/bin/cp"
collect_usb
rm "$T/bin/cp"
pubs_rows > $T/pubrows
check "USB 저장 도중 USB가 빠지면(마운트 줄은 남고 폴더가 안 보임) \"USB가 빠졌습니다\"와 멈춘 단계 7/7·%, 기록에 멈춘 단계, 중간 사본 정리" \
  'head -n 1 "$HD/public/nx4-kor-diag.txt" | grep -q "^123 error 저장하는 도중에 USB가 빠졌습니다. USB를 다시 꽂고, 끝날 때까지 빼지 말고 다시 눌러 주세요.$" && grep -qx "step=7/7" "$HD/public/nx4-kor-diag.txt" && _ep=$(sed -n "s/^pct=//p" "$HD/public/nx4-kor-diag.txt") && [ "$_ep" -gt 75 ] && [ "$_ep" -lt 96 ] && [ "$(tail -n 1 $T/pubrows | cut -d" " -f1)" = error ] && grep -q "^진단 멈춤(단계 7/7): 저장하는 도중에 USB가 빠졌습니다" $T/diag.log && [ -z "$(ls -A "$U/NX4.gone/diag")" ]' || { cat "$HD/public/nx4-kor-diag.txt"; ls -la "$U/NX4.gone/diag"; }
mv "$U/NX4.gone" "$U/NX4"
U=$U_OLD
# A stale mount directory is not a mounted stick.
: > "$R/proc/mounts"
PATH=$T/tb:$PATH ROOT=$R NX4_USB_DIRS="$U" sh "$B/mod/svc/diag.sh" > "$T/diag.log" 2>&1
check "USB가 없으면 관리 앱에 실패를 알림" 'grep -q "^123 error USB 저장장치를 찾지 못했습니다" "$HD/public/nx4-kor-diag.txt"'
# #121: 차의 toolbox mv는 옵션을 받지 않는다("failed on '-f'"). diag.sh는 busybox 없이 맨 mv를 부르므로 옵션을 붙이지 않는다.
# 위 두 실행은 이 동작을 흉내 낸 mv($T/tb/mv)를 앞세워 돌렸다
check "diag.sh는 맨 mv에 옵션을 붙이지 않음(차의 toolbox mv는 옵션을 못 받음, #121), 흉내 낸 toolbox mv는 옵션이 있으면 실패" \
  '! grep -qE "(^|[ ;&|(])mv +-" $B/mod/svc/diag.sh && : > $T/mva && ! $T/tb/mv -f $T/mva $T/mvb 2>/dev/null && [ -f $T/mva ] && $T/tb/mv $T/mva $T/mvb && [ -f $T/mvb ]'
rm -rf $R/proc $R/sys
area_end
