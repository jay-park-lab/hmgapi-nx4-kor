#!/system/bin/sh
# NX4 KOR 상태: 관리 앱(io.github.jayparklab.nx4kor)이 읽는 상태 파일을 쓴다.
# 앱이 열릴 때 hmgapid service-start launch → svc/launch.sh가 이 스크립트를 root로 부른다.
#   (인자 없음) 상태 파일을 쓴다. 설치가 진행 중이면 끝난 뒤 한 번 더 쓰도록 --wait를 뒤에 남긴다.
#   --wait      설치가 진행 중이면 끝날 때까지(최대 15분) 기다렸다가 상태 파일을 다시 쓴다.
#   --take      관리 앱의 [지금 재부팅]·[무선 다시 붙이기]·뒷좌석 버클 테스트(#127) 요청을 한 번 받고 끝난다([무선 다시 붙이기]는 svc/reconnect.sh --now가
#               동글을 켜거나 블루투스와 무선 연결용 Wi-Fi를 껐다 켠다. 예전 [동글 켜기]는 2026-12-05 여기에 합침).
#               앱이 요청 파일을 쓴 뒤 HMG-API 서비스 "req"(svc/req.sh)로 부른다(#82. 그 전에는 화면을 연 뒤 10분 동안 1초마다
#               깨는 감시자 --watch가 받았다. 이제 버튼을 누르지 않으면 아무것도 돌지 않는다).
#   --once      상태 파일만 새로 쓴다(설치 대기를 남기지 않음). svc/reconnect.sh --now(와 그것이 부르는 svc/dongle.sh --now)가 결과 앞에 부른다(#111).
# 2.1.0의 판정은 "HMG-API + 공식 무선 모드(wireless-carplay-aa) + 이 모드" 구조를 본다: HMG-API 판, 공식 모드가 깔리고 켜졌는지와
# 그 판·훅, HMG-API 훅(map), HMG-API가 띄우는 프로젝션 AP, Wi-Fi 부품, USB Wi-Fi 동글. 상태 파일을 쓸 때는 읽기만 하고 아무것도 바꾸지 않는다.
# 상태 파일에는 이름, 버전, 예/아니요, 개수만 넣는다(SSID, 비밀번호, 휴대폰 이름, MAC, IP 없음).
export PATH=/sbin:/vendor/bin:/system/sbin:/system/bin:/system/xbin
# busybox는 svc/lib.sh가 고른다(내비의 것, 없으면 모드에 함께 넣은 것)
APP=${APP:-/data/hmgapi/mods/nx4-kor}
. $APP/svc/lib.sh
umask 077
bbx mkdir -p $W 2>/dev/null
# --wait: 설치 중에 화면을 열면 뒤에서 한 번 더 돈다. 설치가 끝날 때까지(최대 15분) 기다렸다가 아래 보통 흐름으로
# 상태 파일을 다시 쓴다. 관리 앱은 진행 막대를 보여 주다가 상태 파일이 새로 쓰이면 결과 화면으로 바뀐다.
WAITED=0
ONCE=; [ "$1" = --once ] && ONCE=1
TAKE=; [ "$1" = --take ] && TAKE=1
if [ "$1" = --wait ]; then
  _i=0
  while $BB grep -q '^state=run$' $PROG 2>/dev/null && [ $_i -lt 180 ]; do sleep 5; _i=$((_i+1)); done
  rm -f $W/wait.pid
  WAITED=1
fi

# 이 스크립트의 기록(재부팅·무선 다시 붙이기 요청 줄). 여기서는 그대로 다시 정한다(PC 테스트가 이 줄의 경로를 바꾼다)
APLOG=/data/nx4-kor/logs/ap.log
# 서비스 래퍼(svc/env.sh)가 정한 위치
[ -n "$NX4_APLOG" ] && APLOG=$NX4_APLOG
# busybox가 없으면(모드에 함께 넣은 것까지 없음) 판정을 못 한다. 앱이 "지원하지 않는 내비" 화면을 보이게 짧은 상태 파일만 쓴다.
# 이 셸에는 printf가 없어 echo만 쓴다. .tmp에 쓴 뒤 바꾼다(열려 있는 화면이 반쯤 쓴 파일을 읽지 않게).
# 요청 받기(--take)는 상태 파일을 건드리지 않고 끝난다(이 화면에는 버튼이 없다)
if ! has_bb; then
  [ -n "$TAKE" ] && exit 0
  _st=${STATUS:-/data/local/tmp/nx4-kor-status.txt}
  ( umask 022
    { echo "support=nobb"
      echo "product=$(getprop ro.build.product)"
      echo "platform=$(getprop ro.board.platform)"
      echo "pkgver=$(mod_ver)"
      echo "made=$(date '+%m-%d %H:%M')"
    } 2>/dev/null > $_st.tmp && chmod 644 $_st.tmp 2>/dev/null && mv $_st.tmp $_st 2>/dev/null )
  exit 0
fi
# 관리 앱(StatusActivity)이 읽는 key=value 파일. 앱은 root가 아니므로 누구나 읽을 수 있게(644)
# /data/local/tmp 바로 아래에 둔다. 값은 예/아니요·버전·개수뿐이다 (SSID, 비밀번호, 휴대폰 이름, MAC, IP 없음).
STATUS=${STATUS:-/data/local/tmp/nx4-kor-status.txt}
yesno() { if "$@" >/dev/null 2>&1; then echo yes; else echo no; fi; }
# 공식 무선 모드의 상태는 HMG-API 자기 파일로 본다(HMG-API hook/Mods.java, engine/Packages.java).
#   mods/<id>/mod.json 있음: 설치됨, mods/<id>/.disabled: HMG-API 앱에서 꺼 둠,
#   settings/<id>.json의 "bridge":false: 무선 카플레이(블루투스 브리지와 Wi-Fi 세션) 설정 꺼짐(공식 모드 settings.json)
# 켜 두었다는 것은 "꺼 두지 않았다"는 뜻일 뿐이다. HMG-API가 map·충돌로 건너뛴 경우는 훅 값(wm_hooks)으로 드러난다.
# bridge는 저장된 설정 값이라 적용(Apply changes) 전에는 실제 동작과 다를 수 있다.
WMDIR=${WMDIR:-$HMGDATA/mods/$WM_ID}
WMSET=${WMSET:-$HMGDATA/settings/$WM_ID.json}
wm_on_state() { if [ -f $WMDIR/mod.json ] && [ ! -f $WMDIR/.disabled ]; then echo yes; else echo no; fi; }
bridge_state() { if $BB grep -q '"bridge" *: *false' $WMSET 2>/dev/null; then echo off; else echo on; fi; }
# 이 모드의 설정(HMG-API가 /data/hmgapi/settings/<id>.json에 소유자 값만 둔다. 없으면 mod/settings.json 기본: kor_tbt 켬,
# kor_tbt_log 끔(2.1.2-beta.2부터, mod-test가 settings.json과 같은지 봄), #71). 저장된 값이다: 두 설정은 "apply": "restart"라,
# HMG-API 앱에서 바꾼 뒤 DiPO가 다시 시작하기 전에는 실제 동작과 다를 수 있다(bridge와 같음, PR #83 리뷰 5)
KSET=${KSET:-$HMGDATA/settings/$MOD_ID.json}
kor_tbt_state() { if $BB grep -q '"kor_tbt" *: *false' $KSET 2>/dev/null; then echo off; else echo on; fi; }
kor_log_state() { if $BB grep -q '"kor_tbt_log" *: *true' $KSET 2>/dev/null; then echo on; else echo off; fi; }
# HMG-API가 부팅 때마다 남기는 줄(log.log.1이 더 오래됨)에서 마지막 것으로 본다. 이번 부팅의 줄을 놓치면 지난 부팅
# 기록일 수 있다(HMG-API 로그는 logcat에서 옮겨 적는다). map-check.json은 HMG-API 업데이트로 map이 바뀌어도 ok로 남을 수 있어 로그를 본다.
#   "hook map: <상태> for …, hooks on|off"(engine/CarMap.java): HMG-API 훅이 켜졌는가와 이 차 map의 상태(none, mismatch, mapped, verified 등)
#   "mods: loaded <id> <판>" / "mods: <id> not loaded: <이유>"(hook/Mods.java): 공식 무선 모드의 훅이 켜졌는가.
#     HMG-API는 모드가 선언한 훅 지점이 그 차 map에 없거나(change·replace는 HMG-API map에 있어야 함), 같은 지점을 replace하는
#     다른 모드와 겹치면(#17) 그 모드를 통째로 건너뛴다. 이유는 HMG-API가 남긴 영문 그대로(지점·모드 이름뿐, 개인정보 없음)
#   같은 줄로 이 모드(nx4-kor)의 훅(한국 카플레이 길안내, #67)이 켜졌는가도 본다(#71).
#   부팅마다 그 부팅의 "hook map:" 줄이 "mods:" 줄보다 먼저 온다(HmgApi.zygoteInit). 훅이 꺼진 부팅은 "mods:" 줄을 남기지
#   않으므로, "hook map:" 줄에서 두 모드의 값을 비운다. 그래야 지난 부팅의 "loaded"가 남지 않는다(PR #83 리뷰 3).
# _MH·_KH: "on", "off <이유>"(200자까지) 또는 빈 값(기록 없음). _HK: "on|off <상태>" 또는 빈 값. 로그는 한 번만 읽는다.
# 두 파일(합쳐 최대 512KB)을 grep으로 먼저 걸러 awk에는 "mods: "·"hook map: " 줄만 넘긴다(#82: awk가 줄마다 식 아홉 개를 보지 않게).
# grep -E는 내비의 busybox(1.8.1)에서도 쓴다(아래 K_HMG). 파일을 둘 주면 줄 앞에 "<파일>:"이 붙지만, awk는 줄 안의 글귀(index)와
# 그 뒤만 보므로 상관없다(-h는 1.8.1에 있는지 확인하지 않아 쓰지 않음)
HMGLOG=${HMGLOG:-$HMGDATA/logs/hmgapi}
hmg_hooks_load() {
  [ "$HK_LOADED" = 1 ] && return 0
  HK_LOADED=1
  _hh=$($BB grep -E 'mods: |hook map: ' $HMGLOG/log.log.1 $HMGLOG/log.log 2>/dev/null | $BB awk -v id="$WM_ID" -v kid="$MOD_ID" '
    index($0, "mods: loaded " id " ") > 0 { s = "on"; w = "" }
    index($0, "mods: " id " not loaded") > 0 { s = "off"; w = $0; if (index(w, "not loaded: ") > 0 || index(w, "not loaded live: ") > 0) sub(/.*not loaded( live)?: */, "", w); else w = "(예외, 자세한 이유는 HMG-API 로그)" }
    index($0, "mods: loaded " kid " ") > 0 { k = "on"; kw = "" }
    index($0, "mods: " kid " not loaded") > 0 { k = "off"; kw = $0; if (index(kw, "not loaded: ") > 0 || index(kw, "not loaded live: ") > 0) sub(/.*not loaded( live)?: */, "", kw); else kw = "(예외, 자세한 이유는 HMG-API 로그)" }
    /hook map: / { s = ""; w = ""; k = ""; kw = "" }
    /hook map: .*, hooks on/ { h = "on"; i = index($0, "hook map: "); m = substr($0, i + 10); sub(/[ ,].*/, "", m) }
    /hook map: .*, hooks off/ { h = "off"; i = index($0, "hook map: "); m = substr($0, i + 10); sub(/[ ,].*/, "", m) }
    END { if (s == "off") print "MH off " substr(w, 1, 200); else print "MH " s
          if (k == "off") print "KH off " substr(kw, 1, 200); else print "KH " k
          if (h != "") print "HK " h " " m; else print "HK " }')
  _MH=; _HK=; _KH=
  while IFS= read -r _hl; do
    case "$_hl" in "MH "*) _MH=${_hl#MH } ;; "HK "*) _HK=${_hl#HK } ;; "KH "*) _KH=${_hl#KH } ;; esac
  done <<HKE
$_hh
HKE
}
# --- HMG-API 부팅 보호(boot guard) 알리기(읽기만, 값을 되돌리거나 HMG-API 파일을 쓰지 않음) ---
# 근거(HMG-API rc.6 이후 core/zygote/zygote.c. 2.1.0은 HMG-API 1.1.0-rc.8 이상만 받으므로 rc.4의 규칙은 두지 않는다):
# zygote가 시작할 때마다(hook/enable이 있고 hook/disable이 없고 훅 라이브러리가 있을 때) bump_starts가 두 횟수를 1씩 올린다.
#   hook/starts: 120초(GUARD_DELAY)를 버티지 못한 시작이 재부팅을 넘어 이어진 횟수
#   hook/boot: "<boot_id> <이번 커널 부팅 안의 횟수>". 다른 부팅의 것이면 0부터 센다. boot_id가 없으면 이 파일을 쓰지 않고
#     모든 시작을 한 부팅으로 센다(이번 부팅 횟수 = starts)
# 올리기 전 값으로 이번 부팅 횟수 ≥ MAXSTARTS(3)이거나 starts ≥ MAXBOOTS(6)이면 그 시작의 훅을 모두 끄고 커널 로그에
# "hmgapi-hook: zygote, hooks off (boot guard, starts=N, this boot M)"(올리기 전 값)을 남긴다. 켜면 "…, hooks on, start N (this boot M)"
# (올린 뒤 값)이다. 훅이 켜진 시작이 120초를 버티면 watcher가 starts를 0으로 쓰고 hook/boot를 지운다(start_watcher. 훅이 꺼진
# 시작에는 watcher가 없다). 그 밖에 되돌리는 것은 HMG-API 설치(install.sh: starts를 0으로, hook/boot 삭제)뿐이다.
# 여기서 읽는 값은 이번 zygote 시작이 올린 뒤 값이다. 그래서
#   - 이번 시작의 훅이 꺼짐: 이번 부팅 횟수 ≥ 4, 또는 이번 부팅에 센 기록이 있고(≥ 1) starts ≥ 7 (guard_files)
#   - 다음 시작의 훅이 꺼짐: 다음 시작이 재부팅(새 커널 부팅)이면 이번 부팅 횟수는 0부터라 starts만 본다. starts ≥ 6
#     (boot_id가 없으면 모든 시작이 한 부팅이라 starts ≥ 3) (G_NEXT)
ZG_MAXSTARTS=3
ZG_MAXBOOTS=6
HOOKSTARTS=${HOOKSTARTS:-/data/hmgapi/hook/starts}
# starts 값(숫자). 못 읽으면 빈 값
hook_starts() { _hs=; { read _hs < $HOOKSTARTS; } 2>/dev/null; case "$_hs" in ''|*[!0-9]*) _hs= ;; esac; echo "$_hs"; }
# zygote.c는 hook/enable이 있고 hook/disable이 없을 때만 훅을 켜고 횟수를 올린다. 둘 중 하나라도 어긋나면 횟수는
# 멈춘 옛 값이라 판정·거절에 쓰지 않는다. HOOKDIR는 starts 파일이 있는 폴더(PC 테스트는 HOOKSTARTS로 바꿈)
HOOKDIR=${HOOKDIR:-${HOOKSTARTS%/*}}
hook_armed() { [ -f $HOOKDIR/enable ] && [ ! -f $HOOKDIR/disable ]; }
HOOKBOOT=${HOOKBOOT:-$HOOKDIR/boot}
# 부팅 보호 횟수를 읽는다(모두 이번 시작이 올린 뒤 값). G_ST: starts(못 읽으면 빈 값). G_IB: 이번 부팅 횟수(hook/boot가 이번
# 부팅 것이면 그 값, 다른 부팅 것·없음·깨짐이면 0. boot_id를 못 읽으면 zygote처럼 starts). G_NEXT: starts가 이 값 이상이면
# 다음 시작(재부팅)의 훅도 꺼짐
guard_read() {
  G_ST=$(hook_starts); G_NEXT=$ZG_MAXBOOTS; G_IB=0
  _gb=$(boot_id)
  if [ -z "$_gb" ]; then G_IB=${G_ST:-0}; G_NEXT=$ZG_MAXSTARTS; return 0; fi
  _gbi=; _gbn=; { read _gbi _gbn _gbx < $HOOKBOOT; } 2>/dev/null
  if [ "$_gbi" = "$_gb" ]; then case "$_gbn" in ''|*[!0-9]*) ;; *) G_IB=$_gbn ;; esac; fi
  return 0
}
# 파일로 본 "이번 시작은 부팅 보호로 훅이 꺼짐"(guard_read 뒤에 부름. 커널 로그에 이번 zygote 줄이 없을 때 쓴다).
# hook/boot가 이번 부팅 것이 아니면(watcher·설치가 지웠거나, 이번 부팅 zygote가 세지 않음) starts는 지난 부팅까지의 값이라
# 그것만으로 꺼졌다고 보지 않는다
guard_files() {
  [ "$G_IB" -ge $((ZG_MAXSTARTS + 1)) ] && return 0
  [ "$G_IB" -ge 1 ] && [ -n "$G_ST" ] && [ "$G_ST" -ge $((ZG_MAXBOOTS + 1)) ]
}
# HMG-API 설치 판(installed.txt의 version). 설치돼 있지 않으면 빈 값
hmg_ver() { $BB awk '$1 == "version" { print $2; exit }' ${HMGINST:-$HMGDATA/installed.txt} 2>/dev/null; }
# 이번 부팅 zygote의 훅 줄(커널 로그)을 읽어 ZH(마지막 줄: on·guard·off·빈 값 = 이번 부팅 줄 없음)와 ZON(마지막 "hooks on" 줄의
# 커널 시각, 정수 초, 없으면 빈 값)에 둔다. zygote가 같은 부팅에 다시 시작하면 줄이 여럿이다(마지막 것이 지금). NX4_DMESG는 PC 시험용
zygote_info() {
  ZH=; ZON=
  set -- $({ if [ -n "$NX4_DMESG" ]; then cat $NX4_DMESG; else dmesg; fi; } 2>/dev/null | $BB grep 'hmgapi-hook: zygote,' 2>/dev/null \
    | $BB awk '{ i = index($0, "["); j = index($0, "]"); t = ""; if (i > 0 && j > i) { t = substr($0, i + 1, j - i - 1); gsub(/ /, "", t); t = int(t + 0) } }
      index($0, "hooks on") > 0 { h = "on"; on = t; next } index($0, "hooks off (boot guard") > 0 { h = "guard"; next } index($0, "hooks off") > 0 { h = "off" }
      END { print (h == "" ? "-" : h), (on == "" ? "-" : on) }')
  [ "$1" = - ] || ZH=$1
  [ "$2" = - ] || ZON=$2
  return 0
}
# 부팅 뒤 초(시계가 바뀌어도 거꾸로 가지 않는다). 읽지 못하면 빈 값
up_s() { $BB awk '{ print int($1) }' $UPTIME 2>/dev/null; }
# 프로젝션 AP를 기다리는 시간(부팅 뒤 초). HMG-API Wi-Fi 지기는 Android Wi-Fi 서비스가 뜨자마자 한 번 띄우고, 안 되면 약 1분 동안
# 자주, 그 뒤 30초마다 다시 시도한다. 이 시간 전에는 AP가 없어도(ap.fail이 있어도) "켜는 중"으로 보고, 지나면 "부품 없음"·"못 켬"을 낸다
AP_WAIT=${AP_WAIT:-300}
# 부팅 서비스 svc/dongle.sh가 꽂힌 동글을 찾는 시간(부팅 뒤 초, 그쪽 NX4_DONGLE_FIND와 같게). 데이터 포트 장치는 부팅 뒤 약 12초에야
# 보이므로, 그 전에는 동글이 안 보여도 "빠짐"으로 보지 않는다(아래 donglegone, PR #132 리뷰 1)
DG_FIND=${NX4_DONGLE_FIND:-30}
NOWIFI_MSG="이 차의 내비에는 Wi-Fi 부품이 없는 것으로 보여 무선 카플레이·안드로이드 오토를 쓸 수 없습니다. 유선 연결과 계기판 길안내는 그대로 쓸 수 있습니다."

# --- 판정은 한 곳에서 ---
# st_collect가 판정에 쓰는 값을 한 번만 구하고(K_*), st_verdict가 차례대로 판정해 V_*에 둔다. 상태 파일(status_kv)에 쓰고,
# 관리 앱은 상태 파일의 verdict·verdict_lv·verdict_msg를 그대로 보인다.
# 판정 순서: HMG-API 부팅 보호 → 설치 중 → 이 모드의 차가 아님 → HMG-API 판 → 설치기가 남긴 재부팅 필요·실패 →
# 공식 무선 모드(설치·켜짐·판) → HMG-API 훅(map) → 공식 모드의 훅 → 무선 카플레이 설정 → 무선 기능 → 프로젝션 AP 요청 →
# 연결됨 → 다른 Wi-Fi 패키지 → AP 켜짐(준비됨·일반 핫스팟) → Wi-Fi 클라이언트 → USB Wi-Fi 동글 꽂힘(켜기 전) → USB Wi-Fi 동글 빠짐 →
# 이번 부팅 칩 없음(Wi-Fi 부품 없음) →
# AP 꺼짐 → 켜는 중(부팅 뒤 5분 전) → Wi-Fi 부품 없음(5분 뒤) → 못 켬.
# 순정 기능 목록(#82): 관리 앱이 PackageManager.getSystemAvailableFeatures()로 읽어(pm list features와 같은 출처) 앱 개인 폴더에
# "boot=<부팅 id>" 줄과 "feature:<이름>" 줄들로 남긴다(StatusActivity.writeFeatures, Report.featText). 기능은 부팅 때 정해져 부팅 안에서는
# 바뀌지 않으므로 이번 부팅 것이면 그대로 쓰고, 없거나 다른 부팅 것·기능 줄이 없으면 pm을 부른다(pm은 Dalvik VM을 새로 띄워 판정에서 가장 무겁다).
# 다른 앱은 그 폴더에 쓸 수 없다. 값은 판정 문구에만 쓴다. 400줄을 넘으면 잘린 목록으로 판정하지 않게 앱 목록을 쓰지 않고 pm을 부른다
# (기능 차례는 정해져 있지 않아 잘린 쪽에 무선 카플레이 기능이 들 수 있음, PR #135 리뷰 1)
FEATF=${NX4_FEATS:-/data/data/io.github.jayparklab.nx4kor/files/features.txt}
feats_app() {
  [ -n "$K_BOOT" ] && [ -r "$FEATF" ] || return 1
  _ff=; _fn=0
  while IFS= read -r _fl; do
    [ $_fn -ge 400 ] && return 1
    if [ $_fn = 0 ]; then [ "$_fl" = "boot=$K_BOOT" ] || return 1
    else case "$_fl" in feature:?*) _ff="$_ff$_fl
" ;; esac; fi
    _fn=$((_fn + 1))
  done < $FEATF
  [ -n "$_ff" ] || return 1
  K_FEATS=$_ff; K_FEATSRC=app
}
# 설치 진행 기록(PROG, 열 줄 남짓)을 셸 안에서 한 번 읽는다(awk를 네 번 부르지 않게, #82): boot·state는 첫 줄의 "=" 다음부터
# 다음 "=" 앞까지(awk -F= '{print $2}'와 같음), stage는 첫 줄의 "stage=" 뒤 전부. 없으면 빈 값
prog_read() {
  P_BOOT=; P_STATE=; P_STAGE=; _pn=0
  [ -r $PROG ] || return 0
  while IFS= read -r _pl || [ -n "$_pl" ]; do
    case "$_pl" in
      boot=*) [ -n "$P_BOOT" ] || { _pv=${_pl#boot=}; P_BOOT=${_pv%%=*}; } ;;
      state=*) [ -n "$P_STATE" ] || { _pv=${_pl#state=}; P_STATE=${_pv%%=*}; } ;;
      stage=*) [ -n "$P_STAGE" ] || P_STAGE=${_pl#stage=} ;;
    esac
    _pn=$((_pn + 1)); [ $_pn -ge 64 ] && break
  done < $PROG
  return 0
}
st_collect() {
  [ "$SC_DONE" = 1 ] && return 0
  SC_DONE=1
  K_PROD=$(getprop ro.build.product)
  K_BOOT=$(boot_id)
  K_FEATSRC=pm
  feats_app || K_FEATS="$(pm list features 2>/dev/null)
"
  # 프로세스 목록은 한 번만(lib.sh ps_snap): 아래 AP·다른 hostapd·Wi-Fi 클라이언트가 같은 사본을 본다
  ps_snap
  parse_conf $SRC
  K_HMG=$(echo $($BB grep -E '^(version|build) ' ${HMGINST:-$HMGDATA/installed.txt} 2>/dev/null))
  _kv=${K_HMG#*version }; [ "$_kv" = "$K_HMG" ] && _kv=; K_HMGV=${_kv%% *}
  K_WM=$(yesno [ -f $WMDIR/mod.json ]); K_WMV=$(mod_ver $WMDIR/mod.json); K_WMON=$(wm_on_state); K_BRIDGE=$(bridge_state)
  hmg_hooks_load; K_MH=${_MH%% *}; K_MHWHY=; [ "$K_MH" = off ] && K_MHWHY=${_MH#off}; K_HK=${_HK%% *}; K_HKMAP=${_HK#* }
  K_KH=${_KH%% *}; K_KHWHY=; [ "$K_KH" = off ] && K_KHWHY=${_KH#off }; K_KTBT=$(kor_tbt_state); K_KLOG=$(kor_log_state)
  K_AP=$(yesno ap_on); K_APMODE=$(ap_ssid); K_FOREIGN=$(yesno foreign_hostapd)
  K_CP=$(cp_count); K_WPA=$(yesno running wpa_supplicant)
  K_WLAN=$(yesno [ -d $SYSNET/$WIF ]); K_CHIP=$(yesno wifi_chip_seen)
  # USB Wi-Fi 동글(#48·#60, 2.2.0): 이 묶음에 동글 드라이버가 있는가, 꽂힌 동글(USB ID와 그 드라이버), 순정 자리에 건 드라이버,
  # 동글로 무선을 쓰는 내비인가(드라이버가 있고 칩이 없음: [무선 다시 붙이기]가 동글 켜기도 함)
  K_DGDRV=$(yesno [ -r "$DONGLE_IDS" ]); K_DG=none; dongle_find && K_DG="$_DV $_DN"
  K_DGON=none; ko_on && K_DGON=$_KO
  K_DGBTN=no; [ $K_DGDRV = yes ] && [ $K_CHIP = no ] && K_DGBTN=yes
  # 이 차에서 동글을 쓰는가: 지금 순정 자리에 우리 드라이버가 걸려 있거나(이번 부팅에 걸었음, 동글을 빼도 재부팅 전까지 남음),
  # svc/dongle.sh의 기록($DONGLE)이 있음(우리 드라이버를 걸 때마다 쓰고, 이 모드를 지울 때와 건 뒤 칩이 보일 때만 지움. 재부팅·업데이트에는
  # 남음). 기록은 동글 없이 부팅한 경우(진단 USB를 꽂은 채 부팅 등, 2026-12-03 08:41 차)를 잡는다
  K_DGUSED=no; { [ "$K_DGON" != none ] && [ "$K_DGON" != other ]; } || [ -s "$DONGLE" ] && K_DGUSED=yes
  # 이번 부팅에 칩이 없음(svc/nochip.sh의 이번 부팅 기록, 없으면 지금 커널 기록으로 lib.sh nochip_now), 그리고 nochip.sh가 ap.boot를 썼는가
  # 기록 뒤에 동글을 꽂았으면(칩·wlan0·동글이 보임) 기록을 믿지 않는다(lib.sh nochip_mark)
  K_NOCHIPW=$(yesno nochip_mark); K_NOCHIP=$K_NOCHIPW; [ $K_NOCHIP = yes ] || K_NOCHIP=$(yesno nochip_now)
  K_PROJ=$(yesno proj_asked $WM_ID); K_APBOOT=$(yesno this_boot $HMGWIFI/ap.boot); K_APFAIL=$(yesno this_boot $HMGWIFI/ap.fail)
  # [무선 다시 붙이기](#122): 공식 무선 모드가 프로젝션 AP를 요청했을 때 보인다(busybox가 없으면 이 줄까지 오지 않음).
  # Wi-Fi 부품이 없는 판정에서는 st_verdict가 숨기고, 동글로 무선을 쓰는 내비에서는 st_verdict가 보인다(동글 켜기)
  K_RCBTN=$K_PROJ
  # nochip.sh가 쓴 ap.boot는 AP가 뜬 것이 아니고, 그 뒤 지기는 다시 시도하지 않는다. 그래서 ap_boot·ap_fail을 둘 다 no로 둔다:
  # 관리 앱 표가 "이번 부팅에 켰다가 꺼짐"·"다시 시도 중"을 보이지 않고, apoff 판정에도 들지 않는다(PR #86 리뷰 1)
  [ $K_NOCHIPW = yes ] && { K_APBOOT=no; K_APFAIL=no; }
  K_UP=$(up_s); case "$K_UP" in ''|*[!0-9]*) K_UP= ;; esac
  # HMG-API 부팅 보호. HMG-API가 설치돼 있을 때만 본다(지운 차·disable로 끈 차는 starts가 남아도 아님).
  # 이번 부팅 커널 로그에 zygote 줄이 있으면 그것을 따른다(마지막 줄: guard면 맞음, on·다른 off면 아님). 줄이 없을 때만(로그가
  # 밀려남 등) hook 파일로 본다(guard_files: 이번 부팅 횟수 ≥ 4, 또는 이번 부팅에 센 기록이 있고 starts ≥ 7)
  guard_read; K_STARTS=$G_ST; K_GNEXT=$G_NEXT; zygote_info; K_ZHOOK=$ZH; K_GUARD=no
  if [ -n "$K_HMGV" ]; then
    case "$K_ZHOOK" in
      guard) K_GUARD=yes ;;
      on|off) ;;
      *) hook_armed && guard_files && K_GUARD=yes ;;
    esac
  fi
  # 이번 부팅의 설치 진행 기록(USB 설치기가 씀. 지난 부팅 것은 빈 값)
  K_PST=; K_PSTAGE=; prog_read
  if [ "$P_BOOT" = "$K_BOOT" ]; then K_PST=$P_STATE; K_PSTAGE=$P_STAGE; fi
}
k_feat() { case "$K_FEATS" in *"feature:$1
"*) return 0 ;; esac; return 1; }
# 판정 결과: V_CODE(영문 낱말), V_LV(0 좋음·1 확인 필요·2 문제), V_MSG(한국어 한두 문장), V_END(yes면 "이 차는 안 됨"으로 끝나 지우는 법을
# 함께 보임), V_S1~3(차주용 요약 3줄: 설치·무선 Wi-Fi·폰 연결)
st_verdict() {
  st_collect
  V_CODE=; V_LV=1; V_MSG=; V_END=no
  # 지금 무선 카플레이가 연결돼 있는가. 연결 중이면 Wi-Fi 꺼짐 판정을 내지 않는다
  _vconn=no; [ "${K_CP:-0}" != 0 ] && _vconn=yes
  _vs() { V_CODE=$1; V_LV=$2; V_MSG=$3; }
  # HMG-API 부팅 보호에 걸려 이번 부팅 훅이 꺼짐. 연결 중이 아니면 다른 판정보다 앞에(이것을 풀지 않으면 다른 것은 의미 없음).
  # 다음 시작(재부팅, 새 커널 부팅)은 이번 부팅 횟수가 0부터라 starts만 본다. 지금 starts가 G_NEXT(6)보다 작으면 재부팅만으로
  # 훅이 다시 켜진다(한 부팅 안에서 3번 못 떠 꺼진 경우, 그 사이 HMG-API를 다시 설치해 0이 된 경우). 그래서 재부팅만 안내한다(노랑).
  # 한 부팅 안에서 3번 못 뜬 것은 훅·모드가 일으킨 크래시 반복일 수 있어(zygote.c 머리 주석) 원인이 그대로면 재부팅 뒤 되풀이되므로,
  # 또 생기면 마지막으로 넣거나 바꾼 모드를 끄라고 덧붙인다(PR #55 리뷰 1).
  # 6 이상이면 다음 시작도 꺼지므로 다시 설치(starts를 0으로)를 안내한다(빨강). 못 읽으면 다음 시작을 알 수 없어 같은 빨강으로 둔다:
  # 파일이 없거나 숫자가 아니면 zygote.c readnum이 0으로 읽어 다음 시작은 켜지지만, 읽기만 막힌 경우(권한 등)에는 값이 6 이상일 수
  # 있다. 다시 설치하면 어느 쪽이든 0으로 맞춘다(PR #55 리뷰 3). HMG-API를 지우면 모드가 바꾼 파일이
  # 순정으로 돌아가 다시 적용해야 하므로, 지우지 말고 다시 설치(업데이트)하라고 쓴다
  if [ "$K_GUARD" = yes ] && [ "$_vconn" = no ] && [ -n "$K_STARTS" ] && [ "$K_STARTS" -lt "$K_GNEXT" ]; then
    _vs bootguard 1 "HMG-API가 이번 부팅에만 무선 기능을 껐습니다(부팅 보호). 내비를 재부팅하고 3분 넘게 켜 두세요. 또 생기면 마지막으로 넣거나 바꾼 모드를 HMG-API 앱에서 꺼 주세요."
  elif [ "$K_GUARD" = yes ] && [ "$_vconn" = no ]; then
    _vs bootguard 2 "HMG-API가 재부팅이 너무 잦은 것으로 보고 무선 기능을 껐습니다. HMG-API를 지우지 말고 HMG-API USB로 다시 설치(업데이트)한 뒤 재부팅하고, 3분 넘게 켜 두세요."
  elif [ "$K_PST" = run ]; then _vs installing 1 "설치 중입니다. 끝날 때까지 기다려 주세요."
  elif ! car_in "$K_PROD" "$CARS"; then _vs nocar 2 "$NOCAR_MSG"; V_END=yes
  elif [ -z "$K_HMGV" ]; then _vs nohmgapi 2 "$NOHMG_MSG"
  elif ver_lt "$K_HMGV" $HMG_MIN; then _vs oldhmgapi 2 "지원하지 않는 HMG-API 버전입니다. $HMG_MIN 이상으로 업데이트해 주세요."
  # 설치기가 이번 부팅에 남긴 결과(진행 기록). 실패 이유는 설치기가 stage에 한국어 문장으로 쓴다
  # 재부팅 문구에 몇 분 기다리라는 말을 두지 않는다: 설치기는 재부팅을 안내하기 전에 부팅 보호 확인을 기다리고, [지금 재부팅]은
  # 보호에 걸릴 때 스스로 막는다(take_rbreq). 보호는 켜진 지 2분 안의 재부팅이 6번 이어져야 걸린다(2.0.x의 3분 기다리기는
  # HMG-API rc.4의 3번 규칙 때 것)
  elif [ "$K_PST" = reboot ]; then _vs reboot 1 "[지금 재부팅]을 눌러 내비를 재부팅해 주세요."
  elif [ "$K_PST" = fail ] && [ -n "$K_PSTAGE" ]; then _vs failed 2 "$K_PSTAGE"
  # 공식 무선 모드(wireless-carplay-aa). 이 모드는 requires로 걸지 않으므로(lib.sh WM_ID) 없거나 꺼진 것을 여기서 알린다
  elif [ "$K_WM" = no ]; then
    _vs nowireless 2 "공식 무선 모드($WM_NAME)가 설치되어 있지 않습니다. NX4 KOR USB 설치기로 다시 설치해 주세요."
  elif [ "$K_WMON" = no ]; then
    _vs wirelessoff 2 "HMG-API 앱에서 ${WM_NAME}가 꺼져 있습니다. 켜고 변경 사항을 적용한 뒤 내비를 재부팅해 주세요."
  elif [ -z "$K_WMV" ] || ver_lt "$K_WMV" $WM_MIN; then
    _vs oldwireless 2 "공식 무선 모드 버전(${K_WMV:-알 수 없음})을 지원하지 않습니다. $WM_MIN 이상으로 업데이트해 주세요."
  elif [ "$K_HK" = off ]; then
    case "$K_HKMAP" in
      mapped) _vs hooksoff 1 "HMG-API 훅이 꺼져 있습니다. HMG-API 앱 Settings에서 'Check the map on this car'를 누른 뒤 내비를 재부팅해 주세요." ;;
      none) _vs hooksoff 1 "HMG-API에 이 차의 map이 없어 훅이 꺼져 있습니다. NX4 KOR USB 설치기를 다시 실행해 주세요(map을 만들고 확인합니다)." ;;
      mismatch) _vs hooksoff 1 "HMG-API map이 이 차의 소프트웨어와 맞지 않아 훅이 꺼져 있습니다. 내비 소프트웨어를 업데이트했다면 HMG-API와 NX4 KOR를 다시 설치해 주세요." ;;
      *) _vs hooksoff 1 "HMG-API 훅이 꺼져 있습니다(마지막 부팅 기록). 내비를 재부팅한 뒤 다시 확인해 주세요." ;;
    esac
  elif [ "$K_MH" = off ]; then
    # 같은 지점을 replace하는 다른 모드와 겹치면(#17) HMG-API는 load 차례가 뒤인 모드를 끄고 이유에 "conflict"를 남긴다
    case "$K_MHWHY" in
      *conflict*) _vs wmhooksoff 2 "${WM_NAME}가 다른 모드와 같은 훅을 써서 꺼졌습니다. HMG-API 앱의 Mods에서 겹치는 모드를 끈 뒤 내비를 재부팅해 주세요." ;;
      *) _vs wmhooksoff 2 "HMG-API가 이 차에서 ${WM_NAME}의 훅을 켜지 못했습니다. 내비를 재부팅해도 같으면 HMG-API 앱의 Mods에서 이유를 확인해 주세요." ;;
    esac
  elif [ "$K_BRIDGE" = off ]; then
    _vs bridgeoff 2 "HMG-API 앱의 $WM_NAME 설정에서 'Wireless CarPlay'가 꺼져 있습니다. 켜고 변경 사항을 적용한 뒤 내비를 재부팅해 주세요."
  elif ! k_feat com.hkmc.software.connectivity.carplay_wireless; then
    _vs nofeat 2 "무선 카플레이 기능이 아직 켜지지 않았습니다. HMG-API 앱에서 변경 사항을 적용했는지 확인하고 내비를 재부팅해 주세요."
  elif [ "$K_PROJ" = no ]; then
    _vs noproj 2 "HMG-API가 무선 연결용 Wi-Fi(프로젝션 AP)를 띄우도록 설정되지 않았습니다. HMG-API 앱에서 변경 사항을 적용한 뒤 내비를 재부팅해 주세요."
  elif [ "$_vconn" = yes ]; then _vs connected 0 "무선 카플레이 연결됨"
  elif [ "$K_FOREIGN" = yes ]; then
    # 순정(netd)이 아닌 hostapd(다른 무선 패키지, USB 동글 패키지 등)가 돌고 연결도 없음. HMG-API 프로젝션 AP와 Wi-Fi를 다툰다
    _vs otherwifi 2 "다른 Wi-Fi 패키지가 Wi-Fi를 쓰고 있어 함께 쓸 수 없습니다. 그 패키지를 지운 뒤 내비를 재부팅해 주세요."
  elif [ "$K_AP" = yes ] && [ "$K_APMODE" = hotspot ]; then
    # 순정 일반 핫스팟(S1)으로 떠 있음: 폰이 카플레이 Wi-Fi(S2)를 찾지 못한다. HMG-API 지기는 이미 떠 있는 AP는 그대로 둔다
    _vs aphotspot 1 "내비 Wi-Fi가 일반 핫스팟으로 켜져 있어 무선 카플레이가 붙지 않을 수 있습니다. 순정 핫스팟을 끄고 내비를 재부팅해 주세요."
  elif [ "$K_AP" = yes ]; then _vs ready 0 "무선 카플레이·안드로이드 오토 준비됨."
  elif [ "$K_WPA" = yes ]; then
    # 내비의 Wi-Fi 클라이언트(HMG-API 집 Wi-Fi 포함)가 켜져 있으면 HMG-API 지기는 라디오를 건드리지 않는다(Wi-Fi 칩은 하나)
    _vs wificlient 1 "내비가 일반 Wi-Fi에 접속하는 중이라 무선 연결용 Wi-Fi가 꺼져 있습니다. HMG-API 앱의 Home Wi-Fi를 쓰면 주차를 풀 때 돌아옵니다."
  elif [ "$K_DGBTN" = yes ] && [ "$K_DG" != none ] && [ "$K_DGON" != "${K_DG#* }" ] && [ "$K_DGON" != other ]; then
    # 다른 모드가 순정 자리에 건 것(other)이면 동글 켜기도 건드리지 않고 other로 끝나므로 안내하지 않는다(PR #100 리뷰 7)
    # USB Wi-Fi 동글(#60): 칩이 없는 내비에 우리 드라이버가 받는 동글이 꽂혔는데 그 드라이버가 순정 자리에 걸리지 않았다(부팅 뒤에 꽂음).
    # 그대로면 nochip의 ap.boot로 HMG-API 지기가 다시 시도하지 않거나 "켜는 중"·"못 켬"에 머문다. [무선 다시 붙이기]로 안내한다
    # (PR #100 리뷰 4. 그 버튼이 동글 켜기를 함, 2026-12-05 [동글 켜기]를 합침)
    _vs dongleoff 1 "USB Wi-Fi 동글이 꽂혀 있지만 아직 켜지 않았습니다. 오른쪽 아래 [무선 다시 붙이기]를 눌러 주세요."
  elif [ "$K_DGBTN" = yes ] && [ "$K_DG" = none ] && [ "$K_DGUSED" = yes ] && [ "$K_DGON" != other ] \
      && { [ "$K_DGON" != none ] || [ "$K_NOCHIP" = yes ] || { [ -n "$K_UP" ] && [ "$K_UP" -ge "$DG_FIND" ]; }; }; then
    # USB Wi-Fi 동글이 빠짐: 칩이 없는 내비에서 동글을 쓰는 차(위 K_DGUSED)인데 지금 우리 드라이버가 받는 동글이 꽂혀 있지 않다.
    # 진단 USB를 꽂으려고 동글을 뺀 경우 등(2026-12-03 차: 예전에는 아래 nowifipart "부품 없음"이 나왔음). 아래 nowifipart·apoff·
    # apwait보다 앞에 둔다(그 판정들의 원인이 빠진 동글이므로). 다시 꽂으면 svc/dongle.sh의 지켜보기가 켠다(#107).
    # 다른 모드가 순정 자리에 건 것(other)이면 이 모드가 켜지 않으므로 뺀다(dongleoff와 같은 규칙).
    # 순정 자리가 비어 있고 기록만 있으면, 부팅 서비스가 동글을 찾는 DG_FIND초(데이터 포트 장치는 부팅 뒤 약 12초에야 보임)가 지난
    # 뒤에만 본다. 그 전에는 동글을 꽂은 채 부팅해도 안 보이므로 아래 판정(보통 apwait "켜는 중")으로 간다(PR #132 리뷰 1).
    # 단 이번 부팅에 칩 없음(K_NOCHIP)이면 바로 본다: 순정 드라이버가 칩 켜기를 포기한 줄(약 18초)은 데이터 포트 장치가 보이는 때보다
    # 늦고, K_NOCHIP은 동글일 수 있는 USB 장치가 안 보일 때만 참이다(lib.sh chip_or_dongle). 이 예외가 없으면 18~30초에 nowifipart로 떨어짐(리뷰 4)
    # 순정이 포트 전원을 껐다 켜는 3~4초(꽂은 채 부팅 약 40초, 꽂은 뒤 약 8초) 사이에 화면을 열면 잠깐 이 판정이 나올 수 있다(예전에는 그때 nowifipart).
    # 다시 꽂아 켜져도 지켜보기(--auto)는 상태 파일을 새로 쓰지 않고 관리 앱은 열 때만 읽으므로, 화면을 다시 열라고 쓴다(PR #132 리뷰 2)
    _vs donglegone 1 "USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요)."
  elif [ "$K_NOCHIP" = yes ] && k_feat com.hkmc.software.wifihotspot; then
    # 이번 부팅에 칩이 없음(nochip.sh 기록 또는 lib.sh nochip_now: 이 내비에서 칩을 본 적 없음, wlan0 없음, 순정 드라이버가 이번 부팅에 칩 켜기를
    # 포기함). 그 부팅에는 칩이 올라오지 않으므로 아래 "켜는 중"(부팅 뒤 5분)을 기다리지 않는다. 핫스팟 기능은 아래와 같이 본다
    _vs nowifipart 1 "$NOWIFI_MSG"
  elif [ "$K_APBOOT" = yes ]; then
    # 이번 부팅에 떴다가 지금은 꺼짐(차가 끈 것은 HMG-API 지기가 다시 켜지 않는다). 폰이 붙을 때 공식 모드가 다시 켠다(HMG-API rc.8).
    # svc/nochip.sh가 쓴 ap.boot는 위 st_collect에서 빼 두었다(칩 없는 부팅, 핫스팟 기능이 꺼진 드문 경우도 여기에 들지 않음)
    _vs apoff 1 "무선 연결용 Wi-Fi가 지금 꺼져 있습니다. 폰을 연결해 보고, 안 되면 내비를 재부팅해 주세요."
  elif [ -z "$K_UP" ] || [ "$K_UP" -lt "$AP_WAIT" ]; then
    # 부팅 뒤 AP_WAIT(5분) 전: 지기는 첫 시도가 실패하면 바로 ap.fail을 쓰고 다시 시도한다. 칩이 SDIO에 늦게 올라오는 첫 부팅도 있어
    # 그 사이에는 "부품 없음"·"못 켬"으로 굳히지 않는다(PR #50 리뷰 3). 켜는 것은 이 모드가 아니라 HMG-API다
    _vs apwait 1 "HMG-API가 무선 연결용 Wi-Fi를 켜는 중입니다. 1~2분 뒤 화면을 다시 열어 주세요."
  elif [ "$K_CHIP" = no ] && [ "$K_WLAN" = no ] && [ "$K_APFAIL" = yes ] && k_feat com.hkmc.software.wifihotspot; then
    # 부팅 뒤 5분이 지났고, 칩 전원이 달린 순정 핫스팟 기능은 켜졌는데(HMG-API가 켬) 칩이 SDIO에 한 번도 보이지 않았고(HMG-API의
    # public/wifi-chip도 없음), wlan0이 없고, HMG-API가 이번 부팅에 AP를 띄우지 못했다. 2026-11-23 NX4HEV 260902가 이랬다(커널
    # "failed to power up DHD generic adapter", #38). 무선은 USB Wi-Fi 동글(#48)로. 동글이 wlan0을 만들면 이 판정으로 가지 않는다.
    # 유선 카플레이·안드로이드 오토와 계기판 길안내(공식 모드)는 그대로라 "이 차는 안 됨"(지우는 법)으로 끝내지 않는다.
    # 커널 줄이 밀려나 위 "이번 부팅 칩 없음"을 못 본 경우의 판정이다
    _vs nowifipart 1 "$NOWIFI_MSG"
  elif [ "$K_APFAIL" = yes ]; then
    _vs apfail 1 "HMG-API가 무선 연결용 Wi-Fi를 아직 켜지 못했습니다(다시 시도하는 중). 내비를 재부팅해도 같으면 HMG-API 기록(/data/hmgapi/logs/hmgapi/wifi.log)을 확인해 주세요."
  else
    _vs apfail 1 "HMG-API가 이번 부팅에 무선 연결용 Wi-Fi를 켜지 않았습니다. 내비를 재부팅해도 같으면 HMG-API 기록(/data/hmgapi/logs/hmgapi/wifi.log)을 확인해 주세요."
  fi
  # [무선 다시 붙이기](#122)는 이번 부팅에 Wi-Fi 부품이 없거나(K_NOCHIP, nowifipart) 동글이 빠졌거나(donglegone) 꽂은 동글을 아직
  # 켜지 않았으면(dongleoff) 숨긴다: 칩 차에서 누르면 블루투스만 껐다 켜고(통화가 끊김) AP는 켜질 수 없다(PR #145 리뷰 5).
  # 다만 동글로 무선을 쓰는 내비(K_DGBTN: 묶음에 동글 드라이버가 있고 칩이 없음)에서는 보인다. 누르면 svc/reconnect.sh가 동글 쪽이
  # 서지 않았음을 보고 동글을 켠다(블루투스는 둠, 예전 [동글 켜기]. 2026-12-05 사용자 결정으로 합침).
  # 다른 Wi-Fi 패키지의 hostapd가 돌 때(otherwifi)는 늘 숨긴다: 안내는 그 패키지를 지우고 재부팅이고, 누르면 블루투스가 끊기거나
  # AP를 켜 그 패키지와 Wi-Fi를 다툴 수 있다(리뷰 11)
  [ "$K_NOCHIP" = yes ] && K_RCBTN=no
  case "$V_CODE" in nowifipart|donglegone|dongleoff|otherwifi) K_RCBTN=no ;; esac
  [ "$K_DGBTN" = yes ] && [ "$V_CODE" != otherwifi ] && K_RCBTN=yes
  # 차주용 요약 3줄
  case "$V_CODE" in
    installing) V_S1="설치: 진행 중" ;;
    reboot) V_S1="설치: 재부팅 필요" ;;
    bootguard) V_S1="설치: HMG-API 훅 꺼짐(부팅 보호)" ;;
    ready|connected|aphotspot|wificlient|nowifipart|apoff|apfail|apwait|hooksoff|dongleoff|donglegone) V_S1="설치: 끝남" ;;
    *) V_S1="설치: 안 됨(오른쪽 안내를 보세요)" ;;
  esac
  if [ "$V_CODE" = otherwifi ]; then V_S2="무선 Wi-Fi: 다른 패키지가 씀"
  elif [ "$K_AP" = yes ] && [ "$K_APMODE" = hotspot ]; then V_S2="무선 Wi-Fi: 일반 핫스팟으로 켜짐"
  elif [ "$K_AP" = yes ]; then V_S2="무선 Wi-Fi: 켜짐(HMG-API)"
  elif [ "$V_CODE" = nowifipart ]; then V_S2="무선 Wi-Fi: 부품 없음(USB 동글 필요)"
  elif [ "$V_CODE" = wificlient ]; then V_S2="무선 Wi-Fi: 일반 Wi-Fi 접속 중"
  elif [ "$V_CODE" = apwait ]; then V_S2="무선 Wi-Fi: 켜는 중"
  elif [ "$V_CODE" = dongleoff ]; then V_S2="무선 Wi-Fi: 동글 꽂힘(켜기 전)"
  elif [ "$V_CODE" = donglegone ]; then V_S2="무선 Wi-Fi: 동글 빠짐"
  else V_S2="무선 Wi-Fi: 꺼짐"; fi
  if [ "${K_CP:-0}" != 0 ]; then V_S3="폰 연결: 카플레이 ${K_CP}대 연결됨"
  else V_S3="폰 연결: 지금 연결된 폰 없음"; fi
  return 0
}
status_kv() {
  st_collect
  st_verdict
  echo "product=$K_PROD"
  echo "targetdir=$(getprop ro.mobis.targetdir)"
  echo "pkgver=$(mod_ver)"
  # tested: 이 모드의 차인가 (앱은 no면 "지원하지 않는 차"로 보인다)
  car_in "$K_PROD" "$CARS" && echo "tested=yes" || echo "tested=no"
  echo "hmgapi=$K_HMG"
  # 공식 무선 모드: 설치됨·판·켜짐(꺼 두지 않음)·훅(on|off|빈 값)·무선 카플레이 설정(bridge)
  echo "wm=$K_WM"
  echo "wm_ver=$K_WMV"
  echo "wm_on=$K_WMON"
  echo "wm_hooks=$K_MH"
  echo "bridge=$K_BRIDGE"
  echo "hooks=$K_HK"
  echo "hookmap=$K_HKMAP"
  # 이 모드의 한국 카플레이 길안내(#67, #71): 훅(on|off|빈 값)과 그 이유(HMG-API 영문 그대로), 설정 kor_tbt·kor_tbt_log
  echo "kor_hooks=$K_KH"
  echo "kor_hooks_why=$K_KHWHY"
  echo "kor_tbt=$K_KTBT"
  echo "kor_tbt_log=$K_KLOG"
  echo "feat_carplay=$(yesno k_feat com.hkmc.software.connectivity.carplay_wireless)"
  echo "feat_aa=$(yesno k_feat com.hkmc.software.connectivity.androidauto_wireless)"
  # 칩 전원이 달린 순정 핫스팟 기능(HMG-API가 공식 모드의 요청으로 켬)
  echo "feat_hotspot=$(yesno k_feat com.hkmc.software.wifihotspot)"
  echo "feat_wifi=$(yesno k_feat android.hardware.wifi)"
  # 순정 기능 목록을 어디서 얻었나(app: 관리 앱이 넘긴 이번 부팅 목록, pm: pm list features, #82)
  echo "feat_src=$K_FEATSRC"
  echo "chip=$K_CHIP"
  echo "wlan0=$K_WLAN"
  # USB Wi-Fi 동글: 묶음의 드라이버(yes/no), 꽂힌 동글("<vid:pid> <드라이버>" 또는 none), 순정 자리에 건 것(드라이버·other·none),
  # 동글로 무선을 쓰는 내비인가(dongle_btn: 드라이버가 있고 칩이 없음. 예전 [동글 켜기]의 키 이름을 둠, 관리 앱이 확인 창 문구를 고름),
  # 이 차에서 동글을 쓰는가(지금 우리 드라이버가 걸림, 또는 svc/dongle.sh의 기록이 있음)
  echo "dongle_drivers=$K_DGDRV"
  echo "dongle=$K_DG"
  echo "dongle_on=$K_DGON"
  echo "dongle_btn=$K_DGBTN"
  echo "dongle_used=$K_DGUSED"
  # [무선 다시 붙이기](#122): 동글을 켜거나 블루투스와 무선 연결용 Wi-Fi를 껐다 켜는 버튼을 보이는가
  echo "rc_btn=$K_RCBTN"
  # 이번 부팅에 칩이 없음(순정 드라이버가 포기함, svc/nochip.sh), 그래서 nochip.sh가 HMG-API의 다시 시도를 멈춤(ap.boot를 씀)
  echo "nochip=$K_NOCHIP"
  echo "nochip_mark=$K_NOCHIPW"
  # HMG-API 프로젝션 AP: 요청됨(state/wifi.txt), 이번 부팅에 띄움(ap.boot)·못 띄움(ap.fail), 지금 hostapd가 돎, 어느 SSID로 떴는지
  echo "proj=$K_PROJ"
  echo "ap_boot=$K_APBOOT"
  echo "ap_fail=$K_APFAIL"
  echo "ap=$K_AP"
  echo "ap_mode=$K_APMODE"
  echo "other_ap=$K_FOREIGN"
  echo "wpa=$K_WPA"
  echo "cp_conn=$K_CP"
  # 설치 진행 상태(run·done·reboot·fail, 없으면 none)
  echo "state=${P_STATE:-none}"
  echo "made=$(date '+%Y-%m-%d %H:%M')"
  # 판정 결과(앱이 그대로 보인다)
  echo "verdict=$V_CODE"
  echo "verdict_lv=$V_LV"
  echo "verdict_msg=$V_MSG"
  echo "verdict_end=$V_END"
  echo "s1=$V_S1"
  echo "s2=$V_S2"
  echo "s3=$V_S3"
}
# ap.log에 한 줄. 요청 받기(--take)에서 쓴다. 시계가 맞기 전이면 시각 대신 "부팅 직후"(lib.sh log_ts)
aplog() { log_ts; echo "$_LT $*" 2>/dev/null >> $APLOG; }
# [지금 재부팅] 요청($RBREQ, lib.sh)을 하나 받는다. 재부팅해도 되면 0. 받으면 바로 지운다.
# 하지 않는 경우(모두 ap.log에 이유 한 줄): 이전 부팅·이미 받은 요청(reboot.last)·깨진 값, 40초(NX4_RB_MAX)보다 오래됨·나이를 모름,
# 이번 부팅 설치 진행 기록이 설치 중(state=run, USB 설치기가 씀), HMG-API 부팅 보호에 걸릴 때, /system을 바꾸는 작업
# (HMG-API 적용·remount 등)이 돌고 있음. 요청 받기(--take)만 부른다.
# 받지 않은 재부팅 요청·돌아온 재부팅 명령의 결과를 앱이 읽게 남긴다(644, 비밀값 없음, 요청 id를 읽었을 때만).
# 앱은 RB_WAIT(80초)를 다 기다리지 않고 이유에 맞는 문구를 보인다. RESET 안내는 명령이 돌아왔을 때(cmd)·모르는 코드·아무도 답하지
# 않을 때(서비스 req가 돌지 않음), 그리고 설치 중·바깥 작업(install·sysw) 거절이 RB_STUCK_MAX(3)번 넘게 이어질 때(앱이 셈).
# 버튼은 늘 보이므로 "재부팅 필요"(state=reboot)일 때만 받지 않는다. /system이 rw인지는 보지 않는다(설치 직후 rw로 남을 수 있음).
# 설치기의 쓰기는 설치 중(run)과 /system 작업 확인(sysw)으로 막는다.
# code: install 설치 중 · sysw 바깥 /system 작업 · guard HMG-API 부팅 보호(2분 전) ·
#       (fix 설치 마무리 중: 2.0.x 서비스의 것. 2.1.0은 쓰지 않지만 앱은 그대로 읽는다) ·
#       old 오래됐거나 나이를 모름 · bad 이번 부팅의 새 요청이 아님 · cmd 재부팅 명령이 돌아왔거나 끝나지 않음
RBRES=${RBRES:-/data/local/tmp/nx4-kor-reboot-result.txt}
rb_result() {
  [ -n "$RQ_ID" ] || return 0
  umask 022
  { echo "id=$RQ_ID"; echo "boot=$(cat ${BOOT_ID:-/proc/sys/kernel/random/boot_id} 2>/dev/null)"; echo "code=$1"; } 2>/dev/null > $RBRES.tmp \
    && $BB chmod 644 $RBRES.tmp 2>/dev/null && $BB mv -f $RBRES.tmp $RBRES 2>/dev/null
  umask 077
  return 0
}
take_rbreq() {
  if ! req_peek $RBREQ $W/reboot.last; then
    # req_peek이 읽은 내용만 다룬다(그 뒤 막 들어온 새 요청을 지우지 않게, req_drop). 못 읽었으면(파일 없음) 할 일 없음.
    if [ -n "$RQ_RAW" ]; then
      # 지우지 못해 같은 파일이 남아도 누를 때마다 줄을 쌓지 않게, 같은 내용은 한 번만 기록한다
      if [ "$RQ_RAW" != "$(cat $W/reboot.bad 2>/dev/null)" ]; then
        echo "$RQ_RAW" > $W/reboot.bad
        aplog "재부팅 요청 거절: 이번 부팅의 새 요청이 아님(이전 부팅·이미 받은 요청·깨진 값)"
        rb_result bad
      fi
      req_drop $RBREQ
    fi
    return 1
  fi
  req_drop $RBREQ
  echo "$RQ_ID" > $W/reboot.last
  _un=$(up_s)
  case "$_un" in ''|*[!0-9]*) aplog "재부팅 요청 거절: 요청 나이를 알 수 없음"; rb_result old; return 1 ;; esac
  # 한도 40초. 앱의 실패 판정(RB_WAIT 80초)은 이 40초 + sync + 재부팅 명령 기다림 30초보다 길다. 나이가 음수(앞으로 온 요청)도 받지 않는다
  _ra=$((_un - RQ_EL))
  [ $_ra -ge 0 ] || { aplog "재부팅 요청 거절: 요청 시각이 지금보다 뒤임(${_ra}초)"; rb_result old; return 1; }
  [ $_ra -le ${NX4_RB_MAX:-40} ] || { aplog "재부팅 요청 거절: 오래된 요청(${_ra}초)"; rb_result old; return 1; }
  # 이번 부팅 설치 진행 기록이 run이어도, 마지막으로 쓴 지(ut, 부팅 뒤 초) RB_STALE초(900, 앱의 STALE과 같음)가
  # 넘었으면 멈춘 기록으로 보고 이 이유로는 막지 않는다(HMG-API 적용이 아직 돌면 아래 sysw로 막는다). ut가 없거나 숫자가 아니어도
  # 멈춘 기록으로 본다(버튼이 끝없이 "잠시 뒤 다시"만 내지 않게)
  if $BB grep -q '^state=run$' $PROG 2>/dev/null \
      && [ "$($BB awk -F= '$1 == "boot" { print $2 }' $PROG 2>/dev/null)" = "$(boot_id)" ]; then
    _put=$($BB awk -F= '$1 == "ut" { print $2 }' $PROG 2>/dev/null)
    case "$_put" in
      ''|*[!0-9]*) aplog "설치 진행 기록이 run인데 마지막 시각을 모름: 멈춘 기록으로 보고 설치 중으로는 막지 않음" ;;
      *) if [ $((_un - _put)) -le ${RB_STALE:-900} ]; then
           aplog "재부팅 요청 거절: 설치가 아직 진행 중(이번 부팅 설치 진행 기록 run)"
           rb_result install
           return 1
         fi
         aplog "설치 진행 기록이 run인 채 $((_un - _put))초 그대로: 멈춘 기록으로 보고 설치 중으로는 막지 않음" ;;
    esac
  fi
  # HMG-API 부팅 보호(rc.6 이후 규칙, 위 "부팅 보호" 근거). [지금 재부팅]은 새 커널 부팅이라 다음 zygote 시작의 이번 부팅
  # 횟수는 0부터다. 그래서 MAXBOOTS(6) 쪽 starts만 본다. watcher가 starts를 0으로 되돌리기 전에 다시 부팅하면 쌓여, 지금 값이
  # 6이면 다음 시작에, 5면 그다음 시작에(또 2분 안에 재부팅하면) 훅이 꺼진다. 그래서 G_NEXT-1·G_NEXT(5·6)만 거절한다.
  # 앱은 root 파일 starts를 읽을 수 없어 root가 거절한다(code=guard, 앱은 "3~5분 뒤에"). 4 이하·7 이상·못 읽음이면 막지 않는다.
  # 요청은 이번 부팅 id가 있어야 받으므로(req_peek) 여기서는 boot_id가 늘 있다(G_NEXT=6).
  # watcher는 커널 부팅이 아니라 zygote 시작 뒤 GUARD_DELAY(120)초에 돈다(zygote.c start_watcher). 그래서 이번 부팅의
  # 마지막 "hooks on" 줄 커널 시각 + 120 + 여유 15초까지 막고, 그 줄이 없으면 부팅 뒤 300초까지 막는다(늘 끝이 있다). watcher가
  # 돌아 starts가 0이 되면 바로 풀린다
  # 10장 확인 리뷰 1: HMG-API가 설치돼 있지 않거나(--purge 없이 지워 starts가 남은 차) 이번 부팅 zygote 줄이 off·guard(disable 파일,
  # 이미 꺼짐)면 막지 않는다. 줄이 없으면 enable이 있고 disable이 없고(그래야 starts가 실제로 올라간다), 파일로 보아 이번 시작이
  # 이미 꺼진 것(guard_files)이 아닐 때만 본다
  guard_read; _gst=$G_ST; zygote_info; _garm=no
  if [ -n "$(hmg_ver)" ]; then
    case "$ZH" in
      on) _garm=yes ;;
      '') hook_armed && ! guard_files && _garm=yes ;;
    esac
  fi
  if [ -n "$ZON" ]; then _gend=$((ZON + ${NX4_GUARD_DELAY:-120} + 15)); else _gend=300; fi
  if [ $_garm = yes ] && [ -n "$_gst" ] && [ "$_gst" -ge $((G_NEXT - 1)) ] && [ "$_gst" -le $G_NEXT ] && [ "$_un" -lt $_gend ]; then
    aplog "재부팅 요청 거절: 부팅 뒤 ${_un}초(HMG-API 시작 확인 시각 ${_gend}초 전)이고 HMG-API 부팅 보호 횟수 starts=$_gst(켜지고 2분 안의 재부팅이 ${G_NEXT}번 이어지면 다음 시작에 훅이 꺼짐)"
    rb_result guard
    return 1
  fi
  # 우리 밖에서 /system을 바꾸는 작업이 돌면 막는다(앱 문구는 "설정을 마무리하는 중"과 같은 fix)
  # 외부 작업 거절은 code=sysw(앱은 "마무리하는 중", 같은 이유가 이어지면 RESET 안내로 넘김)
  if sys_writer_busy; then aplog "재부팅 요청 거절: 시스템 영역을 바꾸는 작업이 도는 중($SYSW)"; rb_result sysw; return 1; fi
  return 0
}
# rw 확인을 뺀 대신, /system을 바꾸는 우리 밖의 프로세스가 지금 도는지 /proc/<pid>/cmdline으로 본다(ps는 80칸에서 잘림).
# 이름의 근거:
#   - HMG-API 엔진은 데몬이 "app_process /system/bin hmgapi.engine.Engine <op>"로 띄운다(HMG-API 포크 core/hmgapid/hmgapid.c
#     op_engine). 앱의 Apply changes도 데몬을 거친다(README의 hmgapi.app ops). /system을 바꾸는 op는 apply·restore·recover.
#   - /system remount는 "hmgapid remount rw|ro"(같은 파일 op_remount).
#   - HMG-API 부팅 스크립트(install/common/boot.sh)가 부팅마다 "sh /data/hmgapi/hook-check.sh"를 돌린다(remount rw → 쓰기 → ro).
#     엔진 update-hmgapi도 HMG-API 파일을 바꾼다.
# 빈 명령줄(커널 스레드)은 건너뛴다. 명령줄을 하나도 못 읽으면(busybox 1.8.1 tr이 NUL을 못 다루는 등) ${PS}로 한 번 더
# 본다(엔진 apply 명령줄은 약 60자라 ps의 80칸 안). 그래도 판단이 안 되면 막지 않고 로그만 남긴다(설치기의 쓰기는 진행 기록 run이
# 따로 막는다. 막는 쪽으로 두면 버튼이 영영 "마무리하는 중"만 보인다). SYSW에 찾은 것을 둔다.
sys_writer_busy() {
  SYSW=; _sn=0
  # pcmd를 믿을 수 없으면(명령줄이 잘리거나 붙음) /proc 판정을 쓰지 않고 바로 ps로 본다
  pcmd_ok || aplog "재부팅 요청: 프로세스 명령줄이 잘려 읽힘(tr). ps로 확인함"
  pcmd_ok && for _sd in $PROC/[0-9]*; do
    [ -d "$_sd" ] || continue
    _sp=${_sd##*/}
    [ "$_sp" = "$$" ] && continue
    _sc=" $(pcmd $_sp) "
    [ "$_sc" = "  " ] && continue
    _sn=$((_sn + 1))
    sysw_match "$_sc" && return 0
  done
  [ $_sn -gt 0 ] && return 1
  # 명령줄을 하나도 못 읽음: ps로 한 번 더(한 줄씩, 줄 끝에 빈칸을 붙여 같은 꼴로 비교)
  # (here-doc은 mksh가 임시 파일을 써야 해서 피하고, 줄바꿈으로 나눈다. ps 줄에 * 가 있어도 펼치지 않게 set -f)
  _sn=0; _pso=$($PS 2>/dev/null); _ifs=$IFS; IFS='
'; set -f
  for _sl in $_pso; do
    _sn=$((_sn + 1))
    if sysw_match " $_sl "; then IFS=$_ifs; set +f; return 0; fi
  done
  IFS=$_ifs; set +f
  [ $_sn -gt 1 ] && return 1
  aplog "재부팅 요청: 프로세스 명령줄을 읽지 못함(/proc·ps 모두). 막지 않음(설치기의 쓰기는 설치 진행 기록으로 막음)"
  return 1
}
# 명령줄 하나($1, 앞뒤 빈칸)가 /system을 바꾸는 작업인가. 찾으면 SYSW에 이름
sysw_match() {
  case "$1" in
    *" hmgapi.engine.Engine apply "*|*" hmgapi.engine.Engine restore "*|*" hmgapi.engine.Engine recover "*|*" hmgapi.engine.Engine update-hmgapi "*) SYSW="HMG-API 적용"; return 0 ;;
    *"hmgapid remount "*) SYSW="remount"; return 0 ;;
    *"hook-check.sh "*) SYSW="HMG-API 부팅 훅 확인"; return 0 ;;
  esac
  return 1
}
# [무선 다시 붙이기] 요청($RCREQ, lib.sh, #122)을 하나 받는다. 받아도 되면 0. 받으면 바로 지운다. 이전 부팅·이미 받은 요청·깨진 값(bad),
# 40초(NX4_RB_MAX)보다 오래됨·나이를 모름(old)이면 받지 않고 결과(${RCRES})에 남긴다. 그 밖의 결과는 svc/reconnect.sh --now가 쓴다.
# 예전 판의 [동글 켜기] 요청(dongle.req)은 2026-12-05 [무선 다시 붙이기]에 합쳐 더 받지 않는다
rc_result() {
  [ -n "$RQ_ID" ] || return 0
  ( umask 022
    { echo "id=$RQ_ID"; echo "boot=$(cat ${BOOT_ID:-/proc/sys/kernel/random/boot_id} 2>/dev/null)"; echo "code=$1"; } > $RCRES.tmp \
      && $BB chmod 644 $RCRES.tmp && $BB mv -f $RCRES.tmp $RCRES ) 2>/dev/null
  return 0
}
take_rcreq() {
  if ! req_peek $RCREQ $W/reconnect.last; then
    if [ -n "$RQ_RAW" ]; then
      if [ "$RQ_RAW" != "$(cat $W/reconnect.bad 2>/dev/null)" ]; then
        echo "$RQ_RAW" > $W/reconnect.bad
        aplog "무선 다시 붙이기 요청 거절: 이번 부팅의 새 요청이 아님(이전 부팅·이미 받은 요청·깨진 값)"
        rc_result bad
      fi
      req_drop $RCREQ
    fi
    return 1
  fi
  req_drop $RCREQ
  echo "$RQ_ID" > $W/reconnect.last
  _un=$(up_s)
  case "$_un" in ''|*[!0-9]*) aplog "무선 다시 붙이기 요청 거절: 요청 나이를 알 수 없음"; rc_result old; return 1 ;; esac
  _ra=$((_un - RQ_EL))
  if [ $_ra -lt 0 ] || [ $_ra -gt ${NX4_RB_MAX:-40} ]; then aplog "무선 다시 붙이기 요청 거절: 오래된 요청(${_ra}초)"; rc_result old; return 1; fi
  return 0
}
# [뒷좌석 버클 테스트](#127, 2026-12-08 사용자 요청) 요청($BTREQ, lib.sh)을 하나 받는다. 받아도 되면 0이고 BT_V에 값(1·0·off).
# 받으면 바로 지운다. 이전 부팅·이미 받은 요청·깨진 값, 40초(NX4_RB_MAX)보다 오래됨·나이를 모름은 받지 않는다(ap.log에 이유 한 줄,
# 공개 파일은 그대로라 앱은 기다리다 "바꾸지 못함"을 보임)
take_btreq() {
  BT_V=
  if ! req_peek $BTREQ $W/belt.last; then
    if [ -n "$RQ_RAW" ]; then
      if [ "$RQ_RAW" != "$(cat $W/belt.bad 2>/dev/null)" ]; then
        echo "$RQ_RAW" > $W/belt.bad
        aplog "뒷좌석 버클 테스트 요청 거절: 이번 부팅의 새 요청이 아님(이전 부팅·이미 받은 요청·깨진 값)"
      fi
      req_drop $BTREQ
    fi
    return 1
  fi
  req_drop $BTREQ
  echo "$RQ_ID" > $W/belt.last
  _un=$(up_s)
  case "$_un" in ''|*[!0-9]*) aplog "뒷좌석 버클 테스트 요청 거절: 요청 나이를 알 수 없음"; return 1 ;; esac
  _ra=$((_un - RQ_EL))
  if [ $_ra -lt 0 ] || [ $_ra -gt ${NX4_RB_MAX:-40} ]; then aplog "뒷좌석 버클 테스트 요청 거절: 오래된 요청(${_ra}초)"; return 1; fi
  set -- $RQ_RAW
  case "$4" in 1|0|off) BT_V=$4 ;; *) aplog "뒷좌석 버클 테스트 요청 거절: 모르는 값($4)"; return 1 ;; esac
  return 0
}
# 받은 값을 공개 파일에 쓰고(임시 파일 → 이름 바꾸기, 644) 훅이 다시 읽게 내용 없는 방송을 보낸다. 방송은 am(Dalvik VM을 새로 띄움, 1초 남짓)이라
# 바꿀 때만 한 번이다. 방송을 못 보내도 파일은 남아 HSCAN을 쓰는 프로세스가 다시 뜰 때 읽는다
belt_set() {
  case "$BT_V" in 1) _bn="체결(1)" ;; 0) _bn="미체결(0)" ;; *) _bn="끔(순정 값)" ;; esac
  if ( umask 022
       { echo "belt=$BT_V"; echo "id=$RQ_ID"; } > $BTPUB.tmp && $BB chmod 644 $BTPUB.tmp && $BB mv -f $BTPUB.tmp $BTPUB ) 2>/dev/null; then
    if ${NX4_AM:-/system/bin/am} broadcast -a $BTACT </dev/null >/dev/null 2>&1; then
      aplog "관리 앱에서 뒷좌석 버클 테스트 값: $_bn. 텔레매틱스 서비스가 읽는 뒷좌석 버클 3개 값을 바꿈(재부팅해도 끌 때까지 남음)"
    else
      aplog "관리 앱에서 뒷좌석 버클 테스트 값: $_bn. 파일은 썼지만 방송을 보내지 못함(HSCAN을 쓰는 프로세스가 다시 뜰 때 읽음)"
    fi
  else
    rm -f $BTPUB.tmp 2>/dev/null
    aplog "뒷좌석 버클 테스트 값을 쓰지 못함($BTPUB)"
  fi
}
# 요청 받기(--take, #82): 관리 앱이 [지금 재부팅]·[무선 다시 붙이기]를 누르면 앱 개인 폴더에 요청 파일을 쓰고 HMG-API 서비스 "req"
# (svc/req.sh, start=manual)를 부른다. hmgapid는 이 모드의 앱일 때만 받고 1초 안에 이 스크립트를 root로 띄운다. 있는 요청을 한 번씩
# 받고 끝난다. 버튼을 누르지 않으면 아무것도 돌지 않는다(#82 전의 감시자 --watch는 화면을 열 때마다 10분 동안 1초마다 깼다).
# 서비스를 다시 부르면 hmgapid는 아직 도는 이전 것을 그 프로세스 그룹째 멈추고 다시 띄운다. 그래서 1~3분 걸리는 [무선 다시 붙이기]
# (svc/reconnect.sh --now, 동글 켜기면 그 안에서 svc/dongle.sh --now)는 setsid로 따로 띄운다(서비스가 끝나거나 다시 불려도 계속 돈다.
# 겹치지 않게 하는 것은 reconnect.pid·dongle.pid: 두 스크립트는 서로의 것도 보고, 두 번째는 busy로 답함). 요청 파일은 하나라
# 예전의 "두 요청이 함께 오면 [동글 켜기]만"(PR #145 리뷰 9)은 필요 없다. 재부팅은 그 자리에서 한다(명령 기다림은 최대 NX4_RB_WAIT초).
if [ -n "$TAKE" ]; then
  # 뒷좌석 버클 테스트(#127)는 짧아 재부팅 요청보다 먼저 받는다(둘이 함께 오면 값을 쓴 뒤 재부팅)
  if [ -f $BTREQ ] && take_btreq; then belt_set; fi
  # 재부팅 요청을 본다. 재부팅이 되면 이 셸도 함께 끝난다. 명령이 돌아오면(실패) 기록하고 결과(cmd)를 남긴다
  if [ -f $RBREQ ] && take_rbreq; then
    aplog "관리 앱에서 재부팅 요청: 지금 재부팅함(sync 뒤 reboot)"
    # NX4_SYNC는 PC 테스트용(NX4_REBOOT처럼). 차에서는 sync
    ${NX4_SYNC:-sync}
    # 검사와 재부팅 사이(특히 sync가 길 때) 시스템 영역을 바꾸는 작업이 새로 시작했으면 지금 거절한다
    if sys_writer_busy; then
      aplog "재부팅 요청 거절: sync 뒤 다시 보니 시스템 영역을 바꾸는 작업이 시작됨($SYSW)"
      rb_result sysw
    else
    # reboot 명령이 돌아오지 않을 수 있다(4.4 toolbox reboot은 sys.powerctl 뒤 기다릴 수 있음). 뒤에서 띄우고
    # NX4_RB_WAIT초(기본 30)만 기다린다. 끝나는 조건: 명령이 끝남 또는 시간. 그 뒤 기록하고 결과를 남긴다.
    # 끝났는지는 하위 셸이 남기는 reboot.rc(종료 코드)로 본다. kill -0은 끝난 자식(좀비)에도 성공해 쓸 수 없다(PC 테스트에서 확인).
    rm -f $W/reboot.rc
    ( ${NX4_REBOOT:-/system/bin/reboot} </dev/null >/dev/null 2>&1; echo $? > $W/reboot.rc ) &
    _rw=0
    while [ ! -s $W/reboot.rc ] && [ $_rw -lt ${NX4_RB_WAIT:-30} ]; do sleep 1; _rw=$((_rw+1)); done
    if [ -s $W/reboot.rc ]; then
      aplog "재부팅 명령이 끝났지만 재부팅되지 않음(종료 코드 $(cat $W/reboot.rc 2>/dev/null))"
    else
      aplog "재부팅 명령이 ${NX4_RB_WAIT:-30}초 안에 끝나지 않음(아직 재부팅되지 않음)"
    fi
    rb_result cmd
    fi
  fi
  # [무선 다시 붙이기](#122): 받으면 svc/reconnect.sh --now를 따로(setsid) 띄우고 끝난다(동글 켜기면 3분 안, 그 밖은 2분 안. 그동안에도
  # [지금 재부팅]은 서비스를 다시 불러 받는다, PR #100 리뷰 2). 줄은 ap.log에
  if [ -f $RCREQ ] && take_rcreq; then
    aplog "관리 앱에서 무선 다시 붙이기 요청: 동글을 켜거나 블루투스와 무선 연결용 Wi-Fi를 껐다 켬"
    NX4_APP=$APP $BB setsid sh $APP/svc/reconnect.sh --now $RQ_ID </dev/null >> $APLOG 2>&1 &
  fi
  exit 0
fi

# 하위 셸 없이 이 셸에서 쓴다(그래야 끝의 한 줄 요약이 방금 구한 값 K_*를 다시 쓸 수 있다: softap.conf·연결 수·AP 판정을
# 두 번 구하지 않음). 상태 파일만 644로 만들고 umask는 되돌린다. parse_conf가 위치 인자를 바꾸지만 이 뒤에는 $1을 쓰지 않는다.
# 이 셸에서 바로 돈다. status_kv 안에 $(( ))를 넣을 때는 값이 숫자인지 먼저 확인하세요(틀린 산술은 관리 앱이 보는 상태 갱신 전체를 끝냄)
umask 022
status_kv 2>/dev/null > $STATUS.tmp && $BB chmod 644 $STATUS.tmp && $BB mv -f $STATUS.tmp $STATUS
umask 077

# 설치가 아직 진행 중이면 끝난 뒤에 한 번 더 돌도록 뒤에 남긴다(한 번에 하나만, 이번 부팅의 것만). 진행 기록은 st_collect가
# 읽어 둔 값(prog_read)을 쓴다
if [ $WAITED = 0 ] && [ -z "$ONCE" ] && [ "$P_STATE" = run ]; then
  # wait.pid도 "<pid> <boot_id>"로 쓰고 st_alive로 본다(지난 부팅의 같은 pid를 살아 있는 것으로 보지 않게)
  if ! st_alive $W/wait.pid --wait; then
    BB=$BB $BB setsid sh $APP/bin/status.sh --wait </dev/null >/dev/null 2>&1 &
    echo "$! ${BID:-$(cat ${BOOT_ID:-/proc/sys/kernel/random/boot_id} 2>/dev/null)}" > $W/wait.pid
  fi
fi
# 상태와 저장 진행은 이어서 열리는 화면(StatusActivity)이 보여 준다. 토스트는 쓰지 않는다.
# 표준출력에는 한 줄 요약을 남긴다(launch 서비스 기록·테스트용).
# 상태 파일을 쓸 때 구한 값(st_collect·st_verdict)을 다시 쓴다
a=꺼짐; [ "$K_AP" = yes ] && a=켜짐
echo "NX4 KOR: 무선 연결용 Wi-Fi $a, 카플레이 연결 ${K_CP:-0}개, 판정 $V_CODE"
exit 0
