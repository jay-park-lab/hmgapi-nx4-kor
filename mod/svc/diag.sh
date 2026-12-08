#!/system/bin/sh
# Explicit manager-app request. The app supplies only an opaque numeric ID.
umask 077
ROOT=${ROOT:-}
HMGDATA=${HMGDATA:-$ROOT/data/hmgapi}
HMGAPID=${HMGAPID:-$ROOT/system/bin/hmgapid}
NX4_ROOT=${NX4_ROOT:-$ROOT/data/nx4-kor}
BOOT_ID=${BOOT_ID:-/proc/sys/kernel/random/boot_id}
UPTIME=${UPTIME:-/proc/uptime}
MOD=nx4-kor
WMOD=wireless-carplay-aa
INST=$HMGDATA/mods/$MOD
result=$HMGDATA/public/nx4-kor-diag.txt
request=$ROOT/data/data/io.github.jayparklab.nx4kor/files/diag.req
read -r id < "$request" || exit 1
case "$id" in ''|*[!0-9]*) exit 1 ;; esac

# 결과 파일(관리 앱 DiagActivity·StatusActivity가 1초마다 읽음, Report.diagParse). 첫 줄은 "<id> running|done|partial|error <글>"
# (done·partial의 글은 저장한 폴더 NX4/diag/<시각>). 2026-12-03부터 그 아래에 진행을 적는다(관리 앱이 설치 진행 화면처럼 단계·막대·%·
# 걸린 시간을 그리게, 2026-12-03 사용자 결정):
#   pct=<0~100>  step=<단계>/<STEPS>  took=<시작부터 이 줄을 쓸 때까지 초, 부팅 뒤 초로 잼. 못 읽으면 줄 없음>
# 단계(stage)와 그 시작 %는 아래 본문에 있다. 단계마다 시작을 서비스 기록(diag.log)에 부팅 뒤 초와 함께 남겨, 차의 진단 기록으로
# 단계별 걸린 시간을 보고 % 나눔을 고칠 수 있게 한다
STEPS=8
step=0; pct=0
# 부팅 뒤 초(UPTIME 파일의 정수 부분, svc/lib.sh boot_secs와 같음). 시계가 바뀌어도 걸린 시간이 틀리지 않게 시각 대신 쓴다. 못 읽으면 빈 값
upsec() {
  _u=; { read -r _u _ux < "$UPTIME"; } 2>/dev/null
  _u=${_u%%.*}
  case "$_u" in ''|*[!0-9]*) echo ;; *) echo "$_u" ;; esac
}
up0=$(upsec)
publish() {
  _tk=
  if [ -n "$up0" ]; then _un=$(upsec); [ -z "$_un" ] || _tk=$((_un - up0)); fi
  # The car's toolbox mv takes no options (an option there prints "failed on '-f'" and moves nothing): plain mv replaces the file
  { echo "$id $*"; echo "pct=$pct"; echo "step=$step/$STEPS"; [ -z "$_tk" ] || echo "took=$_tk"; } > "$result.$$" &&
    chmod 644 "$result.$$" && mv "$result.$$" "$result"
}
fail() { log "진단 멈춤(단계 $step/$STEPS): $1"; publish "error $1"; exit 1; }
log() { echo "$1"; }
# 단계 시작: $1 단계 번호, $2 그 단계의 시작 %, $3 관리 앱에 보일 문구("단계 N/M · 문구")
stage() {
  step=$1; pct=$2
  publish "running $3" || return 1
  log "진단 단계 $step/$STEPS($pct%): $3 (부팅 뒤 $(upsec)초)"
}
modkey() {
  _v=
  [ -f "$1" ] || return 0
  while IFS= read -r _l; do
    case "$_l" in
      *"\"$2\""*) _v=${_l#*\"$2\"}; _v=${_v#*\"}; _v=${_v%%\"*}; break ;;
    esac
  done < "$1"
  echo "$_v"
}
modver() { modkey "$1" version; }

hmgver() {
  _v=
  [ -f $HMGDATA/installed.txt ] || return 0
  while read -r _k _x _r; do
    [ "$_k" = version ] && { _v=$_x; break; }
  done < $HMGDATA/installed.txt
  echo "$_v"
}

kmsg() { if [ -n "$NX4_DMESG" ]; then cat "$NX4_DMESG"; elif [ -z "$ROOT" ]; then dmesg; fi; }
# 안드로이드 로그(main·system 버퍼)를 한 번 읽는다(#90). 테스트는 NX4_LOGCAT 파일로 준다
lcat() { if [ -n "$NX4_LOGCAT" ]; then cat "$NX4_LOGCAT"; elif [ -z "$ROOT" ]; then logcat -b main -b system -d -v threadtime; fi; }
lcat_size() { [ -n "$NX4_LOGCAT" ] || [ -n "$ROOT" ] || logcat -b main -b system -g; }

diag_bb() {
  for b in "$ROOT/system/bin/busybox" "$INST/bin/busybox"; do
    [ -x "$b" ] && "$b" true >/dev/null 2>&1 && { echo "$b"; return 0; }
  done
  [ -f "$PAY/bin/busybox" ] && read -r expected < "$INST/bin/diag-busybox.sha256" || return 1
  # Verify the private copy that will run. The stick supplies neither the digest nor the verifier.
  b=$work/busybox
  if cp "$PAY/bin/busybox" "$b" && chmod 700 "$b" &&
      { sum=$(sha256sum < "$b" 2>/dev/null) || sum=$(diag_file sha256 "$b"); } &&
      [ "${#expected}" = 64 ] && [ "${sum%% *}" = "$expected" ] && "$b" true >/dev/null 2>&1; then
    echo "$b"
    return 0
  fi
  rm -f "$b"
  return 1
}
diag_file() { CLASSPATH="$INST/hooks.jar" app_process /system/bin io.github.jayparklab.nx4kor.hook.DiagFile "$@"; }
# 진단 기록의 동글 준비 정보(#48 1단계). 읽기만 한다. $1 폴더, $2 busybox(없으면 빈 값: md5·압축 풀기·문자열은 빠짐)
#   kernel.txt          커널 판(osrelease, /proc/version), 모듈 적재 조건(modules_disabled, sig_enforce), cfg80211,
#                       USB 포트 전원 매개변수(vbus*), boot_id(시동 끄고 켜기가 새 부팅인지 견줌), Wi-Fi 속성
#   modules.txt         /proc/modules(지금 올라온 모듈)
#   config.gz, config.txt, config-sum.txt  차 커널 설정(/proc/config.gz)과 그 md5·sha256. 드라이버 빌드의 커널 설정과
#                       같은지 PC에서 견준다(sh drivers/config-sum.sh config.txt)
#   system-wifi-ls.txt, system-wifi-md5.txt, ko-vermagic.txt  /system/wifi(순정 bcmdhd.ko 등)와 순정 모듈의 vermagic
#   wifi-strings.txt    순정 HAL(libhardware_legacy.so)·hostapd·wpa_supplicant·netd의 드라이버 관련 문자열(모듈 이름,
#                       insmod 인자, nl80211 등). 동글 드라이버를 HAL이 올리는 bcmdhd 자리에 맞추는 데 쓴다
#   usb.txt, usb-ls.txt, usb-drivers.txt  USB 장치(ID·속도·전력·종류·제품 이름, 일련번호는 넣지 않음), 버스·컨트롤러 경로,
#                       드라이버에 붙은 인터페이스
#   net-ls.txt          네트워크 장치 이름과 경로(MAC은 넣지 않음)
#   dmesg-usb-wifi.txt  커널 로그 중 USB·Wi-Fi 줄(SerialNumber 줄과 MAC이 든 줄은 뺌)
#   mount.txt           두 동글 드라이버 중 하나를 순정 bcmdhd.ko 자리에 bind mount하는 안(#80)을 차에서 가르는 값. SELinux 모드,
#                       init·진단 서비스·system_server(Wi-Fi HAL이 insmod하는 곳)·이름에 hmgapi가 든 프로세스 모두(데몬 표시)의
#                       ppid·시작 시각(부팅 뒤 초)·mount 이름공간·SELinux 도메인, init과 이름공간이 다른 프로세스 목록,
#                       init·진단 서비스·system_server·HMG-API 데몬의 /·/system·/data mountinfo 줄(전파 표시 shared·master),
#                       커널 기록의 avc: 줄. busybox 없이 /proc와 커널 기록만 읽는다(diag_mount)
# busybox에 gunzip·sha256sum·strings·grep이 없으면 빈 값 대신 그 까닭을 적는다(bbok)
# mount 이름공간 이름(ls -l의 링크 대상, 예: mnt:[4026531840]). readlink가 없는 툴박스에서도 되게 ls로 읽는다.
# 링크 대상을 못 읽으면 링크가 없는 것과 거절(SELinux 포함)을 가른다(PR #84 리뷰 3):
# - 차의 툴박스 ls(KitKat toolbox/ls.c)는 readlink가 실패하면 아무것도 찍지 않는다. 커널(3.18 fs/proc/namespaces.c)은 ns 링크의
#   readlink에만 ptrace 권한을 보고 lstat은 막지 않으므로, 거절이면 링크는 있는데(-L, lstat) 대상을 못 읽는다
# - 링크가 없으면 ls가 lstat 오류 문구(No such file …)를 찍는다. 그 문구를 그대로 적는다
diag_ns() {
  _nl=$(ls -l "$1" 2>&1)
  case "$_nl" in
    *' -> '*) echo "${_nl##* -> }" ;;
    *) if [ -L "$1" ]; then echo "읽지 못함(링크는 있음, 대상을 못 읽음: 거절일 수 있음)"
       elif [ -n "$_nl" ]; then echo "읽지 못함($_nl)"
       else echo "없음"; fi ;;
  esac
}
# /proc/<pid>/stat에서 ppid(4번째 칸)를 _sp에, 부팅 뒤 시작 시각(22번째 칸 starttime, 1/100초 USER_HZ)을 _st에 둔다. 못 읽으면 ?.
# 2번째 칸 (comm)에는 공백·글롭 문자가 들 수 있어 마지막 ") " 뒤(3번째 칸 state부터)만 나눈다(PR #84 리뷰 4).
# 순정 bcmdhd가 부팅 약 9.7초에 올라가므로(#80), 부팅 서비스를 띄우는 HMG-API 데몬이 그보다 늦는지 본다
diag_stat() {
  _sp=?; _st=?
  _sl=; read -r _sl 2>/dev/null < "$1/stat" || return 0
  case "$_sl" in *") "*) _sl=${_sl##*") "} ;; *) return 0 ;; esac
  set -- $_sl
  [ $# -ge 20 ] || return 0
  case "$2" in ''|*[!0-9]*) ;; *) _sp=$2 ;; esac
  shift 19
  case "$1" in ''|*[!0-9]*) ;; *) _st="$(($1 / 100)).$(($1 / 10 % 10))s" ;; esac
  return 0
}
# 프로세스 한 줄: 이름(comm), ppid, 시작 시각, mount 이름공간, SELinux 도메인(attr/current, 못 읽으면 ?). $1 꼬리표, $2 pid(self 포함).
# HMG-API 데몬(comm hmgapid이고 ppid 1)에는 "데몬"을 붙인다
diag_proc() {
  _pc=; read -r _pc 2>/dev/null < $ROOT/proc/$2/comm
  diag_stat $ROOT/proc/$2
  _pa=; read -r _pa 2>/dev/null < $ROOT/proc/$2/attr/current
  _pk=; [ "$_pc" = hmgapid ] && [ "$_sp" = 1 ] && _pk=" 데몬"
  echo "proc $1: pid=$2 comm=${_pc:-?} ppid=$_sp start=$_st ns=$(diag_ns $ROOT/proc/$2/ns/mnt) se=${_pa:-?}$_pk"
}
# mountinfo에서 마운트 지점이 /·/system·/data인 줄
diag_mi() {
  [ -f "$1" ] || { echo "(mountinfo 없음)"; return 0; }
  while read -r _m1 _m2 _m3 _m4 _m5 _mr; do
    case "$_m5" in /|/system|/data) echo "$_m1 $_m2 $_m3 $_m4 $_m5 $_mr" ;; esac
  done < "$1"
}
# #80 차 확인 값(mount.txt). 프로세스는 /proc/<pid>/comm(이름)으로 찾는다(명령줄은 NUL 처리가 셸마다 달라 보지 않음).
# - init·진단 서비스·system_server 한 줄씩, 이름에 hmgapi가 든 프로세스는 모두 한 줄씩 적는다(PR #84 리뷰 1). /proc 글롭은 사전 순이고
#   차에는 데몬(comm hmgapid, ppid 1) 말고도 그 요청 worker·클라이언트(hmgapid), 차량 서비스(hmgapi.vehicle)가 있어 하나만
#   고르면 데몬이 아닌 것을 고를 수 있다. 부팅 서비스(start boot)는 데몬이 띄우므로 데몬의 시작 시각이 그 시각에 가장 가깝다
# - init과 mount 이름공간이 다른 프로세스를 모두 적는다(앱마다 이름공간을 나누는지. 순정 bcmdhd를 system_server가 아닌 곳이
#   올렸을 수도 있어서, PR #84 리뷰 2). 앞 ${DIAG_NS_MAX:-100}줄만
# - 커널 기록의 avc: 줄(SELinux 거절·허용 기록, 도메인마다 enforcing이 다를 수 있음). 앞 ${DIAG_AVC_MAX:-50}줄만, MAC·일련번호
#   꼴이 든 줄은 뺀다(dmesg-usb-wifi.txt와 같은 규칙)
diag_mount() {
  _ss=; _dm=; _hgs=
  for _pd in $ROOT/proc/[0-9]*; do
    [ -f $_pd/comm ] || continue
    read -r _cm 2>/dev/null < $_pd/comm || continue
    case "$_cm" in
      system_server) [ -n "$_ss" ] || _ss=${_pd##*/} ;;
      *hmgapi*) _hgs="$_hgs ${_pd##*/}" ;;
    esac
  done
  _ins=$(diag_ns $ROOT/proc/1/ns/mnt)
  _h='[0-9a-fA-F][0-9a-fA-F]'
  {
    _se=$(getenforce 2>/dev/null) || _se=
    echo "selinux_getenforce: ${_se:-없음}"
    if [ -f $ROOT/sys/fs/selinux/enforce ]; then echo "selinux_enforce: $(cat $ROOT/sys/fs/selinux/enforce 2>/dev/null)"; else echo "selinux_enforce: 없음"; fi
    diag_proc init 1
    diag_proc self self
    if [ -n "$_ss" ]; then diag_proc system_server $_ss; else echo "proc system_server: 프로세스 없음"; fi
    if [ -z "$_hgs" ]; then echo "proc hmgapi: 프로세스 없음"; fi
    for _p in $_hgs; do
      diag_proc hmgapi $_p
      [ -z "$_dm" ] && [ "$_pc" = hmgapid ] && [ "$_sp" = 1 ] && _dm=$_p
    done
    echo "== mount 이름공간이 init($_ins)과 다른 프로세스"
    _n=0
    for _pd in $ROOT/proc/[0-9]*; do
      [ -f $_pd/comm ] || continue
      _pn=$(diag_ns $_pd/ns/mnt)
      [ "$_pn" = "$_ins" ] && continue
      _n=$((_n + 1))
      [ $_n -le ${DIAG_NS_MAX:-100} ] || continue
      _cm=; read -r _cm 2>/dev/null < $_pd/comm
      echo "pid=${_pd##*/} comm=${_cm:-?} ns=$_pn"
    done
    [ $_n -le ${DIAG_NS_MAX:-100} ] || echo "(… $((_n - ${DIAG_NS_MAX:-100}))개 더)"
    echo "== mountinfo init(1)"; diag_mi $ROOT/proc/1/mountinfo
    echo "== mountinfo self"; diag_mi $ROOT/proc/self/mountinfo
    if [ -n "$_ss" ]; then echo "== mountinfo system_server($_ss)"; diag_mi $ROOT/proc/$_ss/mountinfo; fi
    if [ -n "$_dm" ]; then echo "== mountinfo hmgapid 데몬($_dm)"; diag_mi $ROOT/proc/$_dm/mountinfo; else echo "== mountinfo hmgapid 데몬: 없음(comm hmgapid이고 ppid 1인 프로세스 없음)"; fi
    echo "== avc(커널 기록, 앞 ${DIAG_AVC_MAX:-50}줄)"
    kmsg 2>/dev/null | {
      _n=0
      while IFS= read -r _l; do
        case "$_l" in
          *SerialNumber*|*[Mm][Aa][Cc]=*|*$_h:$_h:$_h:$_h:$_h:$_h*|*$_h-$_h-$_h-$_h-$_h-$_h*|*$_h$_h$_h$_h$_h$_h*) ;;
          *avc:*) _n=$((_n + 1)); [ $_n -le ${DIAG_AVC_MAX:-50} ] && echo "$_l" ;;
        esac
      done
      [ $_n -le ${DIAG_AVC_MAX:-50} ] || echo "(… $((_n - ${DIAG_AVC_MAX:-50}))줄 더)"
      [ $_n -gt 0 ] || echo "(avc 줄 없음)"
    }
  } > "$1" 2>&1
}
diag_dongle() {
  _o=$1; _b=$2
  mkdir -p $_o || { log "진단 기록: 동글 준비 정보 폴더를 만들지 못함"; return 0; }
  {
    echo "osrelease: $(cat $ROOT/proc/sys/kernel/osrelease 2>/dev/null)"
    echo "version: $(cat $ROOT/proc/version 2>/dev/null)"
    echo "modules_disabled: $(cat $ROOT/proc/sys/kernel/modules_disabled 2>/dev/null)"
    echo "sig_enforce: $(cat $ROOT/sys/module/module/parameters/sig_enforce 2>/dev/null)"
    if [ -e $ROOT/sys/module/cfg80211 ]; then echo "cfg80211: yes"; else echo "cfg80211: no"; fi
    for _v in $ROOT/sys/module/*/parameters/vbus*; do
      [ -f "$_v" ] && echo "${_v#$ROOT/sys/module/}: $(cat $_v 2>/dev/null)"
    done
    echo "boot_id: $(cat $BOOT_ID 2>/dev/null)"
    for _p in wifi.interface wlan.driver.status ro.board.platform; do echo "$_p: $(getprop $_p 2>/dev/null)"; done
  } > $_o/kernel.txt 2>&1
  cat $ROOT/proc/modules > $_o/modules.txt 2>&1
  # 커널 설정: /proc 파일은 cp가 크기 0으로 볼 수 있어 cat으로 옮긴다. 이미 모은 것(svc/stock-md5.txt)과 md5가 같으면 사본을 지우고
  # md5와 그렇다는 것만 적는다(stock/list.txt에도, 2026-12-08)
  _cm=
  if [ -f $ROOT/proc/config.gz ]; then
    cat $ROOT/proc/config.gz > $_o/config.gz 2>/dev/null
    [ -z "$_b" ] || _cm=$(dsum $_b md5sum $_o/config.gz)
  fi
  if [ -n "$_cm" ] && stock_known "$_cm"; then
    rm -f $_o/config.gz
    stock_note "$_cm" 있음 /proc/config.gz
    {
      echo "busybox: $_b"
      echo "config.gz md5: $_cm"
      echo "config.gz: 이미 모은 것과 같아 복사하지 않음(svc/stock-md5.txt)"
    } > $_o/config-sum.txt 2>&1
  elif [ -f $ROOT/proc/config.gz ]; then
    stock_note "$_cm" 모음 /proc/config.gz
    if [ -n "$_b" ]; then
      _gz=1
      $_b gunzip -c $_o/config.gz > $_o/config.txt 2>/dev/null || { rm -f $_o/config.txt; _gz=; }
      {
        echo "busybox: $_b"
        echo "config.gz md5: $_cm"
        if [ -z "$_gz" ]; then
          echo "config.txt: busybox로 풀지 못함(gunzip이 없거나 실패, config.gz는 PC에서 풂)"
        else
          echo "config.txt md5: $(dsum $_b md5sum $_o/config.txt)"
          if bbok $_b sha256sum; then
            echo "config.txt sha256: $(dsum $_b sha256sum $_o/config.txt)"
          else
            echo "config.txt sha256: busybox에 sha256sum이 없음(PC에서 셈)"
          fi
        fi
      } > $_o/config-sum.txt 2>&1
    else
      echo "md5를 셀 busybox가 없음: config.gz만 복사" > $_o/config-sum.txt
    fi
  else
    echo "/proc/config.gz 없음(커널이 설정을 내보내지 않음)" > $_o/config-sum.txt
    log "진단 기록: /proc/config.gz가 없음(동글 드라이버 빌드에 쓸 커널 설정을 못 모음)"
  fi
  ls -l $ROOT/system/wifi > $_o/system-wifi-ls.txt 2>&1
  if [ -n "$_b" ]; then
    for _f in $ROOT/system/wifi/*; do
      [ -f "$_f" ] && echo "$(dsum $_b md5sum $_f)  ${_f#$ROOT}"
    done > $_o/system-wifi-md5.txt 2>&1
  fi
  # vermagic·문자열은 busybox의 strings와 grep(-m, -E)이 있어야 한다. 없으면 빈 결과와 "문자열이 없음"이 구분되지 않으므로
  # 그렇다고 적는다
  if [ -z "$_b" ]; then
    echo "busybox가 없어 vermagic을 못 읽음" > $_o/ko-vermagic.txt
    echo "busybox가 없어 문자열을 못 읽음" > $_o/wifi-strings.txt
  elif ! bbok $_b strings /dev/null || ! echo a | $_b grep -m 1 -E 'a|b' >/dev/null 2>&1; then
    echo "busybox($_b)에 strings나 grep -m·-E가 없어 vermagic을 못 읽음" > $_o/ko-vermagic.txt
    echo "busybox($_b)에 strings나 grep -m·-E가 없어 문자열을 못 읽음" > $_o/wifi-strings.txt
    log "진단 기록: busybox($_b)에 strings·grep이 없어 동글 준비 정보의 vermagic·문자열은 빠짐"
  else
    for _f in $ROOT/system/wifi/*.ko $ROOT/system/lib/modules/*.ko; do
      [ -f "$_f" ] && echo "${_f#$ROOT}: $($_b strings $_f 2>/dev/null | $_b grep -m 1 '^vermagic=')"
    done > $_o/ko-vermagic.txt 2>&1
    for _f in $ROOT/system/lib/libhardware_legacy.so $ROOT/system/bin/hostapd $ROOT/system/bin/wpa_supplicant $ROOT/system/bin/netd; do
      [ -f "$_f" ] || continue
      echo "== ${_f#$ROOT}"
      # module_info·module_version·/proc/modules: HAL이 올린 모듈을 무엇으로 확인하는지(바꾼 .ko를 거절하는지, #80)
      $_b strings $_f 2>/dev/null | $_b grep -E 'bcmdhd|\.ko|iface_name|firmware_path|nvram_path|/system/wifi|nl80211|wlan0|add_ie|wifi\.interface|wlan\.driver|DRIVER_|insmod|rmmod|init_module|module_info|module_version|/proc/modules'
    done > $_o/wifi-strings.txt 2>&1
  fi
  [ -n "$_b" ] || echo "busybox가 없어 md5·vermagic·문자열은 빠짐(이름·크기는 system-wifi-ls.txt)" > $_o/system-wifi-md5.txt
  ls -l $ROOT/sys/bus/usb/devices > $_o/usb-ls.txt 2>&1
  for _u in $ROOT/sys/bus/usb/devices/*; do
    [ -f $_u/idVendor ] || continue
    echo "${_u##*/} $(cat $_u/idVendor 2>/dev/null):$(cat $_u/idProduct 2>/dev/null) speed=$(cat $_u/speed 2>/dev/null) maxpower=$(cat $_u/bMaxPower 2>/dev/null) class=$(cat $_u/bDeviceClass 2>/dev/null) manufacturer=$(cat $_u/manufacturer 2>/dev/null) product=$(cat $_u/product 2>/dev/null)"
  done > $_o/usb.txt 2>&1
  for _r in $ROOT/sys/bus/usb/drivers/*; do
    [ -d "$_r" ] || continue
    echo "== ${_r##*/}"
    ls $_r
  done > $_o/usb-drivers.txt 2>&1
  ls -l $ROOT/sys/class/net > $_o/net-ls.txt 2>&1
  diag_mount $_o/mount.txt
  # 일련번호와 MAC이 든 줄은 뺀다(bcmdhd "Broadcom Dongle Host Driver mac=…", Realtek "rtw_macaddr_cfg MAC Address = …",
  # "hwaddr …", 그 밖에 xx:xx:xx:xx:xx:xx·xx-xx-…·구분자 없는 12자리 꼴, PR #66 리뷰 1·3). 12자리 꼴은 같은 길이의 다른
  # 16진수·숫자 줄도 빼지만, 기록을 공개 이슈에 올리므로 덜 남기는 쪽을 고른다. mksh case 패턴이라 busybox가 필요 없다
  _h='[0-9a-fA-F][0-9a-fA-F]'
  kmsg 2>/dev/null | while IFS= read -r _l; do
    case "$_l" in
      *SerialNumber*|*[Mm][Aa][Cc]=*|*[Mm][Aa][Cc]\ [Aa]ddr*|*[Mm][Aa][Cc][Aa]ddr*|*[Hh][Ww][Aa]ddr*|*$_h:$_h:$_h:$_h:$_h:$_h*|*$_h-$_h-$_h-$_h-$_h-$_h*|*$_h$_h$_h$_h$_h$_h*) ;;
      *usb*|*USB*|*ehci*|*ohci*|*dwc*|*otg*|*dhd*|*DHD*|*wlan*|*cfg80211*|*80211*|*rtw*|*RTW*|*rtl*|*8822*|*88x2*|*8851*|*firmware*) echo "$_l" ;;
      # 커널 오류(oops·WARN·panic)와 그 호출 스택: 동글 드라이버(모듈 이름 bcmdhd는 위 dhd에 이미 걸림, phl_·nx4_ 함수)나 USB 허브
      # 처리에서 난 것을 잡는다(2.2.0-beta.5의 역할 정지 진단 패치가 분리 중에 도는 것을 확인하려고, #122). 위 MAC 줄은 이미 뺐다.
      # 호출 스택 프레임 "[<c0123456>] (함수+0x../0x..) from [<..>] (함수)"는 함수 이름에 낱말이 없어도(kthread, ret_from_fork)
      # 스택이 끊기지 않게 통째로 남긴다(PR #123 리뷰 2). case 패턴이라 <>는 따옴표로 묶는다
      *Unable\ to\ handle*|*Internal\ error*|*Oops*|*BUG:*|*WARNING:*|*Kernel\ panic*|*PC\ is\ at*|*LR\ is\ at*|*Backtrace*|*Call\ [Tt]race*|*Modules\ linked\ in*|*phl_*|*nx4_*|*role-stop*|*khubd*|*hub_*|*'[<'*'>]'*) echo "$_l" ;;
    esac
  done > $_o/dmesg-usb-wifi.txt
  log "진단 기록: 동글 준비 정보를 모음(dongle/)"
}
# 진단 기록의 iAP2 파일(#90, 2026-11-27): 아이폰은 차가 CarPlay 연결 정보(iAP2 identification)에서 차선 안내를 받는다고
# 알려야 차선 안내를 보내는 것으로 보인다. 그 정보를 만드는 순정 파일을 PC에서 읽는다. 읽기만 한다. $1 폴더.
# 파일 사본은 2026-12-08부터 순정 파일 폴더(stock/<차의 경로>)에 두고, 이미 모은 것(svc/stock-md5.txt)은 복사하지 않는다(stock_take)
#   (stock/) lib…iap2….so, *iap2*.apk·.odex  /system/lib의 .so와 /system/app의 apk·odex 중 이름에 iap2가 든 것(대소문자 가리지
#                       않음). 네이티브 직렬화기(libiap2session.so: 공식 모드의 carplay-identification-fc7 패치가 고치려다 이 차에서
#                       실패함)와 Java 쪽 연결 정보 메시지(Iap2ServerApp.odex의 com.tcc.iap2server.Iap2InitInformationMsg,
#                       HMG-API 훅 지점 iap2.init_info. PR #95 리뷰 3). 복사하지 못하면 덜 쓴 사본을 지우고 stock/list.txt에 실패로 적음
#   files.txt           /system 아래 몇 폴더(두 단계까지)에서 이름에 iap2·carplay가 든 파일의 경로(이름만, 복사하지 않음)
#   README.txt          순정 로그(logcat-iap2.txt)이므로 공개 이슈·저장소에 올리지 말라는 안내. 폴더와 함께 다니게 둔다(PR #95 리뷰 2)
#   none.txt            이름이 맞는 파일이 하나도 없을 때
iap2_name() { case "${1##*/}" in *[Ii][Aa][Pp]2*) return 0 ;; esac; return 1; }
diag_iap2() {
  if ! mkdir -p $1; then log "진단 기록: iap2/ 폴더를 만들지 못해 iAP2 파일을 모으지 못함"; return 0; fi
  echo "순정 iAP2 로그와 iAP2 파일 목록입니다. 공개 이슈나 저장소에 올리지 마세요(#90). 진단 기록을 올릴 때는 이 iap2 폴더를 빼 주세요. 순정 iAP2 라이브러리·앱 사본은 stock 폴더에 있습니다." > $1/README.txt
  _n=0
  for _f in $ROOT/system/lib/*.so $ROOT/system/app/*.apk $ROOT/system/app/*.odex; do
    [ -f "$_f" ] || continue
    iap2_name "$_f" || continue
    _n=$((_n+1))
    stock_take "$_f"
  done
  for _dir in app priv-app framework lib bin etc vendor; do
    for _f in $ROOT/system/$_dir/* $ROOT/system/$_dir/*/*; do
      [ -e "$_f" ] || continue
      case "${_f##*/}" in *[Ii][Aa][Pp]2*|*[Cc][Aa][Rr][Pp][Ll][Aa][Yy]*) echo "${_f#$ROOT}" ;; esac
    done
  done > $1/files.txt 2>/dev/null
  if [ $_n -gt 0 ]; then
    log "진단 기록: 이름에 iap2가 든 순정 라이브러리·앱 ${_n}개를 봄(새로 모은 것과 이미 모은 것은 stock/list.txt)"
  else
    echo "이름에 iap2가 든 /system/lib의 .so와 /system/app의 apk·odex가 없음" > $1/none.txt
    log "진단 기록: 이름에 iap2가 든 순정 라이브러리·앱이 없음(iap2/none.txt)"
  fi
}
# 진단 기록의 순정 iAP2 로그(#90, 2026-12-03): 2.2.0-beta.6 차에서 차선 메시지 122(LaneGuidanceInformation, 0x5204)가 DiPO
# 리스너에 한 번도 오지 않았다. 폰이 보내지 않았는지(차가 연결 정보에 차선 항목을 알리지 않음), 순정 iAP2 서버까지 왔는데
# 리스너로 넘기지 않았는지를 순정 로그로 가른다. logcat의 main·system 버퍼를 한 번 읽어(-d, 계속 읽지 않음) iAP2·길안내 줄만
# 남긴다. 이 차의 logcat은 CAN 상태 줄로 차서 몇 초분만 남을 수 있으므로(HMG-API LogKeeper), collect()가 다른 일보다 먼저
# 작업 폴더(work)에 받아 두고(lcat_take, PR #129 리뷰 3) 여기서 거른다. 버퍼 크기(-g)와 남은 첫·끝 줄의 시각(날짜·시각 두 칸)을 함께 적는다.
# logcat이 버퍼마다 찍는 머리줄(--------- beginning of …)은 세지 않는다(리뷰 2). 순정 로그라 폰 이름 같은 것이 들 수 있어 공개하지
# 않는 iap2/에 두고, 일련번호·MAC 꼴(커널 로그 dmesg-usb-wifi.txt와 같은 규칙)이 든 iAP2 줄은 내용을 빼고 시각·태그만 남기며
# 그 줄 수를 끝에 적는다. 16진 패킷 덤프도 이 규칙에 걸리므로, 차선 메시지 번호 5204가 든 줄이면 그렇다고 적는다(리뷰 4).
# 진단 버튼을 누를 때 한 번만 돌고 줄마다 셸 case 몇 개라 외부 명령을 띄우지 않는다. $1 폴더, $2 lcat_take가 받아 둔 폴더
#   logcat-iap2.txt     # 머리 줄(버퍼 크기), 맞는 줄, # 끝 줄(전체·남긴 줄·내용을 뺀 줄 수, 첫·끝 줄 시각)
lcat_take() {
  lcat > $1/logcat.txt 2>&1
  lcat_size > $1/logcat-size.txt 2>&1
}
# logcat 줄(threadtime)의 날짜·시각 두 칸을 _ts에(줄이 없으면 "없음")
lstamp() { if [ -n "$1" ]; then _tb=${1#* }; _ts="${1%% *} ${_tb%% *}"; else _ts=없음; fi; }
diag_logcat() {
  _h='[0-9a-fA-F][0-9a-fA-F]'
  {
    echo "# logcat -b main -b system -d: iAP2·길안내 줄만(일련번호·MAC 꼴이 든 줄은 시각·태그만, #90)"
    while IFS= read -r _l; do echo "# $_l"; done < $2/logcat-size.txt
    _n=0; _k=0; _x=0; _first=; _last=
    while IFS= read -r _l; do
      case "$_l" in ---------*) continue ;; esac
      _n=$((_n+1))
      case "$_l" in [0-9][0-9]-[0-9][0-9]\ [0-9]*) [ -n "$_first" ] || _first=$_l; _last=$_l ;; esac
      case "$_l" in
        *[Ii][Aa][Pp]2*|*RouteGuidance*|*LaneGuidance*|*[Ll]ane[Ii]nfo*|*[Ii]dentification*|*InitInformation*|*[Ss]tep[Oo]f[Ss]pec*|*cmd\ 0x52*) ;;
        *) continue ;;
      esac
      _k=$((_k+1))
      case "$_l" in
        *[Ss]erial*|*[Mm][Aa][Cc]=*|*[Mm][Aa][Cc]\ [Aa]ddr*|*[Mm][Aa][Cc][Aa]ddr*|*[Hh][Ww][Aa]ddr*|*$_h:$_h:$_h:$_h:$_h:$_h*|*$_h-$_h-$_h-$_h-$_h-$_h*|*$_h$_h$_h$_h$_h$_h*)
          _x=$((_x+1)); _tag=${_l%%: *}; [ "$_tag" != "$_l" ] || _tag=
          case "$_l" in *5204*|*52\ 04*) _w=", 5204가 듦" ;; *) _w= ;; esac
          echo "$_tag: (일련번호·MAC 꼴이 있어 내용을 뺌$_w)" ;;
        *) echo "$_l" ;;
      esac
    done < $2/logcat.txt
    echo "# 전체 ${_n}줄 중 ${_k}줄(그중 일련번호·MAC 꼴이라 내용을 뺀 줄 ${_x})"
    lstamp "$_first"; echo "# 첫 줄 시각: $_ts"
    lstamp "$_last"; echo "# 끝 줄 시각: $_ts"
  } > $1/logcat-iap2.txt 2>&1
  log "진단 기록: 순정 iAP2 로그를 모음(iap2/logcat-iap2.txt)"
}
# 진단 기록의 순정 차량 서비스 덤프(#126 선택지 A, 2026-12-03): 뒷좌석 벨트 경고음과 운전자 보조 경고 음량(ASSISTANCE_WARNINGVOLUME)을
# 살피려고, Tilepad 리포트와 같은 순정 서비스 4개를 dumpsys로 한 번씩 덤프한다. 그 시각의 설정·상태 값일 뿐 경고음이 울렸는지는
# 알려 주지 않는다. Tilepad(CompatReport.numericLines)처럼 "이름: 숫자"·"이름 = 숫자"(-숫자, 0x16진 포함) 꼴의 줄만 남겨 VIN 같은
# 글자 값이 공개 기록에 들지 않게 한다. 숫자로 된 식별자(IMEI 15자리, 전화번호 11자리, MAC 0x12자리 꼴)도 들지 않게 10진 10자리·16진
# 9자리 이상인 값은 빼고 그 줄 수만 적는다(PR #129 리뷰 8). 읽기만 하고 진단 버튼을 누를 때 한 번만 돌며, 줄마다 셸 case·변수 자르기라
# 외부 명령이 없다. Android 4.4 dumpsys는 서비스의 dump()가 끝날 때까지 기다리므로(시간 제한 없음) 네 덤프를 한꺼번에 뒤에서 띄우고
# DSYS_WAIT초(기본 10)만 기다린다. 그때까지 끝나지 않은 덤프는 죽이고 받은 데까지만 거른다(리뷰 9). 보통 1초 안팎, 길어야 10초.
# dumpsys를 죽여도 서비스 안에서 dump()를 돌던 바인더 스레드는 풀리지 않으므로, 끝나지 않은 서비스는 부팅 id와 함께 DSYS_STUCK에
# 적어 두고 같은 부팅의 다음 진단에서는 그 서비스만 덤프하지 않는다(누를 때마다 스레드가 하나씩 묶이지 않게, 리뷰 11). 다른 서비스와
# 나머지 진단은 그대로 모으고, 재부팅하면(부팅 id가 바뀌면) 다시 덤프한다. 부팅 id를 못 읽으면 적지도 건너뛰지도 않는다.
# 테스트는 NX4_DUMPSYS 폴더의 <서비스 이름> 파일로 주고, <서비스 이름>.sleep 파일이 있으면 그 파일을 낸 뒤 그 초만큼 멈춘다
# (받은 데까지 거르는지, 멈춘 덤프를 죽이는지 보려고). $1 파일
#   micom-dumpsys.txt   서비스마다 "== <이름>: 전체 N줄 중 숫자 줄 M"(서비스가 없거나 덤프가 비거나 시간 안에 끝나지 않거나
#                       이번 부팅에 전에 끝나지 않아 건너뛰면 그렇다고, 긴 숫자 값을 뺐으면 그 줄 수)과 그 줄들
MICOM_SVCS="com.hkmc.micom.usm com.hkmc.micom.bcm com.hkmc.micom.datc com.hkmc.micom.hev"
DSYS_WAIT=${NX4_DSYS_WAIT:-10}
# 줄마다 "<부팅 id> <서비스 이름>": 이 부팅에 덤프가 끝나지 않은 서비스. 새로 적을 때 이번 부팅 줄만 남긴다
DSYS_STUCK=$NX4_ROOT/diag-dumpsys-stuck
# 서비스 $1의 덤프를 뒤에서 띄워 $2.txt에 받는다. 덤프 프로세스 번호는 $2.pid(시간 안에 끝나지 않으면 이것을 죽임), 끝나면 종료 코드를
# $2.rc에 남긴다. 끝났는지는 rc로 본다(kill -0은 끝난 자식인 좀비에도 성공, mod/bin/status.sh의 reboot.rc와 같은 까닭). 뒤 셸은 진단의
# EXIT 트랩(작업 폴더 지우기)을 물려받지 않게 먼저 풀고, 관리 앱이 읽는 표준 출력을 붙잡지 않게 입출력을 /dev/null로 둔다
dsys_bg() {
  (
    trap - EXIT HUP INT TERM
    if [ -n "$NX4_DUMPSYS" ]; then
      ( cat "$NX4_DUMPSYS/$1" 2>/dev/null; if [ -f "$NX4_DUMPSYS/$1.sleep" ]; then exec sleep "$(cat "$NX4_DUMPSYS/$1.sleep")"; fi ) > $2.txt 2>&1 &
    elif [ -z "$ROOT" ]; then
      dumpsys "$1" > $2.txt 2>&1 &
    else
      : > $2.txt &
    fi
    echo $! > $2.pid
    wait $!
    echo $? > $2.rc
  ) < /dev/null > /dev/null 2>&1 &
}
# 받은 줄이 "이름: 숫자" 꼴이면 앞뒤 빈칸(_sp: 빈칸·탭)을 뗀 줄을 _t에 두고 참. Tilepad의 규칙과 같다: 이름은 글자로 시작하고
# 글자·숫자·_·.·[·]·빈칸만, 구분은 처음 나오는 : 또는 =, 값은 -?숫자 또는 0x16진. 대괄호 클래스 안의 :·[·]는 셸마다 다르게 읽을 수
# 있어([: 는 문자 클래스의 시작) 구분은 따로 자르고, 이름의 [·]는 따옴표로 하나씩 지운다. 꼴은 맞지만 값이 10진 10자리·16진 9자리
# 이상이면(숫자로 된 식별자일 수 있음) 2를 돌려준다
numline() {
  _t=$1
  _t=${_t#"${_t%%[!$_sp]*}"}; _t=${_t%"${_t##*[!$_sp]}"}
  case "$_t" in [A-Za-z]*) ;; *) return 1 ;; esac
  _nc=${_t%%:*}; _ne=${_t%%=*}
  if [ ${#_nc} -le ${#_ne} ]; then
    [ "$_nc" != "$_t" ] || return 1
    _nk=$_nc; _nv=${_t#*:}
  else
    _nk=$_ne; _nv=${_t#*=}
  fi
  _nv=${_nv#"${_nv%%[!$_sp]*}"}
  while :; do
    case "$_nk" in
      *'['*) _nk=${_nk%%'['*}${_nk#*'['} ;;
      *']'*) _nk=${_nk%%']'*}${_nk#*']'} ;;
      *) break ;;
    esac
  done
  case "$_nk" in *[!A-Za-z0-9_.$_sp]*) return 1 ;; esac
  case "$_nv" in
    0x*) _nd=${_nv#0x}; case "$_nd" in ''|*[!0-9A-Fa-f]*) return 1 ;; esac; [ ${#_nd} -le 8 ] || return 2 ;;
    -*) _nd=${_nv#-}; case "$_nd" in ''|*[!0-9]*) return 1 ;; esac; [ ${#_nd} -le 9 ] || return 2 ;;
    ''|*[!0-9]*) return 1 ;;
    *) [ ${#_nv} -le 9 ] || return 2 ;;
  esac
  return 0
}
diag_micom() {
  # 빈칸과 탭(소스에 탭 문자를 그대로 씀). 차의 셸에는 printf가 없어 $(printf '\t')로 만들면 탭이 빠진다(PR #129 리뷰 7)
  _sp=' 	'
  # 이번 부팅에 전에 끝나지 않은 서비스(_skip)는 띄우지 않고 끝난 것으로 둔다(리뷰 11)
  _skip=
  if [ -n "$boot" ] && [ -f $DSYS_STUCK ]; then
    while read -r _b _sv; do
      if [ "$_b" = "$boot" ] && [ -n "$_sv" ]; then _skip="$_skip $_sv"; fi
    done < $DSYS_STUCK
  fi
  _i=0
  for _s in $MICOM_SVCS; do
    _i=$((_i+1))
    case "$_skip " in
      *" $_s "*) : > $work/dsys$_i.skip; echo skip > $work/dsys$_i.rc ;;
      *) dsys_bg $_s $work/dsys$_i ;;
    esac
  done
  _w=0
  while :; do
    _left=0; _i=0
    for _s in $MICOM_SVCS; do _i=$((_i+1)); [ -s $work/dsys$_i.rc ] || _left=$((_left+1)); done
    [ $_left -gt 0 ] && [ $_w -lt $DSYS_WAIT ] || break
    sleep 1; _w=$((_w+1))
  done
  {
    echo "# dumpsys 순정 차량 서비스 4개: \"이름: 숫자\" 꼴의 줄만(Tilepad와 같은 규칙, #126). 10진 10자리·16진 9자리 이상인 값은 뺌"
    _i=0; _stuck=; _tn=0; _sn=0
    for _s in $MICOM_SVCS; do
      _i=$((_i+1)); _o=$work/dsys$_i
      _n=0; _k=0; _g=0; _nf=; _to=
      if [ -f $_o.skip ]; then
        _sn=$((_sn+1))
        echo "== $_s: 이번 부팅에서 전에 덤프가 끝나지 않아 건너뜀(서비스 쪽 dump()가 아직 묶여 있을 수 있음, 재부팅 뒤 다시 모음)"
        continue
      fi
      if [ ! -s $_o.rc ]; then
        _to=1; _p=; _tn=$((_tn+1)); _stuck="$_stuck $_s"
        { read _p < $_o.pid; } 2>/dev/null
        case "$_p" in ''|*[!0-9]*) ;; *) kill $_p 2>/dev/null ;; esac
      fi
      while IFS= read -r _l; do
        _n=$((_n+1))
        case "$_l" in *"Can't find service"*) _nf=1 ;; esac
        numline "$_l"
        case $? in
          0) _k=$((_k+1)); echo "$_t" ;;
          2) _g=$((_g+1)) ;;
        esac
      done 2>/dev/null < $_o.txt > $_o.num
      _gs=
      [ $_g = 0 ] || _gs=", 긴 숫자 값 ${_g}줄은 뺌"
      if [ -n "$_to" ]; then echo "== $_s: ${DSYS_WAIT}초 안에 끝나지 않아 기다리지 않음. 받은 ${_n}줄 중 숫자 줄 ${_k}${_gs}"; cat $_o.num 2>/dev/null
      elif [ -n "$_nf" ]; then echo "== $_s: 서비스가 없음(Can't find service)"
      elif [ $_n = 0 ]; then echo "== $_s: 덤프가 비어 있음"
      else echo "== $_s: 전체 ${_n}줄 중 숫자 줄 ${_k}${_gs}"; cat $_o.num
      fi
    done
  } > $1 2>&1
  rm -f $work/dsys*
  # 새로 끝나지 않은 서비스가 있으면 이번 부팅 줄(전에 적은 것과 새것)만으로 다시 쓴다. 지난 부팅 줄은 이때 빠진다.
  # 차의 toolbox mv는 옵션을 받지 못하므로 맨 mv로 바꾼다(#121)
  if [ -n "$_stuck" ] && [ -n "$boot" ]; then
    { for _sv in $_skip $_stuck; do echo "$boot $_sv"; done; } > $DSYS_STUCK.tmp 2>/dev/null && mv $DSYS_STUCK.tmp $DSYS_STUCK 2>/dev/null
  fi
  log "진단 기록: 순정 차량 서비스 4개의 숫자 줄을 모음(micom-dumpsys.txt)"
  [ $_tn = 0 ] || log "진단 기록: 순정 차량 서비스 덤프 ${_tn}개가 ${DSYS_WAIT}초 안에 끝나지 않아 기다리지 않음(이번 부팅의 다음 진단에서는 건너뜀, micom-dumpsys.txt)"
  [ $_sn = 0 ] || log "진단 기록: 순정 차량 서비스 ${_sn}개는 이번 부팅에서 전에 덤프가 끝나지 않아 건너뜀(micom-dumpsys.txt)"
}
# 진단 기록의 순정 파일(stock/, 2026-12-08 사용자 결정): 순정 바이너리를 차의 경로 그대로 stock/<경로>에 복사한다. 저장소의 md5 목록
# (svc/stock-md5.txt: PC의 순정 파일 모음에 이미 있는 것)에 든 파일은 복사하지 않고 list.txt에 md5와 경로만 적는다. 펌웨어가 바뀌어
# md5가 다르면 다시 모은다. 사본은 내비의 /data(작업 폴더)를 거치지 않고 USB의 임시 폴더($part, 고정한 USB 폴더 기준 상대 경로)에
# 바로 쓴다(framework 전부를 처음 모을 때 45MB쯤이라 /data에 두 번 쓰지 않게). md5를 셀 busybox가 없으면 거르지 못하므로 모두 복사하고
# md5 칸은 -로 둔다(no-md5.txt). 파일마다 md5 한 번이고, 목록과 견주는 것은 셸 case라 외부 명령이 없다
#   list.txt     줄마다 "<md5> <있음|모음|실패> <차의 경로>". 있음은 목록에 있어 복사하지 않음, 모음은 복사함(커널 설정 /proc/config.gz와
#                onebin의 featurexml.cfg는 전처럼 dongle/config.gz·featurexml-<onebin>.cfg에 둠), 실패는 복사하지 못함(덜 쓴 사본은 지움)
#   README.txt   순정 바이너리이므로 공개하지 말라는 안내
STOCK_MD5=${NX4_STOCK_MD5:-$INST/svc/stock-md5.txt}
stock_init() {
  sk_dir=$1; sk_bb=; sk_known=' '; sk_new=0; sk_old=0; sk_bad=0
  mkdir -p "$sk_dir" || { log "진단 기록: stock/ 폴더를 만들지 못함"; return 1; }
  echo "순정 내비 파일(라이브러리·앱·framework)의 사본입니다. 공개 이슈나 저장소에 올리지 마세요(#90, #126). 진단 기록을 올릴 때는 이 stock 폴더를 빼 주세요. 이미 모은 파일(svc/stock-md5.txt)은 복사하지 않고 list.txt에 md5와 경로만 적습니다." > "$sk_dir/README.txt" || return 1
  : > "$sk_dir/list.txt" || return 1
  if [ -n "$2" ] && bbok $2 md5sum; then
    sk_bb=$2
  else
    echo "md5를 셀 busybox가 없어 이미 모은 파일을 거르지 못하고 모두 복사함(md5 칸은 -)" > "$sk_dir/no-md5.txt"
    log "진단 기록: md5를 셀 busybox가 없어 순정 파일을 거르지 못하고 모두 모음(stock/no-md5.txt)"
  fi
  if [ -f "$STOCK_MD5" ]; then
    while read -r _m _r; do
      case "$_m" in ''|*[!0-9a-f]*) ;; *) [ ${#_m} != 32 ] || sk_known="$sk_known$_m " ;; esac
    done < "$STOCK_MD5"
  else
    log "진단 기록: 이미 모은 순정 파일 목록($STOCK_MD5)이 없어 모두 모음"
  fi
  return 0
}
# md5 $1이 이미 모은 순정 파일 목록에 있는가
stock_known() { case "$sk_known" in *" $1 "*) return 0 ;; esac; return 1; }
# list.txt에 한 줄: $1 md5(없으면 -), $2 있음·모음·실패, $3 차의 경로. 그 수를 센다
stock_note() {
  case "$2" in 있음) sk_old=$((sk_old+1)) ;; 모음) sk_new=$((sk_new+1)) ;; *) sk_bad=$((sk_bad+1)) ;; esac
  echo "${1:--} $2 $3" >> "$sk_dir/list.txt"
}
# 순정 파일 $1(ROOT가 붙은 경로)을 stock/<차의 경로>(또는 $2)에 복사한다. md5가 목록에 있으면 복사하지 않고 적기만 한다
stock_take() {
  _kp=${1#$ROOT}; _km=
  [ -z "$sk_bb" ] || _km=$(dsum $sk_bb md5sum "$1")
  if [ -n "$_km" ] && stock_known "$_km"; then stock_note "$_km" 있음 "$_kp"; return 0; fi
  _kd=${2:-$sk_dir$_kp}
  if mkdir -p "${_kd%/*}" && cp "$1" "$_kd" 2>/dev/null; then
    stock_note "$_km" 모음 "$_kp"
  else
    rm -f "$_kd"
    stock_note "$_km" 실패 "$_kp"
  fi
}
# 진단 기록의 순정 framework 파일과 텔레매틱스 앱(stock/, 2026-12-08 사용자 결정): /system/framework의 odex·jar 전부(PC에서 앱 odex를
# 풀 때 boot classpath로 씀. 전에는 HSCAN·계기판 리스너가 든 odex만 골랐음, #126 선택지 B)와 텔레매틱스 앱의 apk·odex(뒷좌석 버클
# 값을 읽는 com.hkmc.telematics 앱의 실제 처리를 보려고, #127)를 stock_take로 모은다. 텔레매틱스 앱은 /system/app·/system/priv-app에서
# 이름에 telematics·valet가 든 것(대소문자 가리지 않음)과, odex에 com.hkmc.telematics 패키지의 타입 이름(Lcom/hkmc/telematics/)이
# 든 것과 같은 이름의 apk다(그 패키지를 쓰기만 하는 앱도 걸림). odex마다 busybox grep 한 번(-q라 처음 찾으면 멈춤). 읽기만 하고
# 진단 버튼을 누를 때 한 번만 돈다. $1 busybox(없으면 빈 값: 텔레매틱스 앱은 이름으로만 고름)
#   framework-ls.txt, app-ls.txt  /system/framework, /system/app·/system/priv-app의 이름·크기(ls -l, 복사하지 않은 것도)
#   no-grep.txt   busybox grep이 없어 텔레매틱스 앱을 이름으로만 골랐다는 것
TM_TYPE='Lcom/hkmc/telematics/'
tm_name() { case "${1##*/}" in *[Tt][Ee][Ll][Ee][Mm][Aa][Tt][Ii][Cc][Ss]*|*[Vv][Aa][Ll][Ee][Tt]*) return 0 ;; esac; return 1; }
diag_stock() {
  ls -l $ROOT/system/framework > "$sk_dir/framework-ls.txt" 2>&1
  ls -l $ROOT/system/app $ROOT/system/priv-app > "$sk_dir/app-ls.txt" 2>&1
  _fn=0
  for _f in $ROOT/system/framework/*.odex $ROOT/system/framework/*.jar; do
    [ -f "$_f" ] || continue
    _fn=$((_fn+1))
    stock_take "$_f"
  done
  _gok=
  if [ -n "$1" ] && echo a | $1 grep -q -F a 2>/dev/null; then _gok=1; fi
  # 타입 이름이 든 odex의 이름(확장자를 뗀 경로)을 _tm에 모은다. 같은 이름의 apk도 함께 고른다
  _tm=' '
  if [ -n "$_gok" ]; then
    for _f in $ROOT/system/app/*.odex $ROOT/system/priv-app/*.odex; do
      [ -f "$_f" ] || continue
      if $1 grep -q -F "$TM_TYPE" "$_f" 2>/dev/null; then _tm="$_tm${_f%.odex} "; fi
    done
  else
    echo "busybox grep이 없어 텔레매틱스 앱을 이름(telematics·valet)으로만 고름" > "$sk_dir/no-grep.txt"
    log "진단 기록: busybox grep이 없어 텔레매틱스 앱을 이름으로만 고름(stock/no-grep.txt)"
  fi
  _tn=0
  for _f in $ROOT/system/app/*.apk $ROOT/system/app/*.odex $ROOT/system/priv-app/*.apk $ROOT/system/priv-app/*.odex; do
    [ -f "$_f" ] || continue
    # /system/app의 iAP2 앱은 diag_iap2가 이미 봄
    case "$_f" in "$ROOT"/system/app/*) ! iap2_name "$_f" || continue ;; esac
    case "$_tm" in *" ${_f%.*} "*) ;; *) tm_name "$_f" || continue ;; esac
    _tn=$((_tn+1))
    stock_take "$_f"
  done
  log "진단 기록: 순정 framework odex·jar ${_fn}개와 텔레매틱스 앱 파일 ${_tn}개를 봄"
  log "진단 기록: 순정 파일 새로 ${sk_new}개를 모으고(stock/), 이미 모은 ${sk_old}개는 목록에만 적음(stock/list.txt)"
  # 복사하지 못한 순정 파일이 있으면(USB가 꽉 차 framework 사본이 빠진 때 등) collection-errors.txt에 적어 결과를 partial로 알린다
  # (관리 앱이 완료 대신 부분 완료로 "모으지 못한 기록이 있습니다"와 노란 띠 "일부 기록만 USB에 저장했습니다…"를 보임, PR #158 리뷰 1·4)
  [ $sk_bad = 0 ] || missing "순정 파일 ${sk_bad}개를 복사하지 못함(stock/list.txt의 실패)"
}
# busybox $2(md5sum·sha256sum)로 센 값만(파일 이름 없이). 못 세면 빈 값
dsum() { _s=$($1 $2 < $3 2>/dev/null); echo "${_s%% *}"; }
# busybox $1에 애플릿 $2가 있어 도는가(입력은 /dev/null, 나머지 인자는 그대로)
bbok() { _bb1=$1; shift; $_bb1 "$@" < /dev/null > /dev/null 2>&1; }
missing() {
  echo "$*" >> "$_d/collection-errors.txt" || return 1
  log "진단 기록: $*"
}
copy_file() {
  if ! cp "$1" "$2" 2>"$work/copy-error"; then
    rm -f "$2"
    missing "${1##*/} 복사 실패 $(cat "$work/copy-error")"
  fi
}
# Each match is pinned in our private directory by link(2), which does not
# dereference a final symlink on Linux. Inspect and copy that same inode.
collect_text() (
  base=$(cd -P "$ROOT/data/local" && pwd -P) || exit 1
  dir=$base/$1
  [ -e "$dir" ] || exit 0
  cd -P "$dir" && [ "$(pwd -P)" = "$dir" ] || { missing "$1 경로를 확인할 수 없음"; exit $?; }
  for file in $2; do
    [ -e "$file" ] || [ -L "$file" ] || continue
    if [ -L "$file" ]; then missing "$1/$file 일반 파일이 아님" || exit 1; continue; fi
    pin=$work/log-source
    if ! ln "./$file" "$pin"; then missing "$1/$file 수집 중 파일 고정 실패" || exit 1; continue; fi
    if [ -L "$pin" ] || [ ! -f "$pin" ]; then
      missing "$1/$file 일반 파일이 아님" || exit 1
    else
      links=$(stat -c %h "$pin" 2>/dev/null) ||
        { [ -n "$_bb" ] && links=$("$_bb" stat -c %h "$pin" 2>/dev/null); } ||
        links=$(find "$pin" -links 2 -print 2>/dev/null) ||
        links=$(diag_file links "$pin") || links=
      if { [ "$links" = 2 ] || [ "$links" = "$pin" ]; } && [ "$file" -ef "$pin" ]; then
        dest=$_d/logs/$file
        if [ -e "$dest" ]; then
          mkdir -p "$_d/logs/$1" || exit 1
          dest=$_d/logs/$1/$file
        fi
        cp "$pin" "$dest" || { rm -f "$dest"; missing "$1/$file 복사 실패" || exit 1; }
      else
        missing "$1/$file 파일 교체 또는 하드 링크를 확인할 수 없음" || exit 1
      fi
    fi
    rm -f "$pin" || exit 1
  done
  exit 0
)
collect() {
  mkdir -p "$_d/logs" || return 1
  # 2~7단계의 시작 %는 어림값(2026-12-03). 단계마다 diag.log에 남는 부팅 뒤 초로 차에서 걸린 시간을 보고 고친다
  stage 2 2 "내비 상태를 모으고 있습니다."
  lcat_take $work
  _bb=$(diag_bb)
  {
    echo "time: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "usb_mod: $(modver $PAY/mod.json)"
    echo "installed_mod: $(modver $INST/mod.json)"
    echo "usb_wireless: $(modver $WJ)"
    echo "installed_wireless: $(modver $HMGDATA/mods/$WMOD/mod.json)"
    echo "hmgapi: $(hmgver)"
    for _p in ro.build.product ro.build.display.id ro.build.version.release ro.board.platform ro.hardware; do
      echo "$_p: $(getprop $_p 2>/dev/null)"
    done
    if [ -e $ROOT/system/bin/busybox ]; then echo "system_busybox: yes"; else echo "system_busybox: no"; fi
    echo "md5_busybox: ${_bb:-none}"
    for _s in wifi_on wifi_ap_on; do echo "$_s: $(settings get global $_s 2>/dev/null)"; done
  } > $_d/info.txt 2>&1 || return 1
  ls -lR $ROOT/system/lib > $_d/system-lib-ls.txt 2>&1
  # 순정 기능(Wi-Fi 칩 전원은 핫스팟 기능 com.hkmc.software.wifihotspot에 달림): 지금 켜진 기능, 권한 파일 목록, 기능을 지우는 featurexml.cfg
  pm list features > $_d/features.txt 2>&1
  ls -l $ROOT/system/etc/permissions > $_d/permissions-ls.txt 2>&1
  # 순정 파일(stock/)은 USB의 임시 폴더에 바로 쓴다. 그 폴더를 못 만들면 USB에 쓸 수 없는 것이라 멈춘다
  stock_init "$part/stock" "$_bb" || return 1
  # featurexml.cfg는 이미 모은 것이면 복사하지 않는다(stock/list.txt에 적음)
  for _f in $ROOT/system/onebin/*/featurexml.cfg; do
    [ -f "$_f" ] || continue
    _o=${_f%/featurexml.cfg}; _o=${_o##*/}
    stock_take "$_f" $_d/featurexml-$_o.cfg
  done
  if [ -n "$_bb" ]; then
    { $_bb find $ROOT/system/lib -type f; $_bb find $ROOT/system/lib -type l; } 2>/dev/null | $_bb sort | $_bb xargs $_bb md5sum > $_d/system-lib-md5.txt 2>&1
  else
    echo "md5를 셀 busybox가 없음(내비·설치 모드·검증된 USB 사본): 이름·크기는 system-lib-ls.txt" > $_d/system-lib-md5.txt
    log "진단 기록: md5를 셀 busybox가 없어 /system/lib는 이름·크기만 모음"
  fi
  stage 3 25 "동글 준비 정보를 모으고 있습니다."
  diag_dongle $_d/dongle "$_bb"
  stage 4 35 "순정 iAP2 파일과 로그를 모으고 있습니다."
  diag_iap2 $_d/iap2
  [ ! -d $_d/iap2 ] || diag_logcat $_d/iap2 $work
  stage 5 45 "순정 차량 서비스 값을 모으고 있습니다."
  diag_micom $_d/micom-dumpsys.txt
  stage 6 55 "순정 framework 파일과 텔레매틱스 앱을 모으고 있습니다."
  diag_stock "$_bb"
  stage 7 65 "HMG-API 상태와 기록을 모으고 있습니다."
  if [ -x $HMGAPID ] && [ -d $HMGDATA ] && $HMGAPID ping >/dev/null 2>&1; then
    $HMGAPID engine status > $_d/hmgapi-status.txt 2>&1
    $HMGAPID engine report > $_d/car-report.txt 2>&1 || missing "Car Report 생성 실패 (car-report.txt)" || return 1
    # 보고서 파일(HMG-API 폴더의 public/reports)을 같은 폴더로 복사한다
    found_report=0
    while IFS= read -r _l; do
      case "$_l" in
        "saved: "*.json)
          _r=$ROOT${_l#saved: }
          found_report=1
          _base=${_r##*/}
          copy_file "$_r" "$_d/$_base" && copy_file "${_r%.json}.md" "$_d/${_base%.json}.md" || return 1 ;;
      esac
    done < $_d/car-report.txt
    [ "$found_report" = 1 ] || missing "Car Report 저장 경로가 없음 (car-report.txt)" || return 1
  else
    missing "HMG-API가 응답하지 않아 HMG-API 상태·Car Report는 빠짐" || return 1
  fi
  for _log in "$NX4_ROOT/logs/ap.log" "$HMGDATA/install.log" "$HMGDATA/logs/hmgapi/wifi.log" \
      "$HMGDATA/logs/hmgapi/log.log" "$HMGDATA/logs/hmgapi/log.log.1"; do
    [ -f "$_log" ] || continue
    case "$_log" in
      */ap.log) _name=ap.log ;;
      */log.log.1) _name=hmgapi-log.log.1 ;;
      */log.log) _name=hmgapi-log.log ;;
      *) _name=hmgapi-${_log##*/} ;;
    esac
    copy_file "$_log" "$_d/logs/$_name" || return 1
  done
  if [ -d "$HMGDATA/logs/$MOD" ]; then
    cp -r "$HMGDATA/logs/$MOD" "$_d/logs/service" 2>"$work/copy-error" ||
      missing "서비스 기록 일부 복사 실패 $(cat "$work/copy-error")" || return 1
  fi
  [ ! -d "$ROOT/data/local" ] || {
    collect_text tmp 'nx4-kor-*.txt' && collect_text tmp/nx4-kor '*.txt' || return 1
  }
  return 0
}

# Select a mounted stick; pin its directory so unplugging cannot redirect writes
# into an empty mount point or a different stick during the report.
usb_mounted() {
  while read -r dev mount rest; do
    [ "$mount" = "$1" ] && return 0
  done < "$ROOT/proc/mounts"
  return 1
}
# 고른 USB가 아직 쓸 수 있는가: 마운트 목록에 있고 NX4/diag 폴더가 보인다. 2026-12-03 저장 도중 USB를 빼자 마운트 줄은 남은 채
# cp가 "Transport endpoint is not connected"로 멈췄다(이때 폴더도 보이지 않음)
usb_ok() { usb_mounted "$U" && [ -d "$U/NX4/diag" ]; }
# USB 저장 실패: USB가 빠졌으면 그렇다고 알린다(관리 앱에 빨간 띠)
save_fail() {
  if usb_ok; then fail "저장에 실패했습니다. USB 연결과 여유 공간을 확인한 뒤 다시 시도해 주세요."; fi
  fail "저장하는 도중에 USB가 빠졌습니다. USB를 다시 꽂고, 끝날 때까지 빼지 말고 다시 눌러 주세요."
}
# The daemon starts one diag service at a time. Keep a live job intact even
# during a restart, and never treat a published report as a staging directory.
live_job() {
  [ -d "$jobs/$1-$2" ] && kill -0 "$1" 2>/dev/null || return 1
  # A process may still be writing its boot marker.
  [ ! -s "$jobs/$1-$2/boot" ] || [ "$(cat "$jobs/$1-$2/boot")" = "$boot" ]
}
clean_jobs() {
  for old in "$jobs"/*-*; do
    [ -d "$old" ] && [ ! -L "$old" ] || continue
    key=${old##*/}; pid=${key%%-*}; rid=${key#*-}
    case "$pid" in ''|*[!0-9]*) continue ;; esac
    case "$rid" in ''|*[!0-9]*) continue ;; esac
    live_job "$pid" "$rid" || rm -rf "$old" || return 1
  done
}
clean_usb() {
  for old in .*.partial; do
    [ -d "$old" ] && [ ! -L "$old" ] && [ -f "$old/.nx4-diag-job" ] && [ ! -L "$old/.nx4-diag-job" ] || continue
    read -r tag pid rid saved < "$old/.nx4-diag-job" || continue
    [ "$tag" = nx4-diag-v1 ] && [ "$saved" = "$old" ] || continue
    case "$pid" in ''|*[!0-9]*) continue ;; esac
    case "$rid" in ''|*[!0-9]*) continue ;; esac
    stamp=${old#.}; stamp=${stamp%-$rid.partial}; stamp=${stamp%-$rid}
    case "$stamp" in *[!0-9-]*) continue ;; ????????-??????) ;; *) continue ;; esac
    case "$old" in ".$stamp-$rid.partial"|".$stamp-$rid-$rid.partial") ;; *) continue ;; esac
    live_job "$pid" "$rid" || rm -rf "./$old" || return 1
  done
}
jobs=$NX4_ROOT/diag-jobs
mkdir -p "$jobs" || fail "내비에 진단 작업 폴더를 만들지 못했습니다."
boot=$(cat "$BOOT_ID" 2>/dev/null)
clean_jobs || fail "이전 진단 작업 폴더를 정리하지 못했습니다."
stage 1 0 "USB를 확인하고 있습니다." || exit 1
U=
for d in ${NX4_USB_DIRS:-/storage/usb0 /storage/usb1 /storage/usb2 /mnt/media_rw/usb0 /mnt/media_rw/usb1 /mnt/media_rw/usb2}; do
  usb_mounted "$d" || continue
  [ -d "$d" ] && { U=$d; break; }
done
[ -n "$U" ] || fail "USB 저장장치를 찾지 못했습니다. USB를 꽂은 뒤 다시 눌러 주세요."
cd "$U" || fail "USB 저장장치를 열지 못했습니다."
usb_mounted "$U" || fail "USB가 분리됐습니다."
[ ! -L NX4 ] && [ ! -L NX4/diag ] && mkdir -p NX4/diag && cd NX4/diag || fail "USB에 NX4/diag 폴더를 만들지 못했습니다. 쓰기 권한과 여유 공간을 확인해 주세요."
clean_usb || fail "USB의 이전 진단 임시 사본을 정리하지 못했습니다."
PAY=../install/payload
WJ=../wireless/mod.json
name=$(date '+%Y%m%d-%H%M%S')
[ ! -e "$name" ] || name=$name-$id
part=.$name-$id.partial
work=$jobs/$$-$id
mkdir "$work" || fail "내비에 진단 작업 폴더를 만들지 못했습니다."
trap 'rm -rf "$work"' EXIT
echo "$boot" > "$work/boot" || fail "진단 작업 정보를 저장하지 못했습니다."
_d=$work/report
mkdir "$part" || fail "USB에 쓸 수 없습니다. 여유 공간과 쓰기 권한을 확인해 주세요."
trap 'rm -rf "$work" "./$part"' EXIT
echo "nx4-diag-v1 $$ $id $part" > "$part/.nx4-diag-job" || fail "USB에 진단 작업 정보를 저장하지 못했습니다."
trap 'fail "진단 수집이 중단됐습니다. 다시 시도해 주세요."' HUP INT TERM
collect || fail "내비에서 진단 기록을 모으지 못했습니다."
# 8단계 USB 저장(75→100%). 모은 것을 항목(파일·폴더)마다 USB의 임시 폴더로 복사하며 막대를 올리고(75→95%), sync로 다 쓴 뒤
# 이름을 바꾸고 작업 표시를 지운 다음 한 번 더 sync한다. 완료(done·partial)는 그 뒤에야 알린다: 관리 앱이 완료를 보이면
# "이제 USB를 빼도 됩니다"이므로, 완료 뒤에는 USB에 쓰는 일이 남지 않게 한다(2026-12-03 저장 도중 USB를 뺀 일)
stage 8 75 "USB에 저장하고 있습니다."
_n=0
for _e in "$_d"/* "$_d"/.[!.]*; do [ -e "$_e" ] && _n=$((_n+1)); done
_i=0
for _e in "$_d"/* "$_d"/.[!.]*; do
  [ -e "$_e" ] || continue
  usb_ok && cp -R "$_e" "$part/${_e##*/}" || save_fail
  _i=$((_i+1)); pct=$((75 + 20 * _i / _n))
  publish "running USB에 저장하고 있습니다."
done
pct=96
publish "running USB에 쓰기를 마무리하고 있습니다."
sync && usb_ok && [ ! -e "$name" ] && mv "$part" "$name" || save_fail
rm -f "$name/.nx4-diag-job"
sync && usb_ok || save_fail
pct=100
log "진단 끝: NX4/diag/$name (부팅 뒤 $(upsec)초)"
if [ -s "$_d/collection-errors.txt" ]; then
  publish "partial NX4/diag/$name"
else
  publish "done NX4/diag/$name"
fi
