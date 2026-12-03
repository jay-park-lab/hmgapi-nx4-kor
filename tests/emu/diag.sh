#!/bin/sh
# USB 진단 기록 화면 테스트용으로 root 진단 서비스(svc/diag.sh)를 흉내 낸다. adb root가 되어 있어야 한다.
#   sh tests/emu/diag.sh off                       앱의 진단 요청(diag.req)과 결과 파일을 지운다
#   sh tests/emu/diag.sh start                     이번 부팅의 진단 요청(새 번호)과 1단계 결과를 넣는다. 그 뒤 [USB 진단 기록 모으기]를
#                                                  누르면 새로 시작하지 않고(HMG-API가 없어 실패함) 이 요청을 이어 보인다
#   sh tests/emu/diag.sh step <단계> <%> [문구]     모으는 중 결과(running)
#   sh tests/emu/diag.sh done|partial [걸린 초]     끝남. 저장한 폴더는 NX4/diag/20261203-120000
#   sh tests/emu/diag.sh error <단계> <%> [문구]    멈춤
# 결과 파일 형식은 mod/svc/diag.sh publish(첫 줄 "<번호> <상태> <문구>", 그 아래 pct=·step=·took=). 방법은 docs/emulator-test.md.
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/scripts/local-env.sh"
nx4_env "$B"
nx4_need ANDROID_HOME "Android SDK 위치"
ADB=$ANDROID_HOME/platform-tools/adb
PKG=io.github.jayparklab.nx4kor
APPD=/data/data/$PKG
RES=/data/hmgapi/public/nx4-kor-diag.txt
D=$(mktemp -d)
trap 'rm -rf "$D"' EXIT
BOOT=$($ADB shell cat /proc/sys/kernel/random/boot_id | tr -d '\r')
UP=$($ADB shell cat /proc/uptime | tr -d '\r' | cut -d' ' -f1)
# 결과 파일을 쓴다: put <상태 문구> <%> <단계> [걸린 초]
put() {
  ID=$($ADB shell cat $APPD/files/diag.req 2>/dev/null | tr -d '\r' | head -n 1)
  [ -n "$ID" ] || { echo "앱의 진단 요청(diag.req)이 없습니다. 먼저 sh tests/emu/diag.sh start" >&2; exit 1; }
  { echo "$ID $1"; echo "pct=$2"; echo "step=$3/8"; [ -z "$4" ] || echo "took=$4"; } > $D/r
  $ADB shell mkdir -p ${RES%/*}
  $ADB shell chmod 755 /data/hmgapi ${RES%/*}
  $ADB push $D/r /data/local/tmp/nx4-kor-diag.tmp >/dev/null 2>&1
  $ADB shell mv /data/local/tmp/nx4-kor-diag.tmp $RES
  $ADB shell chmod 644 $RES
  echo "$(head -n 1 $D/r) (pct=$2 step=$3/8${4:+ took=$4})"
}
case $1 in
  off)
    $ADB shell rm -f $APPD/files/diag.req $RES
    echo "diag off" ;;
  start)
    # 앱 폴더의 파일은 앱 uid로 둔다(앱이 다음 요청을 덮어쓸 수 있게)
    OWN=$($ADB shell stat -c %u:%g $APPD | tr -d '\r')
    [ -n "$OWN" ] || { echo "앱이 설치되어 있지 않습니다($APPD)" >&2; exit 1; }
    ID=$(date +%s)
    MS=$(echo "$UP" | awk '{ printf "%d", $1 * 1000 }')
    printf '%s\n%s %s\n' "$ID" "$BOOT" "$MS" > $D/q
    $ADB shell mkdir -p $APPD/files
    $ADB push $D/q /data/local/tmp/nx4-kor-diag.req >/dev/null 2>&1
    $ADB shell mv /data/local/tmp/nx4-kor-diag.req $APPD/files/diag.req
    $ADB shell chown "$OWN" $APPD/files $APPD/files/diag.req
    $ADB shell chmod 600 $APPD/files/diag.req
    echo "req: $ID $BOOT $MS"
    put "running USB를 확인하고 있습니다." 0 1 0 ;;
  step)
    [ -n "$3" ] || { echo "sh diag.sh step <단계> <%> [문구]" >&2; exit 2; }
    put "running ${4:-USB에 저장하고 있습니다.}" "$3" "$2" ;;
  done|partial)
    put "$1 NX4/diag/20261203-120000" 100 8 "${2:-42}" ;;
  error)
    [ -n "$3" ] || { echo "sh diag.sh error <단계> <%> [문구]" >&2; exit 2; }
    put "error ${4:-저장하는 도중에 USB가 빠졌습니다. USB를 다시 꽂고, 끝날 때까지 빼지 말고 다시 눌러 주세요.}" "$3" "$2" 30 ;;
  *) echo "sh diag.sh off | start | step <단계> <%> [문구] | done|partial [초] | error <단계> <%> [문구]" >&2; exit 2 ;;
esac
