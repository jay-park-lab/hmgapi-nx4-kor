#!/system/bin/sh
# 관리 앱 [무선 다시 붙이기](#122, 2026-12-04 사용자 결정. 2026-12-05 [동글 켜기]를 합침): 무선 카플레이가 멈췄거나(그림·소리가 끊김,
# 끊긴 뒤 폰이 다시 붙지 않음) 동글이 켜지지 않았을 때 차를 껐다 켜지 않고 다시 붙인다. 버튼을 눌렀을 때만 돈다(자동으로 돌지 않음, 상주 없음).
#   sh svc/reconnect.sh --now <요청 id>
# 서비스 req(bin/status.sh --take, #82)가 요청을 받아 따로(setsid) 띄운다. 줄은 ap.log에 남는다(--take가 출력을 거기로 보냄).
#   1. 다른 다시 붙이기나 동글 작업(svc/dongle.sh의 dongle.pid)이 이번 부팅에 돌고 있으면 하지 않는다(busy).
#      잠금은 reconnect.pid(svc/dongle.sh가 봄)이고, AP를 다 만진 뒤 폰만 기다리는 동안은 reconnect.cpwait로 옮긴다: 그때는 AP를 만지지
#      않으니 동글 작업(다시 꽂은 동글 켜기)을 막지 않고, 다시 붙이기끼리만 막는다(PR #145 리뷰 6).
#   2. 지금 붙어 있는 무선 카플레이 연결의 폰 쪽 주소를 적어 둔다(lib.sh cp_count peers): 멈춘 옛 연결이 남아 있어도 다시 붙은
#      것으로 치지 않게.
#   3. 무엇을 할지 누른 때 고른다(2026-12-05 사용자 결정 "내비가 누른 때 고름").
#      - 동글 켜기: Wi-Fi 칩이 없는 내비(lib.sh wifi_chip_seen)이고 묶음에 동글 드라이버가 있는데 동글 쪽이 아직 서지 않았으면
#        (우리 드라이버가 안 올라왔거나 wlan0이 안 올라왔거나 hostapd가 없음) 예전 [동글 켜기]의 일을 한다: svc/dongle.sh --now
#        (드라이버를 순정 자리에 걸기, 먼저 올라 있는 bcmdhd 내리기, AP 껐다 켜기, 1~2분). 블루투스는 건드리지 않는다(통화가 끊기지
#        않음). dongle.sh의 결과가 ok가 아니면 그 code로 끝낸다(nodongle·gone·other·noproj·noap·fail·busy). dongle.sh가 칩을 보면
#        (chip) 아래 블루투스·AP 껐다 켜기로 간다. 차의 Wi-Fi 클라이언트(wpa_supplicant, 주차 중 집 Wi-Fi)가 돌면 동글이 이미
#        라디오를 쥐고 있어 동글 켜기는 할 일이 없으므로 하지 않는다: 아래 도구가 client로 답한다(PR #145 리뷰 14. 동글 켜기로 가면
#        ApTool이 클라이언트를 두어 AP를 30초(NX4_DONGLE_AP) 기다린 뒤 noap로 끝나고 지기의 ap.boot를 지움).
#      - 블루투스·AP 껐다 켜기: 그 밖이면, 공식 무선 모드가 프로젝션 AP를 요청하지 않았을 때(lib.sh proj_asked) 하지 않고(noproj),
#        요청했으면 hooks.jar의 ReconnectTool(Android의 블루투스·Wi-Fi 서비스로): 블루투스 끄기(설정은 켠 채), 프로젝션 AP 끄기,
#        둘 다 꺼지길 기다림(10초까지), AP 켜기(15초까지), 블루투스 켜기(10초까지). 블루투스는 AP가 어떻든 다시 켠다. 처음부터 꺼져
#        있던 블루투스는 두고, 차의 Wi-Fi 클라이언트가 켜져 있으면(주차 중 집 Wi-Fi) 아무것도 하지 않는다(client). 도구는 35초 안에
#        끝난다. 도구가 AP를 만졌는데(종료 0·4·5가 아님) 켜져 있던 AP가 내려간 채면 HMG-API 지기의 이번 부팅 기록
#        (wifi/ap.boot·ap.fail)을 지워 지기가 다시 띄우게 한다(AP가 안 켜짐뿐 아니라 블루투스도 안 켜짐·알 수 없는 종료도, PR #145 리뷰 4).
#   4. AP가 섰으면 폰이 새로 붙는지 NX4_RC_WATCH번(기본 60) NX4_RC_POLL초(기본 1)마다 본다(ok·nocp).
#   5. 결과를 쓰기 바로 앞에 상태 파일을 새로 쓰고(bin/status.sh --once, #111), 결과를 ${RCRES}에(644, 관리 앱이 읽음) 쓴다:
#      id, boot, code(ok·nocp·noap·nobt·client·noproj·busy·fail, 동글 켜기면 dongle.sh의 code도), way(dongle: 동글 켜기, bt: 블루투스·AP),
#      tool(도구의 한 줄), cp(누른 뒤 붙기까지 초), 동글 켜기면 usb(vid:pid)·drv(드라이버).
# 하지 않는 것: 프로젝션 끊기, 소리 끄기, 앱 다시 띄우기, 폰에 다시 붙으라는 요청(connectPP), 차의 Wi-Fi 클라이언트 끄기,
# 통화 중인지 보기(관리 앱의 확인 창이 "통화 중이면 통화가 끊깁니다"라고 알림). 차에서 확인할 것은 docs/design.md에 있다.
. ${NX4_APP:-${HMGAPI_MOD_DIR:-/data/hmgapi/mods/nx4-kor}}/svc/env.sh
. $NX4_APP/svc/lib.sh
WATCH=${NX4_RC_WATCH:-60}
POLL=${NX4_RC_POLL:-1}
# 블루투스와 AP를 껐다 켜는 도구(hooks.jar의 io.github.jayparklab.nx4kor.hook.ReconnectTool). PC 테스트는 NX4_RCTOOL로 바꾼다
rctool() {
  if [ -n "$NX4_RCTOOL" ]; then $NX4_RCTOOL "$@"
  else CLASSPATH=$NX4_APP/hooks.jar app_process /system/bin io.github.jayparklab.nx4kor.hook.ReconnectTool "$@"; fi
}
# 동글 켜기(svc/dongle.sh --now <id>). 결과는 $W/reconnect.dg에 받는다(관리 앱은 이 스크립트의 결과만 읽음). NX4_DG_PARENT: dongle.sh가
# 이 스크립트의 reconnect.pid를 보고 busy로 답하지 않게. PC 테스트는 NX4_DGNOW로 바꾼다
dgnow() {
  if [ -n "$NX4_DGNOW" ]; then DGRES=$W/reconnect.dg NX4_DG_PARENT=$$ $NX4_DGNOW --now $RQ
  else DGRES=$W/reconnect.dg NX4_DG_PARENT=$$ sh $NX4_APP/svc/dongle.sh --now $RQ; fi
}
say() { log_ts; echo "$_LT NX4 KOR 다시 붙이기: $*"; }
# 상태 파일만 새로 쓴다(bin/status.sh --once). PC 테스트는 NX4_STATUS_CMD로 바꾼다
st_once() {
  if [ -n "$NX4_STATUS_CMD" ]; then $NX4_STATUS_CMD
  else APP=$NX4_APP sh $NX4_APP/bin/status.sh --once; fi
}
[ "$1" = --now ] || { say "쓰는 법: reconnect.sh --now <요청 id>"; exit 0; }
RQ=$2
case "$RQ" in ''|*[!0-9]*) say "요청 id가 없음: 하지 않음"; exit 0 ;; esac
TOOL=; CPS=; WAY=bt; DGV=; DGN=; HELD=
# 결과(관리 앱이 읽음). 결과를 쓰기 바로 앞에 상태 파일을 새로 쓴다: 관리 앱이 결과와 같은 때의 AP·연결 수로 표를 그리게(#111).
# 잠금은 이 스크립트가 쥔 뒤(HELD)에만 지운다(쥐기 전의 busy는 다른 것의 잠금)
rc_done() {
  [ "$1" = busy ] || st_once </dev/null >/dev/null 2>&1
  # 묶음의 끝은 :(참): 마지막 [ -n "$DGN" ]이 거짓이어도 chmod·mv로 넘어가게
  ( umask 022; { echo "id=$RQ"; echo "boot=$(boot_id)"; echo "code=$1"; echo "way=$WAY"; [ -n "$TOOL" ] && echo "tool=$TOOL"
      [ -n "$CPS" ] && echo "cp=$CPS"; [ -n "$DGN" ] && { echo "usb=${DGV:-none}"; echo "drv=$DGN"; }; :; } > $RCRES.tmp \
      && $BB chmod 644 $RCRES.tmp && $BB mv -f $RCRES.tmp $RCRES ) 2>/dev/null
  [ -n "$HELD" ] && rm -f $W/reconnect.pid $W/reconnect.cpwait $W/reconnect.dg
  exit 0
}
# 1. 한 번에 하나만(다시 붙이기끼리, 동글 작업과도): "<pid> <boot_id>". 폰을 기다리는 다른 다시 붙이기(reconnect.cpwait)도 본다
( umask 077; mkdir -p $W ) 2>/dev/null
if lock_alive $W/reconnect.pid || lock_alive $W/reconnect.cpwait; then say "다른 다시 붙이기가 도는 중(pid $LK_PID): 하지 않음"; rc_done busy; fi
if lock_alive $W/dongle.pid; then say "동글 작업이 도는 중(pid $LK_PID): 하지 않음"; rc_done busy; fi
echo "$$ $(boot_id)" > $W/reconnect.pid 2>/dev/null
HELD=1
boot_secs; S0=$_U
say "[무선 다시 붙이기] 요청 $RQ(부팅 뒤 ${_U:-?}초)"
# 2. 지금 붙어 있는 연결(폰 쪽 주소:포트). 낱말 사이 빈칸 하나로
P0=$(echo $(cp_count peers))
A0=no; ap_on && A0=yes
say "누르기 전: 카플레이 연결 $(set -- $P0; echo $#)개, hostapd $([ $A0 = yes ] && echo 돎 || echo 없음)"
# 3-1. 동글 켜기: 칩이 없고 묶음에 동글 드라이버가 있는데 동글 쪽이 서지 않았으면(셸의 test와 파일 읽기 몇 개, 칩 확인은 ls 하나).
# 차의 Wi-Fi 클라이언트가 돌면 하지 않는다(리뷰 14, 그때만 ps 한 번)
DGGO=no
if ! wifi_chip_seen && [ -r "$DONGLE_IDS" ] && ! { ours_loaded && wlan_up && [ $A0 = yes ]; }; then
  if running wpa_supplicant; then say "차의 Wi-Fi 클라이언트(wpa_supplicant)가 돎: 동글 켜기 없이 블루투스·AP 쪽으로"
  else DGGO=yes; fi
fi
if [ $DGGO = yes ]; then
  WAY=dongle
  say "동글 쪽이 서지 않음(우리 드라이버 $(ours_loaded && echo 올라옴 || echo 안 올라옴), $WIF $(wlan_up && echo 올라옴 || echo 안 올라옴), hostapd $([ $A0 = yes ] && echo 돎 || echo 없음)): 동글을 켬(블루투스는 둠)"
  rm -f $W/reconnect.dg
  dgnow
  DGC=
  if [ -r $W/reconnect.dg ]; then
    while IFS== read -r _k _v; do
      case $_k in code) DGC=$_v ;; usb) DGV=$_v ;; drv) DGN=$_v ;; esac
    done < $W/reconnect.dg
  fi
  case "$DGC" in
    ok|restarted)
      # 동글 켜기가 끝났다(AP가 섬): 폰만 기다리는 잠금으로 옮긴다(아래 블루투스·AP와 같음)
      $BB mv -f $W/reconnect.pid $W/reconnect.cpwait 2>/dev/null
      say "동글 ${DGV:-?}(${DGN:-?})로 AP가 섬" ;;
    chip) WAY=bt; DGV=; DGN=; say "Wi-Fi 칩이 보임: 블루투스·AP를 껐다 켬" ;;
    '') say "동글 켜기의 결과가 없음"; rc_done fail ;;
    *) say "동글을 켜지 못함($DGC): 끝냄"; rc_done "$DGC" ;;
  esac
fi
# 3-2. 블루투스와 AP 껐다 켜기(동글 켜기를 하지 않았거나 칩이 보였을 때)
if [ $WAY = bt ]; then
  proj_asked $WM_ID || { say "공식 무선 모드가 프로젝션 AP를 요청하지 않음: 하지 않음"; rc_done noproj; }
  _o=$(rctool reconnect 2>&1); _r=$?
  # 도구가 끝났다: 이제 AP를 만지지 않으니 동글 작업이 보는 잠금을 놓고, 다시 붙이기끼리만 막는 reconnect.cpwait로 옮긴다(리뷰 6).
  # 결과 줄보다 먼저 옮긴다(그 줄이 남으면 옮겨져 있음)
  $BB mv -f $W/reconnect.pid $W/reconnect.cpwait 2>/dev/null
  TOOL=$(echo "$_o" | $BB tr '\n' ' ' | $BB sed 's/ *$//')
  say "블루투스·AP 껐다 켜기: ${TOOL:-출력 없음}(종료 코드 $_r)"
  case $_r in
    0|4|5) ;;
    *)
      # 도구가 AP를 만졌는데(AP가 안 켜짐 1, 블루투스가 안 켜짐 3, VM이 죽는 등 알 수 없는 종료) 켜져 있던 AP가 내려간 채: 지기는 이번
      # 부팅에 띄웠다고 적어 두어 다시 보지 않는다. 기록을 지워 지기가 다시 띄우게 한다(지기는 10초마다 봄, svc/dongle.sh와 같음, 리뷰 4).
      # 0은 AP가 켜짐, 4(차의 Wi-Fi 클라이언트)·5(서비스 없음, AP를 만지기 전에 던짐)는 AP를 만지지 않음
      if [ $A0 = yes ] && ! ap_on; then
        rm -f $HMGWIFI/ap.boot $HMGWIFI/ap.fail
        say "AP가 다시 켜지지 않아 HMG-API 지기의 이번 부팅 기록(ap.boot)을 지움: 지기가 다시 띄움"
      fi ;;
  esac
  case $_r in
    0) ;;
    1) rc_done noap ;;
    3) rc_done nobt ;;
    4) rc_done client ;;
    *) rc_done fail ;;
  esac
fi
# 4. 폰이 새로 붙는지 본다(누르기 전에 붙어 있던 연결은 세지 않음). 볼 때마다 /proc/net을 awk 한 번으로 읽는다(lib.sh cp_scan).
#    인터페이스와 그 IPv4 주소(lib.sh cp_prep: 인터페이스마다 ifconfig)는 루프 앞에서 한 번, 그 뒤로는 10번마다 다시 구한다. IPv4 주소가
#    아직 없으면(AP가 막 켜져 주소가 늦게 붙음) 볼 때마다 구한다(PR #145 리뷰 8)
new_cp() {
  for _p in $(cp_scan peers); do
    case " $P0 " in *" $_p "*) ;; *) return 0 ;; esac
  done
  return 1
}
_i=0
cp_prep
while ! new_cp; do
  _i=$((_i+1))
  if [ $_i -gt "$WATCH" ]; then say "폰이 다시 붙지 않음(${WATCH}번 봄)"; rc_done nocp; fi
  sleep $POLL
  if [ -z "$CP_V4" ] || [ $((_i % 10)) = 0 ]; then cp_prep; fi
done
boot_secs
# 부팅 뒤 초(boot_secs는 숫자가 아니면 빈 값)를 못 읽었으면 ?
CPS='?'; [ -n "$S0" ] && [ -n "$_U" ] && CPS=$((_U - S0))
say "무선 카플레이가 다시 붙음(누른 뒤 ${CPS}초)"
rc_done ok
