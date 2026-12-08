#!/bin/sh
# tests/mod/statustake.sh: status.sh --take(관리 앱의 재부팅·무선 다시 붙이기·뒷좌석 버클 테스트 요청)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh statustake
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin statustake
part "k status.sh --take 요청"
mkpkg
# status.sh --take: 관리 앱이 [지금 재부팅]·[무선 다시 붙이기]를 누르면 요청 파일(앱 개인 폴더의 reboot.req·reconnect.req)을 쓰고
# 서비스 req(svc/req.sh)를 부른다(예전 [동글 켜기]의 dongle.req는 2026-12-05 [무선 다시 붙이기]에 합쳐 받지 않음). req는 status.sh --take를 한 번 돌리고 끝난다(감시자 없음, #82). 여기서는 요청마다 바로 돌린다
RW=$T/rw; rm -rf $RW; mkdir -p $RW/w $RW/bk $RW/proc
printf '#!/bin/sh\necho reboot >> %s/rbcalls\nexit 1\n' $RW > $T/bin/fakereboot; chmod +x $T/bin/fakereboot
echo "100.00 50.00" > $RW/uptime
rtake() { (env PATH=$P0 BB=$T/bin/bb APP=$TP W=$RW/w BK=$RW/bk PROG=$RW/prog NOTICE=$RW/notice BOOT_ID=$T/bootid UPTIME=$RW/uptime PROC=$RW/proc STATUS=$RW/status.txt \
   NX4_RBREQ=$RW/reboot.req RBRES=$RW/rbres NX4_REBOOT=$T/bin/fakereboot NX4_SYNC=true NX4_RB_WAIT=10 NX4_APLOG=$RW/ap.log \
   HOOKSTARTS=$RW/hook/starts HMGINST=$RW/inst NX4_DMESG=$RW/dmesg NX4_STATUS_CMD=true WIFI_SEEN=$RW/noseen SDIO=$RW/nosdio \
   NX4_RCREQ=$RW/reconnect.req RCRES=$RW/rcres WIFIASKS=$RW/nowifiasks \
   sh $TP/bin/status.sh --take) >> $RW/take.out 2>&1; echo $? > $RW/take.rc; }
rbreq() { echo "$1 $2 $3" > $RW/reboot.req.tmp; mv -f $RW/reboot.req.tmp $RW/reboot.req; rtake; }
# 요청이 없으면 아무것도 하지 않고 바로 끝난다(상태 파일도 쓰지 않음: 화면을 열 때의 launch와 따로). 판정까지 내려가면
# STATUS에 상태 파일을 쓰고 한 줄 요약을 내므로 둘 다 없어야 한다(PR #135 리뷰 2)
rtake
check "status.sh --take: 요청이 없으면 바로 끝남(reboot 안 부름, 결과·상태 파일 안 씀, 한 줄 요약 없음)" \
  '[ "$(cat $RW/take.rc)" = 0 ] && [ ! -e $RW/rbcalls ] && [ ! -e $RW/rbres ] && [ ! -e $RW/rcres ] && [ ! -e $RW/status.txt ] && [ ! -s $RW/take.out ]' || { cat $RW/take.out; ls $RW $RW/w; }
rbreq 5001 test-boot-id 95
check "status.sh --take: 이번 부팅의 새 요청(5초 전) → sync 뒤 reboot을 부름, 명령이 돌아오면 결과 code=cmd(앱은 RESET 안내), 요청 지움" \
  '[ "$(grep -c reboot $RW/rbcalls 2>/dev/null)" = 1 ] && grep -qx "id=5001" $RW/rbres && grep -qx "code=cmd" $RW/rbres && [ ! -f $RW/reboot.req ] && grep -q "관리 앱에서 재부팅 요청" $RW/ap.log'
rbreq 5002 other-boot 95
check "  지난 부팅의 요청 → reboot 안 부름, code=bad" '[ "$(grep -c reboot $RW/rbcalls)" = 1 ] && grep -qx "code=bad" $RW/rbres'
rbreq 5003 test-boot-id 30
check "  40초보다 오래된 요청 → reboot 안 부름, code=old" '[ "$(grep -c reboot $RW/rbcalls)" = 1 ] && grep -qx "code=old" $RW/rbres'
printf 'pct=40\nstate=run\nstage=x\nt=1\nboot=test-boot-id\nut=95\n' > $RW/prog
rbreq 5004 test-boot-id 95
check "  설치가 진행 중(이번 부팅 run, 마지막 기록 5초 전) → reboot 안 부름, code=install" '[ "$(grep -c reboot $RW/rbcalls)" = 1 ] && grep -qx "code=install" $RW/rbres'
# HMG-API 부팅 보호 거절(#18, HMG-API rc.6 이후). [지금 재부팅]은 새 커널 부팅이라 다음 zygote 시작의 이번 부팅 횟수는 0부터:
# starts(올린 뒤 값)가 6이면 다음 시작에, 5면 그다음 시작에 훅이 꺼진다. 그래서 5·6만 거절(code=guard). 부팅 뒤 100초
# (위 테스트까지는 HMG-API 설치 기록 $RW/inst가 없어 부팅 보호로는 막지 않았다)
rm -f $RW/prog; printf 'version 1.1.0\n' > $RW/inst; mkdir -p $RW/hook; : > $RW/hook/enable; : > $RW/dmesg
rbn() { grep -c reboot $RW/rbcalls; }
# rgset <starts> [hook/boot 내용, 없으면 파일 없음]. starts는 zygote처럼 줄바꿈 없이 쓴다
rgset() { rm -f $RW/hook/starts $RW/hook/boot; printf %s "$1" > $RW/hook/starts; [ -n "$2" ] && echo "$2" > $RW/hook/boot; return 0; }
rgset 6 "test-boot-id 1"; c0=$(rbn); rbreq 5005 test-boot-id 95
check "status.sh --take 부팅 보호: starts=6, 커널 줄 없음, 부팅 뒤 100초 → 거절(code=guard), reboot 안 부름, ap.log에 이유(300초 전)" \
  '[ "$(rbn)" = $c0 ] && grep -qx "code=guard" $RW/rbres && grep -q "재부팅 요청 거절: 부팅 뒤 100초(HMG-API 시작 확인 시각 300초 전)이고 HMG-API 부팅 보호 횟수 starts=6(켜지고 2분 안의 재부팅이 6번 이어지면" $RW/ap.log' || cat $RW/ap.log
rgset 5 "test-boot-id 1"; c0=$(rbn); rbreq 5006 test-boot-id 95
check "  starts=5(그다음 시작에 꺼짐)도 거절" '[ "$(rbn)" = $c0 ] && grep -qx "id=5006" $RW/rbres && grep -qx "code=guard" $RW/rbres'
rgset 4 "test-boot-id 1"; c0=$(rbn); rbreq 5007 test-boot-id 95
check "  starts=4면 받음(다음 시작 5·그다음 6까지 켜짐)" '[ "$(rbn)" = $((c0+1)) ] && grep -qx "code=cmd" $RW/rbres'
rgset 3 "test-boot-id 1"; c0=$(rbn); rbreq 5008 test-boot-id 95; _r3=$(rbn)
rgset 2 "test-boot-id 1"; rbreq 5009 test-boot-id 95
check "  rc.4 규칙에서 거절하던 starts=3·2는 받음" '[ "$_r3" = $((c0+1)) ] && [ "$(rbn)" = $((c0+2)) ]'
rgset 7 "test-boot-id 1"; c0=$(rbn); rbreq 5010 test-boot-id 95
check "  starts=7이고 이번 부팅에 센 기록이 있으면(파일로 보아 이번 시작이 이미 꺼짐) 막지 않음" '[ "$(rbn)" = $((c0+1)) ]'
rgset 6 "test-boot-id 4"; c0=$(rbn); rbreq 5011 test-boot-id 95
check "  커널 줄이 없어도 파일로 보아 이번 시작이 이미 꺼졌으면(이번 부팅 4번째) starts=6이어도 막지 않음" '[ "$(rbn)" = $((c0+1)) ]'
rgset 6 "other-boot 2"; c0=$(rbn); rbreq 5012 test-boot-id 95; _rob=$(rbn)
rgset 6; rbreq 5013 test-boot-id 95
check "  hook/boot가 다른 부팅 것이거나 없어도 starts=6이면 거절(다음 시작은 starts만 봄)" '[ "$_rob" = $c0 ] && [ "$(rbn)" = $c0 ] && grep -qx "id=5013" $RW/rbres && grep -qx "code=guard" $RW/rbres'
# 거절의 위쪽 끝(PR #55 리뷰 4): starts 7 이상이면 다음 시작은 거절하든 말든 꺼지므로 막지 않는다. 파일로 보아 이번 시작이 꺼졌다고
# 볼 수 없는 꼴(hook/boot가 다른 부팅 것·없음, 커널 줄 없음)로 두어, 위쪽 끝만으로 결과가 갈리게 한다
rgset 7 "other-boot 2"; c0=$(rbn); rbreq 5019 test-boot-id 95; _ro7=$(rbn)
rgset 7; rbreq 5020 test-boot-id 95
check "  hook/boot가 다른 부팅 것이거나 없고 starts=7이면 막지 않음(거절은 5·6까지)" '[ "$_ro7" = $((c0+1)) ] && [ "$(rbn)" = $((c0+2)) ] && grep -qx "id=5020" $RW/rbres && grep -qx "code=cmd" $RW/rbres'
rgset 6 "test-boot-id 1"; : > $RW/hook/disable; c0=$(rbn); rbreq 5014 test-boot-id 95; rm -f $RW/hook/disable; _rdis=$(rbn)
rm -f $RW/inst; rbreq 5015 test-boot-id 95; printf 'version 1.1.0\n' > $RW/inst
check "  hook/disable이 있거나 HMG-API가 설치돼 있지 않으면 막지 않음" '[ "$_rdis" = $((c0+1)) ] && [ "$(rbn)" = $((c0+2)) ]'
# 커널 줄이 있으면 그것을 따른다. HMG-API watcher는 "hooks on" 줄 시각 + 120초에 돌므로 그 + 15초까지 막는다(10초면 145초)
rgset 6 "test-boot-id 4"
printf '%s\n' "<6>[   10.200000] hmgapi-hook: zygote, hooks off (boot guard, starts=5, this boot 3), hmgapid, exec /system/bin/app_process.hmgapi-stock" > $RW/dmesg
c0=$(rbn); rbreq 5016 test-boot-id 95
check "  이번 부팅 커널 줄이 boot guard(이미 꺼짐)면 starts=6이어도 막지 않음" '[ "$(rbn)" = $((c0+1)) ]'
rgset 6 "test-boot-id 1"
printf '%s\n' "<6>[   10.200000] hmgapi-hook: zygote, hooks on, start 6 (this boot 1), hmgapid, exec /system/bin/app_process.hmgapi-stock" > $RW/dmesg
c0=$(rbn); rbreq 5017 test-boot-id 95
check "  커널 줄 'hooks on'(10초)이고 starts=6이면 10+120+15=145초 전(부팅 뒤 100초)에는 거절" '[ "$(rbn)" = $c0 ] && grep -qx "code=guard" $RW/rbres && grep -q "시작 확인 시각 145초 전" $RW/ap.log'
echo "150.00 50.00" > $RW/uptime; c0=$(rbn); rbreq 5018 test-boot-id 145
check "  145초가 지나면(부팅 뒤 150초) starts=6이어도 막지 않음" '[ "$(rbn)" = $((c0+1)) ]'
echo "100.00 50.00" > $RW/uptime; : > $RW/dmesg
# [무선 다시 붙이기](#122): --take가 reconnect.req를 받아 svc/reconnect.sh --now <id>를 따로(setsid) 띄운다. 이 상태 파일에는
# 프로젝션 AP 요청이 없고 이 묶음에는 동글 드라이버가 없어 reconnect.sh는 블루투스 쪽으로 가 도구를 부르지 않고 noproj로 답한다
# (도구·동글 켜기까지 가는 길은 reconnect 영역). PC에는 setsid가 없어 이 블록에서만 그대로 돌리는 가짜를 둔다
printf '#!/bin/sh\nexec "$@"\n' > $T/bin/setsid; chmod +x $T/bin/setsid
rcwait() { _k=0; until grep -qx "id=$1" $RW/rcres 2>/dev/null || [ $_k -ge 100 ]; do /bin/sleep 0.1; _k=$((_k+1)); done; }
rcreq() { echo "$1 $2 $3" > $RW/reconnect.req.tmp; mv -f $RW/reconnect.req.tmp $RW/reconnect.req; rtake; rcwait $1; }
c0=$(rbn); rcreq 7001 test-boot-id 95
check "status.sh --take: 이번 부팅의 새 [무선 다시 붙이기] 요청을 받아 reconnect.sh --now <id>를 띄움(결과 id·code·way, 요청 지움, ap.log에 줄), 재부팅은 하지 않음" \
  'grep -qx "id=7001" $RW/rcres && grep -qx "code=noproj" $RW/rcres && grep -qx "way=bt" $RW/rcres && [ ! -f $RW/reconnect.req ] && grep -q "관리 앱에서 무선 다시 붙이기 요청: 동글을 켜거나 블루투스와 무선 연결용 Wi-Fi를 껐다 켬" $RW/ap.log && grep -q "공식 무선 모드가 프로젝션 AP를 요청하지 않음" $RW/ap.log && [ "$(rbn)" = $c0 ]' || { cat $RW/rcres $RW/ap.log; }
rcreq 7002 other-boot 95
check "  [무선 다시 붙이기] 지난 부팅의 요청 → code=bad" 'grep -qx "id=7002" $RW/rcres && grep -qx "code=bad" $RW/rcres && grep -q "무선 다시 붙이기 요청 거절: 이번 부팅의 새 요청이 아님" $RW/ap.log' || cat $RW/rcres
rcreq 7003 test-boot-id 30
check "  [무선 다시 붙이기] 40초보다 오래된 요청 → code=old" 'grep -qx "id=7003" $RW/rcres && grep -qx "code=old" $RW/rcres' || cat $RW/rcres
check "  reconnect.sh --now는 busybox setsid로 따로 띄움(서비스 req를 다시 불러도 멈추지 않음, PR #135 리뷰 2: 가짜 setsid로는 가를 수 없어 코드로 봄)" \
  'grep -qF "\$BB setsid sh \$APP/svc/reconnect.sh --now" $TP/bin/status.sh'
# 예전 [동글 켜기]의 요청(dongle.req)은 2026-12-05 [무선 다시 붙이기]에 합쳐 받지 않는다. 동글 켜기는 reconnect.sh가 누른 때 고른다
check "  [동글 켜기]의 요청은 받지 않음: status.sh·lib.sh에 요청 경로(DGREQ)가 없고 --take가 dongle.sh를 직접 띄우지 않음" \
  '! grep -q DGREQ $TP/bin/status.sh $TP/svc/lib.sh && ! grep -q "setsid sh \$APP/svc/dongle.sh" $TP/bin/status.sh'
rm -f $T/bin/setsid
# 감시자는 없다(#82): status.sh에 --watch·끝 시각 파일이 남지 않고, 관리 앱은 요청 뒤 서비스 req를 부른다
check "  감시자 없음: status.sh에 --watch 인자·끝 시각 파일이 없고 서비스 req(svc/req.sh)는 status.sh --take를 돌림, 관리 앱은 요청 파일을 쓴 뒤 서비스 req를 부르고 감시자 파일을 보지 않음" \
  '! grep -q "= --watch" $TP/bin/status.sh && ! grep -qE "WATCHF|watch\.until|watch-?txt" $TP/bin/status.sh && grep -q "^exec sh \$NX4_APP/bin/status.sh --take$" $TP/svc/req.sh && grep -q "svcStart(\"req\")" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && ! grep -qE "WATCHF|nx4-kor-watch" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java'
# 뒷좌석 버클 테스트(#127, 2026-12-08 사용자 요청): --take가 belt.req를 받아 공개 파일(644)에 값을 쓰고 훅이 다시 읽게 내용 없는 방송을 보낸다(가짜 am)
printf '#!/bin/sh\necho "$*" >> %s/amcalls\nexit ${AMRC:-0}\n' $RW > $T/bin/fakeam; chmod +x $T/bin/fakeam
breq() { echo "$1 $2 $3 $4" > $RW/belt.req.tmp; mv -f $RW/belt.req.tmp $RW/belt.req
  (export NX4_BTREQ=$RW/belt.req BTPUB=$RW/pub/nx4-kor-belt.txt NX4_AM=$T/bin/fakeam; rtake); }
mkdir -p $RW/pub; c0=$(rbn); : > $RW/amcalls
breq 8001 test-boot-id 95 1
check "status.sh --take 뒷좌석 버클 테스트: 체결(1) 요청을 받아 공개 파일(644)에 belt=1·id, 방송 한 번, 요청 지움, ap.log에 줄, 재부팅 안 함" \
  'grep -qx "belt=1" $RW/pub/nx4-kor-belt.txt && grep -qx "id=8001" $RW/pub/nx4-kor-belt.txt && [ "$(ls -l $RW/pub/nx4-kor-belt.txt | cut -c1-10)" = "-rw-r--r--" ] && [ "$(cat $RW/amcalls)" = "broadcast -a io.github.jayparklab.nx4kor.BELT_TEST" ] && [ ! -f $RW/belt.req ] && [ ! -f $RW/pub/nx4-kor-belt.txt.tmp ] && grep -q "관리 앱에서 뒷좌석 버클 테스트 값: 체결(1). 텔레매틱스 서비스가 읽는 뒷좌석 버클 3개 값을 바꿈(재부팅해도 끌 때까지 남음)" $RW/ap.log && [ "$(rbn)" = $c0 ]' || { ls -l $RW/pub; cat $RW/amcalls $RW/ap.log; }
breq 8002 test-boot-id 95 0
breq 8003 test-boot-id 95 off
check "  미체결(0)·끔(off)도 받음(끔은 belt=off로 남겨 앱이 지금 값을 읽음), 방송은 바꿀 때마다" \
  'grep -qx "belt=off" $RW/pub/nx4-kor-belt.txt && grep -qx "id=8003" $RW/pub/nx4-kor-belt.txt && [ "$(grep -c BELT_TEST $RW/amcalls)" = 3 ] && grep -q "뒷좌석 버클 테스트 값: 미체결(0)" $RW/ap.log && grep -q "뒷좌석 버클 테스트 값: 끔(순정 값)" $RW/ap.log' || cat $RW/ap.log
breq 8004 test-boot-id 95 2
breq 8005 other-boot 95 1
breq 8006 test-boot-id 30 1
check "  모르는 값·지난 부팅·40초보다 오래됨은 받지 않음(파일·방송 그대로, ap.log에 이유)" \
  'grep -qx "belt=off" $RW/pub/nx4-kor-belt.txt && grep -qx "id=8003" $RW/pub/nx4-kor-belt.txt && [ "$(grep -c BELT_TEST $RW/amcalls)" = 3 ] && grep -q "뒷좌석 버클 테스트 요청 거절: 모르는 값(2)" $RW/ap.log && grep -q "뒷좌석 버클 테스트 요청 거절: 이번 부팅의 새 요청이 아님" $RW/ap.log && grep -q "뒷좌석 버클 테스트 요청 거절: 오래된 요청(70초)" $RW/ap.log && [ ! -f $RW/belt.req ]' || cat $RW/ap.log
(export AMRC=1; breq 8007 test-boot-id 95 1)
check "  방송을 보내지 못해도 파일은 씀(HSCAN을 쓰는 프로세스가 다시 뜰 때 읽음), ap.log에 그렇다고" \
  'grep -qx "belt=1" $RW/pub/nx4-kor-belt.txt && grep -q "뒷좌석 버클 테스트 값: 체결(1). 파일은 썼지만 방송을 보내지 못함" $RW/ap.log' || cat $RW/ap.log
rm -rf $RW/pub
breq 8008 test-boot-id 95 0
check "  공개 폴더가 없어 쓰지 못하면 방송 없이 ap.log에 한 줄" \
  '[ ! -e $RW/pub ] && [ "$(grep -c BELT_TEST $RW/amcalls)" = 4 ] && grep -q "뒷좌석 버클 테스트 값을 쓰지 못함" $RW/ap.log' || cat $RW/ap.log
area_end
