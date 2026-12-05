#!/bin/sh
# tests/mod/status.sh: preun.sh와 status.sh 판정·nochip.sh·부팅 보호·--take(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh status
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin status
part "g preun.sh"
# --- 진짜 스크립트: preun.sh·status.sh(svc/lib.sh) ---
mkpkg
pureset; prun NX4_UPDATE=1
check "preun.sh: NX4_UPDATE=1이면 작업 폴더·상태 안내를 지우고 끝남, 진행 기록(설치기가 씀)·알림은 둠, HMG-API를 부르지 않음" \
  '[ "$(cat $T/pu.rc)" = 0 ] && grep -q "NX4 KOR 업데이트: 이전 판 정리" $T/pu.out && [ ! -d $T/uw ] && [ ! -f $T/uhint ] && [ -f $T/uprog ] && [ -f $T/unotice ] && [ -f $T/unochip ] && ! grep -q "^hmgapid" $T/calls' || cat $T/pu.out
# preun.sh: 관리 앱이 띄운 감시자(status.sh --watch)를 멈춘다. 명령줄은 가짜 /proc의 cmdline(NUL로 나눔)으로 본다
# (멈출 프로세스는 하위 셸에서 띄워 이 셸의 작업으로 남지 않게 한다: 멈추면 바로 거둬져 kill -0이 실패한다)
pureset; (sleep 20 >/dev/null 2>&1 & echo $! > $T/slp.pid); SLP=$(cat $T/slp.pid)
mkdir -p $T/uproc/$SLP; printf 'sh\0/data/hmgapi/mods/nx4-kor/bin/status.sh\0--watch\0' > $T/uproc/$SLP/cmdline
echo "$SLP test-boot-id" > $T/uw/watch.pid; prun NX4_UPDATE=1 PROC=$T/uproc
_k=0; while kill -0 $SLP 2>/dev/null && [ $_k -lt 30 ]; do /bin/sleep 0.1; _k=$((_k+1)); done
check "  감시자(watch.pid의 status.sh)를 멈춤" '! kill -0 $SLP 2>/dev/null' || { kill $SLP 2>/dev/null; cat $T/pu.out; }
rm -rf $T/uproc $T/slp.pid
# preun.sh: 삭제 → HMG-API에서 이 모드를 뺀다(engine remove). 이 모드는 시스템 파일을 바꾸지 않아 계획·적용은 하지 않는다
# (앱·서비스는 HMG-API가 목록을 다시 써서 내림). 진행 기록·알림·재부팅 결과도 지운다
pureset; prun
check "preun.sh: 삭제면 engine remove nx4-kor만(계획·적용 없음), 진행 기록·알림·재부팅 결과 지움, 끝 문구" \
  '[ "$(cat $T/pu.rc)" = 0 ] && grep -qx "hmgapid engine remove nx4-kor" $T/calls && ! grep -q "engine plan" $T/calls && ! grep -q "engine apply" $T/calls && [ ! -f $T/uprog ] && [ ! -f $T/unotice ] && [ ! -f $T/urbres ] && [ ! -f $T/unochip ] && grep -q "HMG-API에서 이 모드를 지움" $T/pu.out && grep -qx "NX4 KOR를 지웠습니다." $T/pu.out' || cat $T/pu.out
pureset; rm -f $T/uh/mods/nx4-kor/mod.json; prun
check "  HMG-API에 이 모드가 없으면(이미 지워짐) HMG-API에서 지우지 않음" '! grep -q "engine remove" $T/calls && grep -q "이미 지워짐" $T/pu.out' || cat $T/pu.out
# preun.sh: HMG-API를 먼저 지웠으면(hmgapid 명령도 installed.txt도 없음) HMG-API를 부르지 않고 끝까지 감
mkdir -p $T/bin2; for b in $T/bin/*; do [ "${b##*/}" = hmgapid ] || cp $b $T/bin2/; done
P2=$T/bin2:/usr/bin:/bin:/usr/sbin:/sbin
sed "s#^export PATH=.*#export PATH=$P2#" $PKG/scripts/preun.sh > $TP/scripts/preun.sh
sed "s#^export PATH=.*#export PATH=$P2#" $PKG/svc/lib.sh > $TP/svc/lib.sh
pureset; rm -f $T/uh/installed.txt
prun PATH=$P2 BB_SYS=$T/bin2/bb
check "preun.sh: HMG-API를 먼저 지웠으면 HMG-API를 부르지 않고 작업 파일을 지우고 끝냄" \
  '! grep -q "^hmgapid" $T/calls && grep -q "HMG-API가 먼저 지워져 있음" $T/pu.out && [ ! -d $T/uw ] && [ ! -f $T/uprog ] && [ "$(cat $T/pu.rc)" = 0 ]' || cat $T/pu.out
sed "s#^export PATH=.*#export PATH=$P0#" $PKG/scripts/preun.sh > $TP/scripts/preun.sh
sed "s#^export PATH=.*#export PATH=$P0#" $PKG/svc/lib.sh > $TP/svc/lib.sh

part "h status.sh 판정"
# --- status.sh: 판정(상태 파일). 2.1.0: HMG-API + 공식 무선 모드(wireless-carplay-aa) + 이 모드 ---
mkstatus
streset; stsh
check "status.sh: 준비된 차 → verdict=ready(수준 0), 공식 모드·훅·프로젝션 AP 값, 요약 '무선 Wi-Fi: 켜짐(HMG-API)'" \
  '[ "$(sv verdict)" = ready ] && [ "$(sv verdict_lv)" = 0 ] && [ "$(sv wm)" = yes ] && [ "$(sv wm_ver)" = 2.2.0 ] && [ "$(sv wm_on)" = yes ] && [ "$(sv wm_hooks)" = on ] && [ "$(sv hooks)" = on ] && [ "$(sv hookmap)" = verified ] && [ "$(sv proj)" = yes ] && [ "$(sv ap_boot)" = yes ] && [ "$(sv ap)" = yes ] && [ "$(sv ap_mode)" = projection ] && [ "$(sv chip)" = yes ] && [ "$(sv feat_hotspot)" = yes ] && [ "$(sv s2)" = "무선 Wi-Fi: 켜짐(HMG-API)" ] && [ "$(sv pkgver)" = "$V" ]' || cat $T/st.out $T/status.txt
check "  상태 파일·한 줄 요약에 SSID·비밀번호가 없고, 2.0.x 키(우리 핫스팟·합친 무선 모드)가 없음, 한 줄 요약에 판정 코드" \
  '! grep -qE "CarPlayNX4|SECRETPW|NX4 Hotspot" $T/status.txt $T/st.out && ! grep -qE "^(our_ap|our_dhcp|stock_ssid|stock_seen|applied|oldmod|mod_on|mod_hooks|nowlan|softap_strings|ssid_len|pass_len)=" $T/status.txt && grep -qx "NX4 KOR: 무선 연결용 Wi-Fi 켜짐, 카플레이 연결 0개, 판정 ready" $T/st.out' || cat $T/st.out
_rcrd=$(sv rc_btn)
# #82: 관리 앱을 열 때의 부하. 판정 한 번에 ps는 한 번(lib.sh ps_snap), 순정 기능은 관리 앱이 넘긴 이번 부팅 목록(files/features.txt)이
# 있으면 그것을 쓰고 pm list features(Dalvik VM을 띄움)를 부르지 않음. 가짜 bb로 busybox 명령 이름을 센다
printf '#!/bin/sh\necho "$1" >> %s/bbcalls\nexec %s/bin/bb "$@"\n' $T $T > $T/bin/bbcount; chmod +x $T/bin/bbcount
streset; rm -f $T/bbcalls $T/calls; stsh BB=$T/bin/bbcount
check "status.sh(#82): 판정 한 번에 ps는 한 번, 관리 앱이 넘긴 기능 목록이 없으면 pm list features로 봄(feat_src=pm)" \
  '[ "$(grep -cx ps $T/bbcalls)" = 1 ] && [ "$(grep -c "^pm list features" $T/calls)" = 1 ] && [ "$(sv feat_src)" = pm ] && [ "$(sv verdict)" = ready ]' || { sort $T/bbcalls | uniq -c; cat $T/st.out; }
streset; { echo "boot=$(cat $T/bootid)"; cat $T/features; } > $T/sfeats; rm -f $T/features $T/calls; stsh NX4_FEATS=$T/sfeats
check "  이번 부팅의 관리 앱 목록(boot=<이번 부팅 id>)이 있으면 그것을 쓰고 pm을 부르지 않음(feat_src=app), 판정 그대로" \
  '! grep -q "^pm list features" $T/calls 2>/dev/null && [ "$(sv feat_src)" = app ] && [ "$(sv feat_hotspot)" = yes ] && [ "$(sv verdict)" = ready ]' || cat $T/st.out $T/status.txt
streset; { echo "boot=other-boot"; cat $T/features; } > $T/sfeats; rm -f $T/calls; stsh NX4_FEATS=$T/sfeats; _fo=$(sv feat_src)
echo "boot=$(cat $T/bootid)" > $T/sfeats; rm -f $T/calls; stsh NX4_FEATS=$T/sfeats; _fe=$(sv feat_src)
{ cat $T/features; echo "boot=$(cat $T/bootid)"; } > $T/sfeats; stsh NX4_FEATS=$T/sfeats
check "  관리 앱 목록이 지난 부팅 것이거나, 기능 줄이 없거나, 첫 줄이 boot=가 아니면 pm으로 봄" \
  '[ "$_fo" = pm ] && [ "$_fe" = pm ] && [ "$(sv feat_src)" = pm ] && grep -q "^pm list features" $T/calls && [ "$(sv verdict)" = ready ]' || cat $T/st.out
# 400줄을 넘는 관리 앱 목록은 잘라 쓰지 않고 pm으로 본다(PR #135 리뷰 1). 진짜 기능 셋을 맨 뒤에 둔다: 400줄(boot 줄과 기능 399개)이면
# 끝까지 읽어 쓰고, 401줄이면 잘린 쪽에 순정 핫스팟 기능이 들어 잘라 쓰면 feat_hotspot=no가 됨
sfeat400() { echo "boot=$(cat $T/bootid)"; _i=0; while [ $_i -lt $1 ]; do echo "feature:test.fake.$_i"; _i=$((_i+1)); done; cat $T/features; }
streset; sfeat400 396 > $T/sfeats; rm -f $T/calls; stsh NX4_FEATS=$T/sfeats; _f400=$(sv feat_src); _h400=$(sv feat_hotspot)
sfeat400 397 > $T/sfeats; rm -f $T/calls; stsh NX4_FEATS=$T/sfeats
check "  관리 앱 목록이 400줄이면 끝까지 읽어 씀(feat_src=app), 400줄을 넘으면 잘라 쓰지 않고 pm으로 봄(판정 그대로)" \
  '[ "$_f400" = app ] && [ "$_h400" = yes ] && [ "$(sv feat_src)" = pm ] && grep -q "^pm list features" $T/calls && [ "$(sv feat_hotspot)" = yes ] && [ "$(sv verdict)" = ready ]' || cat $T/st.out $T/status.txt
rm -f $T/sfeats $T/bbcalls
# #71: 이 모드의 한국 카플레이 길안내(훅·설정). 판정은 바꾸지 않는다
streset; stsh
check "status.sh(#71): 이 모드의 훅이 켜졌으면 kor_hooks=on, 설정 파일이 없으면 kor_tbt=on·kor_tbt_log=off(기본), 판정 그대로" \
  '[ "$(sv kor_hooks)" = on ] && [ -z "$(sv kor_hooks_why)" ] && [ "$(sv kor_tbt)" = on ] && [ "$(sv kor_tbt_log)" = off ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
check "  설정 파일이 없을 때의 값이 mod/settings.json의 기본과 같음(기본을 바꾸면 status.sh도, PR #83 리뷰 6)" \
  'python3 -c "import json,sys; d={x[\"key\"]: x[\"default\"] for x in json.load(open(sys.argv[1]))[\"settings\"]}; v=dict(l.rstrip(\"\\n\").split(\"=\",1) for l in open(sys.argv[2]) if \"=\" in l); assert v[\"kor_tbt\"]==(\"on\" if d[\"kor_tbt\"] else \"off\") and v[\"kor_tbt_log\"]==(\"on\" if d[\"kor_tbt_log\"] else \"off\"), (d, v[\"kor_tbt\"], v[\"kor_tbt_log\"])" $PKG/settings.json $T/status.txt'
streset; printf '{"kor_tbt": false, "kor_tbt_log": true}\n' > $SH/settings/nx4-kor.json; stsh
check "  HMG-API에 저장된 설정을 읽음(kor_tbt 끔 → off, kor_tbt_log 켬 → on)" '[ "$(sv kor_tbt)" = off ] && [ "$(sv kor_tbt_log)" = on ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
streset; printf '{"kor_tbt_log": false, "kor_tbt": true}\n' > $SH/settings/nx4-kor.json; stsh
check "  kor_tbt 켬·kor_tbt_log 끔 저장(키 차례가 달라도) → on·off" '[ "$(sv kor_tbt)" = on ] && [ "$(sv kor_tbt_log)" = off ]' || cat $T/status.txt
streset; printf '%s\n' "x I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" "x I/HMG-API: mods: loaded wireless-carplay-aa 2.2.0" \
  "x I/HMG-API: mods: nx4-kor not loaded: hook point framework.navigation_cluster.update_lane_info isn't mapped on this car (none): its hooks are off here, its other parts still apply" > $T/shlog/log.log; stsh
check "  이 모드의 훅이 안 켜졌으면 kor_hooks=off와 이유(HMG-API 영문 그대로), 공식 모드는 on, 판정 그대로" \
  '[ "$(sv kor_hooks)" = off ] && [ "$(sv kor_hooks_why)" = "hook point framework.navigation_cluster.update_lane_info isn'"'"'t mapped on this car (none): its hooks are off here, its other parts still apply" ] && [ "$(sv wm_hooks)" = on ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
# PR #83 리뷰 3: 이번 부팅에 HMG-API 훅이 꺼졌으면("mods:" 줄 없음) 지난 부팅(log.log.1)의 "loaded"를 쓰지 않는다
streset; printf '%s\n' "x I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" "x I/HMG-API: mods: loaded wireless-carplay-aa 2.2.0" "x I/HMG-API: mods: loaded nx4-kor $V" > $T/shlog/log.log.1
printf '%s\n' "x I/HMG-API: hook map: none for hyundai/nx4/kor/260902, hooks off" > $T/shlog/log.log; stsh
check "  이번 부팅에 HMG-API 훅이 꺼졌으면 지난 부팅의 loaded가 남지 않음(kor_hooks·wm_hooks 빈 값), 판정 hooksoff" \
  '[ -z "$(sv kor_hooks)" ] && [ -z "$(sv wm_hooks)" ] && [ "$(sv hooks)" = off ] && [ "$(sv verdict)" = hooksoff ]' || cat $T/status.txt
streset; printf '%s\n' "x I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" "x I/HMG-API: mods: loaded wireless-carplay-aa 2.2.0" > $T/shlog/log.log; stsh
check "  이 모드의 줄이 없으면 kor_hooks 빈 값(관리 앱은 '-')" '[ -z "$(sv kor_hooks)" ] && grep -qx "kor_hooks=" $T/status.txt' || cat $T/status.txt
streset; stsh FAKE_PROD=DEPEHEV.KOR.0000.V039.001.260902
check "status.sh: NX4가 아니면 verdict=nocar, verdict_end=yes" '[ "$(sv verdict)" = nocar ] && [ "$(sv verdict_end)" = yes ] && [ "$(sv tested)" = no ]'
check "status.sh: 상태 파일과 한 줄 요약에 NEMESIS·Korea Projection·제보 문구 없음" '! grep -qE "NEMESIS|Korea Projection|제보|QR" $T/status.txt $T/st.out'
streset; rm -f $T/sinst; stsh
check "status.sh: HMG-API가 없으면 verdict=nohmgapi(1.1.0 이상을 먼저)" '[ "$(sv verdict)" = nohmgapi ] && grep -q "1.1.0 이상" $T/status.txt'
streset; printf 'version 1.1.0-rc.7\n' > $T/sinst; stsh
check "status.sh: HMG-API 1.1.0-rc.7(2.0.x가 받던 판)은 rc 꼬리까지 비교해 verdict=oldhmgapi" '[ "$(sv verdict)" = oldhmgapi ] && grep -q "1.1.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; printf 'version 1.1.0-rc.8\n' > $T/sinst; stsh
check "  1.1.0-rc.8(2.1.0이 받던 판, NEMESIS 1.17에서 지우면 위험 Open-HMG/HMG-API#397)도 verdict=oldhmgapi" '[ "$(sv verdict)" = oldhmgapi ] && grep -q "1.1.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; printf 'version 1.1.0-rc.9\n' > $T/sinst; stsh
check "  1.1.0-rc.9(FORCE로 설치한 NEMESIS 1.17 차를 올리면 위험, rc.10이 고침)도 verdict=oldhmgapi(rc.9 < 1.1.0)" '[ "$(sv verdict)" = oldhmgapi ] && grep -q "1.1.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; printf 'version 1.1.0-rc.10\n' > $T/sinst; stsh
check "  1.1.0-rc.10(정식판과 같은 코드지만 2.2.0부터 정식판이 최소 판)도 verdict=oldhmgapi(rc.10 < 1.1.0)" '[ "$(sv verdict)" = oldhmgapi ] && grep -q "1.1.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; printf 'version 1.1.0\n' > $T/sinst; stsh
check "  1.1.0(정식판)은 지원(ready)" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
streset; printf 'version 1.1.1\n' > $T/sinst; stsh
check "  1.1.1은 지원(ready)" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
# 설치 진행 기록(USB 설치기가 지금 형식 그대로 씀): 이번 부팅 것만
spr() { printf 'pct=%s\nstate=%s\nstage=%s\nstart=1\nt=2\nboot=%s\nstep=\nust=1\nut=95\n' "$1" "$2" "$3" "${4:-test-boot-id}" > $T/sprog; }
streset; spr 40 run "map을 확인하는 중입니다"; stsh
check "status.sh: 이번 부팅 진행 기록 state=run → verdict=installing" '[ "$(sv verdict)" = installing ] && [ "$(sv s1)" = "설치: 진행 중" ] && [ "$(sv state)" = run ]'
streset; spr 100 reboot "무선 카플레이 설정을 마쳤습니다. [지금 재부팅]을 눌러 내비를 재부팅해 주세요."; stsh
check "  state=reboot → verdict=reboot(재부팅 안내, 노랑), '3분 후' 없이 [지금 재부팅]을 누르라고 함" '[ "$(sv verdict)" = reboot ] && [ "$(sv verdict_lv)" = 1 ] && [ "$(sv s1)" = "설치: 재부팅 필요" ] && [ "$(sv verdict_msg)" = "[지금 재부팅]을 눌러 내비를 재부팅해 주세요." ]' || cat $T/status.txt
streset; spr 100 fail "이 차의 map을 확인하지 못했습니다(설치기 기록을 보세요)."; stsh
check "  state=fail → verdict=failed, 설치기가 쓴 이유 문장이 판정 문구(빨강)" '[ "$(sv verdict)" = failed ] && [ "$(sv verdict_lv)" = 2 ] && [ "$(sv verdict_msg)" = "이 차의 map을 확인하지 못했습니다(설치기 기록을 보세요)." ]' || cat $T/status.txt
streset; spr 100 fail "지난 부팅의 실패" other-boot; stsh
check "  지난 부팅의 진행 기록은 보지 않음(ready)" '[ "$(sv verdict)" = ready ]'
# 공식 무선 모드(requires로 걸지 않으므로 없거나 꺼진 것을 관리 앱이 알림)
streset; rm -rf $SH/mods/wireless-carplay-aa; stsh
check "status.sh: 공식 무선 모드가 없으면 verdict=nowireless(USB 설치기로 다시 설치), wm=no" '[ "$(sv verdict)" = nowireless ] && [ "$(sv wm)" = no ] && [ "$(sv verdict_lv)" = 2 ] && grep -q "USB 설치기로 다시 설치" $T/status.txt' || cat $T/status.txt
streset; : > $SH/mods/wireless-carplay-aa/.disabled; stsh
check "  HMG-API 앱에서 꺼 두었으면 verdict=wirelessoff, wm_on=no" '[ "$(sv verdict)" = wirelessoff ] && [ "$(sv wm_on)" = no ]'
streset; sed 's/"2.2.0"/"2.2.0-rc.5"/' $SH/mods/wireless-carplay-aa/mod.json > $T/wmj; mv $T/wmj $SH/mods/wireless-carplay-aa/mod.json; stsh
check "  판이 2.2.0보다 낮으면 verdict=oldwireless(그 판과 최소 판)" '[ "$(sv verdict)" = oldwireless ] && grep -q "2.2.0-rc.5" $T/status.txt && grep -q "2.2.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; sed 's/"2.2.0"/"2.2.0-rc.9"/' $SH/mods/wireless-carplay-aa/mod.json > $T/wmj; mv $T/wmj $SH/mods/wireless-carplay-aa/mod.json; stsh
check "  2.2.0-rc.9(정식판과 같은 코드지만 정식판이 최소 판)도 verdict=oldwireless(rc.9 < 2.2.0)" '[ "$(sv verdict)" = oldwireless ] && grep -q "2.2.0-rc.9" $T/status.txt && grep -q "2.2.0 이상으로" $T/status.txt' || cat $T/status.txt
streset; sed 's/"2.2.0"/"2.2.1"/' $SH/mods/wireless-carplay-aa/mod.json > $T/wmj; mv $T/wmj $SH/mods/wireless-carplay-aa/mod.json; stsh
check "  2.2.1은 지원(ready)" '[ "$(sv verdict)" = ready ] && [ "$(sv wm_ver)" = 2.2.1 ]'
# HMG-API 훅·map(마지막 부팅 기록)
streset; printf '%s\n' "x I/HMG-API: hook map: none for hyundai/nx4/kor/260902, hooks off" > $T/shlog/log.log; stsh
check "status.sh: map이 없어 훅이 꺼졌으면 verdict=hooksoff, USB 설치기를 다시 실행하라고 안내" '[ "$(sv verdict)" = hooksoff ] && [ "$(sv hookmap)" = none ] && grep -q "USB 설치기를 다시 실행" $T/status.txt' || cat $T/status.txt
# 공식 모드의 훅: 같은 지점을 replace하는 다른 모드와 겹침(#17)과 그 밖의 이유
streset; printf '%s\n' "x I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" \
  "x I/HMG-API: mods: wireless-carplay-aa not loaded: conflict: wireless-carplay-aa 2.2.0 and kr-tbt 1.0.0 both replace framework.navigation_cluster.update_tbt_info; turn one of them off" > $T/shlog/log.log; stsh
check "status.sh: 공식 모드가 다른 모드와 훅이 겹쳐 꺼졌으면 verdict=wmhooksoff, 겹치는 모드를 끄라고 안내" '[ "$(sv verdict)" = wmhooksoff ] && [ "$(sv wm_hooks)" = off ] && grep -q "겹치는 모드를 끈" $T/status.txt' || cat $T/status.txt
streset; printf '%s\n' "x I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" "x I/HMG-API: mods: wireless-carplay-aa not loaded: hook point dipo.carplay.session_created isn't in this car's map" > $T/shlog/log.log; stsh
check "  그 밖의 이유면 HMG-API 앱의 Mods에서 이유를 보라고 안내" '[ "$(sv verdict)" = wmhooksoff ] && grep -q "Mods에서 이유를" $T/status.txt' || cat $T/status.txt
streset; printf '{"bridge": false}\n' > $SH/settings/wireless-carplay-aa.json; stsh
check "status.sh: 공식 모드 설정의 Wireless CarPlay(bridge)가 꺼졌으면 verdict=bridgeoff" '[ "$(sv verdict)" = bridgeoff ] && [ "$(sv bridge)" = off ]'
streset; echo feature:com.hkmc.software.wifihotspot > $T/features; stsh
check "status.sh: 무선 카플레이 기능이 아직 꺼져 있으면 verdict=nofeat" '[ "$(sv verdict)" = nofeat ] && [ "$(sv feat_carplay)" = no ]'
streset; echo "home" > $SH/state/wifi.txt; stsh
check "status.sh: HMG-API에 공식 모드의 프로젝션 AP 요청이 없으면 verdict=noproj" '[ "$(sv verdict)" = noproj ] && [ "$(sv proj)" = no ]'
_rcnp=$(sv rc_btn)
# 연결: wlan0 주소(IPv6)의 7000번 포트 ESTABLISHED 하나
streset; echo "fe800000000000000000000000000001 03 40 20 80 wlan0" > $T/procnet/if_inet6
echo "  0: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C350 01 00000000:00000000 00:00000000 00000000 0 0 1" > $T/procnet/tcp6
noap; stsh
check "status.sh: 무선 카플레이가 연결돼 있으면(AP 판정보다 앞) verdict=connected, 요약 '카플레이 1대 연결됨'" '[ "$(sv verdict)" = connected ] && [ "$(sv cp_conn)" = 1 ] && [ "$(sv s3)" = "폰 연결: 카플레이 1대 연결됨" ]' || cat $T/st.out $T/status.txt
# 순정(netd)이 아닌 hostapd: 부모가 netd가 아님
streset; echo "77 (fooapd) S 1 77" > $T/sproc/99/stat; stsh
check "status.sh: 순정이 아닌 hostapd(다른 Wi-Fi 패키지)가 돌면 verdict=otherwifi, other_ap=yes" '[ "$(sv verdict)" = otherwifi ] && [ "$(sv other_ap)" = yes ] && [ "$(sv s2)" = "무선 Wi-Fi: 다른 패키지가 씀" ]' || cat $T/status.txt
_rcow=$(sv rc_btn); _rcop=$(sv proj)
streset; printf 'interface=wlan0\nssid=NX4 Hotspot\n' > $T/hapd.conf; stsh
check "status.sh: AP가 일반 핫스팟 SSID(S1)로 떠 있으면 verdict=aphotspot, ap_mode=hotspot" '[ "$(sv verdict)" = aphotspot ] && [ "$(sv ap_mode)" = hotspot ] && [ "$(sv verdict_lv)" = 1 ]' || cat $T/status.txt
streset; echo "555 wifi 0:00 /system/bin/wpa_supplicant -iwlan0 -Dnl80211" > $T/ps.out; stsh
check "status.sh: AP 없이 Wi-Fi 클라이언트가 돌면 verdict=wificlient" '[ "$(sv verdict)" = wificlient ] && [ "$(sv wpa)" = yes ] && [ "$(sv ap)" = no ]' || cat $T/status.txt
# Wi-Fi 부품이 없는 차(2026-11-23 NX4HEV 260902): 순정 핫스팟 기능은 켜졌는데 칩이 SDIO에 한 번도 안 보였고, wlan0이 없고,
# HMG-API가 이번 부팅에 AP를 띄우지 못함(ap.fail만). 부팅 뒤 5분(AP_WAIT) 전에는 지기가 다시 시도하는 중이라 "켜는 중"(PR #50 리뷰 3)
streset; noap; rm -f $T/wifiseen $SH/wifi/ap.boot; cat $T/bootid > $SH/wifi/ap.fail; stsh
check "status.sh: Wi-Fi 부품이 없어 보여도 부팅 뒤 5분 전(100초)이면 verdict=apwait(부품 없음으로 굳히지 않음)" '[ "$(sv verdict)" = apwait ] && [ "$(sv ap_fail)" = yes ]' || cat $T/status.txt
echo "400.00 50.00" > $T/suptime; stsh
check "  5분이 지나면(400초) verdict=nowifipart(노랑, 동글), '안 됨'으로 끝내지 않음, 요약 '부품 없음(USB 동글 필요)'" \
  '[ "$(sv verdict)" = nowifipart ] && [ "$(sv verdict_lv)" = 1 ] && [ "$(sv verdict_end)" = no ] && [ "$(sv s2)" = "무선 Wi-Fi: 부품 없음(USB 동글 필요)" ] && [ "$(sv s1)" = "설치: 끝남" ] && [ "$(sv chip)" = no ] && [ "$(sv ap_fail)" = yes ]' || cat $T/status.txt
_rcnw=$(sv rc_btn); _rcpj=$(sv proj)
mkdir -p $T/sysnet/wlan0; stsh
check "  wlan0이 있으면(나중의 USB 동글 등) 부품 없음으로 보지 않음(apfail)" '[ "$(sv verdict)" = apfail ]' || cat $T/status.txt
rm -rf $T/sysnet/wlan0; grep -v wifihotspot $T/features > $T/f2; mv $T/f2 $T/features; stsh
check "  순정 핫스팟 기능(칩 전원)이 아직 꺼져 있으면 부품 없음으로 보지 않음(apfail)" '[ "$(sv verdict)" = apfail ]' || cat $T/status.txt
streset; noap; rm -f $SH/wifi/ap.boot; cat $T/bootid > $SH/wifi/ap.fail; echo "400.00 50.00" > $T/suptime; stsh
check "status.sh: 칩을 본 적이 있는데 부팅 뒤 5분이 지나도 AP를 못 띄움(ap.fail) → verdict=apfail(wifi.log 안내)" '[ "$(sv verdict)" = apfail ] && grep -q "wifi.log" $T/status.txt' || cat $T/status.txt
streset; noap; stsh
check "status.sh: 이번 부팅에 떴던 AP가 지금 꺼져 있으면 verdict=apoff" '[ "$(sv verdict)" = apoff ] && [ "$(sv ap_boot)" = yes ]' || cat $T/status.txt
_rcao=$(sv rc_btn)
streset; noap; echo other-boot > $SH/wifi/ap.boot; stsh
check "status.sh: 지난 부팅의 기록뿐이고 부팅 뒤 5분 전이면 verdict=apwait(켜는 중)" '[ "$(sv verdict)" = apwait ] && [ "$(sv ap_boot)" = no ] && [ "$(sv s2)" = "무선 Wi-Fi: 켜는 중" ]' || cat $T/status.txt
echo "400.00 50.00" > $T/suptime; stsh
check "  부팅 뒤 5분이 지나도 기록이 없으면 verdict=apfail(켜지 않았음)" '[ "$(sv verdict)" = apfail ] && grep -q "켜지 않았습니다" $T/status.txt' || cat $T/status.txt
# 이번 부팅에 칩이 없음(lib.sh nochip_now): 순정 드라이버가 이번 부팅에 칩 켜기를 포기한 커널 줄(11-26 진단의 그 줄), 또는 svc/nochip.sh의
# 기록. 그 부팅에는 칩이 올라오지 않으므로 부팅 뒤 5분("켜는 중")을 기다리지 않는다. nochip.sh가 쓴 ap.boot는 뜬 것이 아니다(apoff 아님)
streset; noap; rm -f $T/wifiseen $SH/wifi/ap.boot; cat $T/bootid > $SH/wifi/ap.fail; echo "$DHDL" > $T/sdmesg; stsh
check "status.sh: 커널이 이번 부팅에 칩 켜기를 포기했고 칩을 본 적이 없으면 부팅 뒤 5분 전(100초)에도 verdict=nowifipart(켜는 중 아님)" \
  '[ "$(sv verdict)" = nowifipart ] && [ "$(sv nochip)" = yes ] && [ "$(sv nochip_mark)" = no ] && [ "$(sv s2)" = "무선 Wi-Fi: 부품 없음(USB 동글 필요)" ] && [ "$(sv verdict_lv)" = 1 ] && [ "$(sv verdict_end)" = no ]' || cat $T/status.txt
streset; noap; rm -f $T/wifiseen; cat $T/bootid > $T/snochip; stsh
check "  nochip.sh의 이번 부팅 기록이 있으면 커널 줄이 밀려나도 nowifipart, 그 ap.boot는 ap_boot=no·ap_fail=no로 내보냄(관리 앱 표가 '켰다가 꺼짐'·'다시 시도 중'을 보이지 않음, PR #86 리뷰 1)" \
  '[ "$(sv verdict)" = nowifipart ] && [ "$(sv nochip)" = yes ] && [ "$(sv nochip_mark)" = yes ] && [ "$(sv ap_boot)" = no ] && [ "$(sv ap_fail)" = no ]' || cat $T/status.txt
cat $T/bootid > $SH/wifi/ap.fail; stsh
check "  지기가 표시보다 먼저 한 번 시도해 ap.fail이 있어도 ap_fail=no(그 뒤 다시 시도하지 않음)" '[ "$(sv ap_fail)" = no ] && [ "$(sv verdict)" = nowifipart ]' || cat $T/status.txt
grep -v wifihotspot $T/features > $T/f2; mv $T/f2 $T/features; stsh
check "  순정 핫스팟 기능이 꺼진 드문 경우엔 부품 없음으로 보지 않고, nochip.sh의 ap.boot도 apoff로 보지 않음(부팅 뒤 5분 전: apwait)" \
  '[ "$(sv verdict)" = apwait ] && grep -qF "HMG-API가 무선 연결용 Wi-Fi를 켜는 중입니다" $T/status.txt' || cat $T/status.txt
_rcna=$(sv rc_btn); _rcnn=$(sv nochip)
streset; noap; echo "$DHDL" > $T/sdmesg; stsh
check "  칩을 본 적이 있으면(public/wifi-chip) 커널 줄이 있어도 칩 없음으로 보지 않음(apoff)" '[ "$(sv verdict)" = apoff ] && [ "$(sv nochip)" = no ]' || cat $T/status.txt
streset; noap; rm -f $T/wifiseen; echo other-boot > $T/snochip; stsh
check "  지난 부팅의 nochip 기록은 보지 않음(apoff)" '[ "$(sv nochip)" = no ] && [ "$(sv verdict)" = apoff ]' || cat $T/status.txt
streset; rm -f $T/wifiseen; echo "$DHDL" > $T/sdmesg; stsh
check "  wlan0이 있으면(USB 동글 등) 커널 줄이 있어도 칩 없음으로 보지 않음(ready)" '[ "$(sv nochip)" = no ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
streset; noap; rm -f $T/wifiseen; echo "$DHDL" > $T/sdmesg; usbdev $T/susb 1-1 1d74 3104; usbdev $T/susb 4-1 058f 6387; stsh
check "  동글이 아닌 USB 장치(LG 모뎀 1d74:3104, USB 저장장치 058f:6387)만 있으면 칩 없음(nowifipart)" '[ "$(sv nochip)" = yes ] && [ "$(sv verdict)" = nowifipart ]' || cat $T/status.txt
usbdev $T/susb 2-1 0bda b812; stsh
check "  동글일 수 있는 USB 장치(Realtek 0bda:b812)가 있으면 커널 줄이 있어도 칩 없음으로 보지 않음(#80: 동글 부팅에도 순정 드라이버가 먼저 포기함)" '[ "$(sv nochip)" = no ] && [ "$(sv verdict)" != nowifipart ]' || cat $T/status.txt
cat $T/bootid > $T/snochip; stsh
check "  칩 없음 기록 뒤에 동글을 꽂았으면 기록을 믿지 않음(nochip_mark=no)" '[ "$(sv nochip_mark)" = no ] && [ "$(sv nochip)" = no ] && [ "$(sv verdict)" != nowifipart ]' || cat $T/status.txt
rm -rf $T/susb; usbdev $T/susb 1-1 2357 012d; stsh
check "  TP-Link(2357) 장치도 동글로 봄" '[ "$(sv nochip_mark)" = no ] && [ "$(sv nochip)" = no ]' || cat $T/status.txt
# USB Wi-Fi 동글(#48·#60): 상태 파일의 dongle_drivers·dongle·dongle_on·dongle_btn. 묶음의 드라이버 목록은 DONGLE_IDS, 순정 자리는 KO_SLOT·MOUNTINFO
printf '0bda:b831 rtl8831bu\n2357:012d rtl88x2bu\n' > $T/sids.txt
printf '%s\n' "99 20 179:13 /hmgapi/mods/nx4-kor/drivers/rtl88x2bu/bcmdhd.ko $T/sslot rw shared:20 - ext4 /dev/block/data rw" > $T/smountinfo
stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo
check "status.sh 동글: 묶음에 드라이버가 있고 칩이 없으면 dongle_drivers=yes·dongle_btn=yes, 꽂힌 동글(2357:012d rtl88x2bu), 순정 자리에 건 드라이버(rtl88x2bu)" \
  '[ "$(sv dongle_drivers)" = yes ] && [ "$(sv dongle)" = "2357:012d rtl88x2bu" ] && [ "$(sv dongle_on)" = rtl88x2bu ] && [ "$(sv dongle_btn)" = yes ]' || cat $T/status.txt
: > $T/wifiseen; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo; rm -f $T/wifiseen
_dgchip=$(sv dongle_btn); rm -rf $T/susb; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  칩이 있는 내비면 dongle_btn=no, 동글이 없고 건 것도 없으면 dongle=none·dongle_on=none, 묶음에 드라이버가 없으면 dongle_drivers=no" \
  '[ "$_dgchip" = no ] && [ "$(sv dongle)" = none ] && [ "$(sv dongle_on)" = none ] && [ "$(sv dongle_btn)" = yes ] && { stsh; [ "$(sv dongle_drivers)" = no ] && [ "$(sv dongle_btn)" = no ]; }' || cat $T/status.txt
# 칩 없는 차(포기한 줄)에 부팅 뒤 꽂은 동글, 순정 자리에 아직 걸지 않음 → dongleoff(PR #100 리뷰 4. 2026-12-05부터 [무선 다시 붙이기] 안내)
streset; noap; rm -f $T/wifiseen; echo "$DHDL" > $T/sdmesg; usbdev $T/susb 4-1 0bda b831; cat $T/bootid > $T/snochip; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
_dgv1=$(sv verdict); _dgs2=$(sv s2); _dgm=$(sv verdict_msg); _rcdo=$(sv rc_btn)
stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo
check "status.sh 동글: 칩 없는 내비에 꽂힌 동글의 드라이버가 걸리지 않았으면 dongleoff(노랑, [무선 다시 붙이기] 안내, 무선 Wi-Fi '동글 꽂힘(켜기 전)'), 다른 드라이버가 걸려 있어도 같음, 묶음에 드라이버가 없으면 예전 판정" \
  '[ "$_dgv1" = dongleoff ] && [ "$_dgs2" = "무선 Wi-Fi: 동글 꽂힘(켜기 전)" ] && [ "$_dgm" = "USB Wi-Fi 동글이 꽂혀 있지만 아직 켜지 않았습니다. 오른쪽 아래 [무선 다시 붙이기]를 눌러 주세요." ] && [ "$(sv verdict)" = dongleoff ] && [ "$(sv verdict_lv)" = 1 ] && { stsh; [ "$(sv verdict)" != dongleoff ]; }' || cat $T/status.txt
printf '%s\n' "99 20 179:13 /hmgapi/mods/nx4-kor/drivers/rtl8831bu/bcmdhd.ko $T/sslot rw shared:20 - ext4 /dev/block/data rw" > $T/smountinfo2
stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2
check "  꽂힌 동글의 드라이버가 걸려 있으면 dongleoff가 아님" '[ "$(sv verdict)" != dongleoff ] && [ "$(sv dongle_on)" = rtl8831bu ]' || cat $T/status.txt
printf '%s\n' "99 20 179:13 /data/other/bcmdhd.ko $T/sslot rw shared:20 - ext4 /dev/block/data rw" > $T/smountinfo3
stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo3
check "  다른 모드가 순정 자리에 건 것(dongle_on=other)이면 dongleoff가 아님(눌러도 동글 켜기가 other로 끝남, PR #100 리뷰 7)" '[ "$(sv dongle_on)" = other ] && [ "$(sv verdict)" != dongleoff ]' || cat $T/status.txt
# 동글이 빠짐(2026-12-03 차): 칩 없는 차에서 동글을 쓰는데(순정 자리에 우리 드라이버가 걸림, 또는 svc/dongle.sh의 기록 DONGLE)
# 지금 꽂힌 동글이 없음 → nowifipart("부품 없음")가 아니라 donglegone. 19:38 진단: 이번 부팅에 걸고 쓰다 뺌(dongle_on=rtl8831bu, dongle=none, nochip=yes)
streset; noap; rm -f $T/wifiseen; echo "$DHDL" > $T/sdmesg; cat $T/bootid > $T/snochip; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2
check "status.sh 동글 빠짐: 칩 없는 내비의 순정 자리에 우리 드라이버가 걸려 있는데 꽂힌 동글이 없으면 nowifipart가 아니라 donglegone(노랑, '안 됨'으로 끝내지 않음, 무선 Wi-Fi '동글 빠짐', dongle_used=yes)" \
  '[ "$(sv verdict)" = donglegone ] && [ "$(sv verdict_lv)" = 1 ] && [ "$(sv verdict_end)" = no ] && [ "$(sv verdict_msg)" = "USB Wi-Fi 동글이 빠져 있습니다. 다시 꽂으면 자동으로 켭니다(꽂고 1분쯤 뒤 화면을 다시 열어 확인해 주세요)." ] && [ "$(sv s1)" = "설치: 끝남" ] && [ "$(sv s2)" = "무선 Wi-Fi: 동글 빠짐" ] && [ "$(sv dongle)" = none ] && [ "$(sv dongle_on)" = rtl8831bu ] && [ "$(sv dongle_used)" = yes ] && [ "$(sv nochip)" = yes ] && [ "$(sv dongle_btn)" = yes ]' || cat $T/status.txt
_rcdg=$(sv rc_btn)
usbdev $T/susb 4-1 0bda b831; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2; rm -rf $T/susb
check "  다시 꽂으면(드라이버가 걸린 동글이 보임) donglegone이 아님" '[ "$(sv dongle)" = "0bda:b831 rtl8831bu" ] && [ "$(sv verdict)" != donglegone ] && [ "$(sv verdict)" != dongleoff ]' || cat $T/status.txt
_rcrp=$(sv rc_btn)
# [무선 다시 붙이기](#122) 버튼: 위 판정마다 모아 둔 rc_btn. 2026-12-05 [동글 켜기]를 합쳐 동글로 무선을 쓰는 내비(dongle_btn=yes)는
# 판정과 상관없이 보인다(누르면 svc/reconnect.sh가 동글 쪽을 보고 동글을 켜거나 블루투스·AP를 껐다 켬)
check "status.sh [무선 다시 붙이기](#122): 공식 무선 모드가 프로젝션 AP를 요청했으면 rc_btn=yes(ready·apoff·동글을 다시 꽂음), 요청이 없으면 no(noproj), 동글 드라이버가 없는 묶음에서 Wi-Fi 부품이 없으면(nowifipart, 이번 부팅 칩 없음) no(누르면 블루투스만 껐다 켬, PR #145 리뷰 5), 다른 Wi-Fi 패키지의 hostapd가 돌면(otherwifi) no(그 패키지를 지우는 것이 먼저, 리뷰 11), 동글로 무선을 쓰는 내비는 꽂은 동글을 아직 켜지 않았거나(dongleoff) 빠졌어도(donglegone) yes(누르면 동글을 켬)" \
  '[ "$_rcrd" = yes ] && [ "$_rcao" = yes ] && [ "$_rcrp" = yes ] && [ "$_rcnp" = no ] && [ "$_rcnw" = no ] && [ "$_rcpj" = yes ] && [ "$_rcna" = no ] && [ "$_rcnn" = yes ] && [ "$_rcdo" = yes ] && [ "$_rcdg" = yes ] && [ "$_rcow" = no ] && [ "$_rcop" = yes ]' \
  || echo "  ready=$_rcrd apoff=$_rcao replug=$_rcrp noproj=$_rcnp nowifipart=$_rcnw(proj=$_rcpj) nochip-apwait=$_rcna(nochip=$_rcnn) dongleoff=$_rcdo donglegone=$_rcdg otherwifi=$_rcow(proj=$_rcop)"
# 08:41 진단: 동글 없이 부팅해 순정 자리가 비어 있음(dongle_on=none). 지난 부팅에 건 기록만 남음
echo "other-boot 0bda:b831 rtl8831bu 10" > $T/sdongle; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  동글 없이 부팅해 순정 자리가 비어 있어도 svc/dongle.sh의 기록(지난 부팅)이 있으면 donglegone(2026-12-03 08:41 차)" \
  '[ "$(sv verdict)" = donglegone ] && [ "$(sv dongle_on)" = none ] && [ "$(sv dongle_used)" = yes ]' || cat $T/status.txt
# 부팅 직후: 동글을 꽂은 채 부팅해도 데이터 포트 장치는 약 12초 뒤에야 보이고 svc/dongle.sh는 30초(NX4_DONGLE_FIND)까지 찾는다.
# 그 전에는 기록만으로 "빠짐"이라 하지 않는다(PR #132 리뷰 1). 칩 없음 기록·커널 줄·ap.boot가 아직 없는 때로 본다
rm -f $T/snochip $SH/wifi/ap.boot; : > $T/sdmesg; echo "8.00 1.00" > $T/suptime; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  부팅 뒤 30초 전에는 순정 자리가 비어 있고 기록만 있어도 donglegone이 아님(apwait '켜는 중', PR #132 리뷰 1)" \
  '[ "$(sv verdict)" = apwait ] && [ "$(sv dongle_on)" = none ] && [ "$(sv dongle_used)" = yes ]' || cat $T/status.txt
echo "20.00 1.00" > $T/suptime; echo "$DHDL" > $T/sdmesg; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  30초 전이라도 순정 드라이버가 칩 켜기를 포기했고(커널 줄, 약 18초) 동글일 수 있는 USB 장치가 없으면(nochip=yes) nowifipart가 아니라 donglegone(PR #132 리뷰 4)" \
  '[ "$(sv nochip)" = yes ] && [ "$(sv verdict)" = donglegone ] && [ "$(sv s2)" = "무선 Wi-Fi: 동글 빠짐" ]' || cat $T/status.txt
: > $T/sdmesg; echo "30.00 1.00" > $T/suptime; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  부팅 뒤 30초가 지나면 기록만 있어도 donglegone" '[ "$(sv nochip)" = no ] && [ "$(sv verdict)" = donglegone ]' || cat $T/status.txt
echo "8.00 1.00" > $T/suptime; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2
check "  순정 자리에 우리 드라이버가 걸려 있으면(이번 부팅에 걸고 뺌) 30초 전에도 donglegone" '[ "$(sv verdict)" = donglegone ] && [ "$(sv dongle_on)" = rtl8831bu ]' || cat $T/status.txt
echo "100.00 50.00" > $T/suptime; echo "$DHDL" > $T/sdmesg; cat $T/bootid > $T/snochip; cat $T/bootid > $SH/wifi/ap.boot
stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo3
check "  다른 모드가 순정 자리에 걸었으면(other) 기록이 있어도 donglegone이 아님(nowifipart, dongleoff와 같은 규칙)" '[ "$(sv dongle_on)" = other ] && [ "$(sv verdict)" = nowifipart ]' || cat $T/status.txt
stsh KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2
check "  묶음에 동글 드라이버가 없으면(dongle_btn=no) 걸린 것·기록이 있어도 donglegone이 아님(nowifipart)" '[ "$(sv dongle_btn)" = no ] && [ "$(sv verdict)" = nowifipart ]' || cat $T/status.txt
: > $T/wifiseen; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2; rm -f $T/wifiseen
check "  칩이 있는 내비면(dongle_btn=no) donglegone이 아님" '[ "$(sv chip)" = yes ] && [ "$(sv dongle_btn)" = no ] && [ "$(sv verdict)" != donglegone ]' || cat $T/status.txt
rm -f $T/sdongle; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  동글을 건 적이 없는 칩 없는 차(순정 자리 비었고 기록 없음)는 그대로 nowifipart('부품 없음(USB 동글 필요)'), dongle_used=no" \
  '[ "$(sv verdict)" = nowifipart ] && [ "$(sv dongle_used)" = no ] && [ "$(sv dongle_btn)" = yes ] && [ "$(sv s2)" = "무선 Wi-Fi: 부품 없음(USB 동글 필요)" ]' || cat $T/status.txt
_rcdn=$(sv rc_btn)
# 동글 드라이버가 있는 묶음이라도 다른 Wi-Fi 패키지의 hostapd가 돌면(otherwifi) 버튼을 숨김(PR #145 리뷰 13과 같은 규칙)
streset; echo "77 (fooapd) S 1 77" > $T/sproc/99/stat; rm -f $T/wifiseen; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/nomountinfo
check "  [무선 다시 붙이기]: 동글을 건 적이 없는 칩 없는 동글 차(nowifipart, dongle_btn=yes)도 rc_btn=yes(누르면 동글을 켬), 그 차에서 다른 Wi-Fi 패키지가 돌면(otherwifi) no" \
  '[ "$_rcdn" = yes ] && [ "$(sv verdict)" = otherwifi ] && [ "$(sv dongle_btn)" = yes ] && [ "$(sv rc_btn)" = no ]' || { echo "  nowifipart-dongle=$_rcdn"; cat $T/status.txt; }
# 동글로 AP를 띄운 부팅: 지기가 ap.boot를 썼고 dongle.sh가 칩 없음 기록을 지웠으며 커널 줄도 밀려남. 그때 동글을 빼면 apoff("폰을 연결해 보고")가 아님
streset; noap; rm -f $T/wifiseen; stsh DONGLE_IDS=$T/sids.txt KO_SLOT=$T/sslot MOUNTINFO=$T/smountinfo2
check "  동글로 AP를 띄운 부팅(ap.boot, 칩 없음 기록 없음)에 동글을 빼면 apoff가 아니라 donglegone" '[ "$(sv ap_boot)" = yes ] && [ "$(sv nochip)" = no ] && [ "$(sv verdict)" = donglegone ]' || cat $T/status.txt
check "재부팅을 안내하는 문구에 '3분 후'가 없음(설치기는 부팅 보호 확인 뒤 안내하고 [지금 재부팅]이 보호를 막음). 부팅 보호 문구의 '3분 넘게 켜 두세요'만 남김" \
  '! grep -q "3분 후" $PKG/bin/status.sh $B/usb/troubleShooter $B/app/java/io/github/jayparklab/nx4kor/*.java && [ "$(grep -c "3분 넘게 켜 두세요" $PKG/bin/status.sh)" = 2 ]'

part "i nochip.sh"
# --- svc/nochip.sh: 칩 없는 차에서 HMG-API Wi-Fi 지기의 다시 시도를 멈춤(HMG-API rc.10 engine/HomeWifi.java ap_keep·woke) ---
# 가짜 busybox(bbi): --list에 inotifyd가 있고, inotifyd는 지기가 깨어날 때처럼 ap.boot를 지운 뒤 "d 폴더 파일" 줄 둘(ap.boot,
# ap.fail)을 내고 끝난다(실제로는 지워질 때마다 줄을 내며 계속 돎). 받은 인자는 $T/ninoargs에
cat > $T/bin/bbi <<EOF
#!/bin/sh
case "\$1" in
  --list) echo inotifyd; exit 0 ;;
  inotifyd)
    echo "\$*" > $T/ninoargs; d=\${3%:d}
    # NINO_PLUG: 지우기 전에 동글을 꽂은 것처럼(가짜 USB 장치 0bda:b812)
    [ -n "\$NINO_PLUG" ] && { mkdir -p $T/nusb/2-1; echo 0bda > $T/nusb/2-1/idVendor; echo b812 > $T/nusb/2-1/idProduct; }
    # NINO_LATE: 지운 뒤 0.5초에 동글이 보임(포트 전원을 껐다 켜는 동안 안 보이던 것)
    [ -n "\$NINO_LATE" ] && ( /bin/sleep 0.5; mkdir -p $T/nusb/2-1; echo 0bda > $T/nusb/2-1/idVendor; echo b812 > $T/nusb/2-1/idProduct ) &
    rm -f "\$d/ap.boot"; printf 'd\t%s\tap.boot\nd\t%s\tap.fail\n' "\$d" "\$d"; exit 0 ;;
esac
exec $T/bin/bb "\$@"
EOF
chmod +x $T/bin/bbi
NH=$T/nh
ncrun() {
  (env PATH=$P0 BB=$T/bin/bb NX4_APP=$TP NX4_ROOT=$T/nroot W=$T/nw BOOT_ID=$T/bootid UPTIME=$T/nuptime WIFI_SEEN=$T/nseen SDIO=$T/nosdio \
     SYSNET=$T/nsysnet NX4_DMESG=$T/ndmesg HMGDATA=$NH NOCHIP=$T/nnochip HOTSPOT_XML=$T/nhot.xml USBDEV=$T/nusb NX4_NOCHIP_POLL=1 NX4_NOCHIP_MAX=120 NX4_NOCHIP_RECHECK=0 \
     "$@" sh $TP/svc/nochip.sh) > $T/nc.out 2>&1; echo $? > $T/nc.rc
}
# 칩 없는 차(11-26 NX4HEV 260902): 칩을 본 기록·SDIO·wlan0 없음, 커널이 이번 부팅에 포기, 핫스팟 기능 권한 파일 있음, 공식 모드의 프로젝션 AP 요청
ncreset() {
  rm -rf $NH $T/nsysnet $T/nseen $T/nnochip $T/ninoargs $T/nusb $T/nw; mkdir -p $NH/state $T/nsysnet
  usbdev $T/nusb 1-1 1d74 3104; usbdev $T/nusb 4-1 058f 6387   # 순정 LG 모뎀, USB 저장장치(동글 아님)
  echo "projection wireless-carplay-aa" > $NH/state/wifi.txt; : > $T/nhot.xml
  printf '%s\n' "<4>[    9.709979] Power-up adapter 'DHD generic adapter'" "<4>[   11.772709] failed to power up DHD generic adapter, 3 retry left" "$DHDL" "<4>[   18.102925] dhd_module_init out" > $T/ndmesg
  echo "60.00 10.00" > $T/nuptime
}
ncreset; ncrun
check "nochip.sh: 칩 없는 부팅이면 이번 부팅 id를 이 모드의 기록(644)과 HMG-API의 wifi/ap.boot(600)에 쓰고, 한 줄로 알림" \
  '[ "$(cat $T/nc.rc)" = 0 ] && [ "$(cat $T/nnochip)" = "$(cat $T/bootid)" ] && [ "$(cat $NH/wifi/ap.boot)" = "$(cat $T/bootid)" ] && [ "$(ls -l $T/nnochip | cut -c1-10)" = "-rw-r--r--" ] && [ "$(ls -l $NH/wifi/ap.boot | cut -c1-10)" = "-rw-------" ] && [ ! -e $NH/wifi/ap.boot.nx4 ] && grep -q "Wi-Fi 칩 없음(순정 드라이버가 이번 부팅에 칩 켜기를 포기함): HMG-API의 프로젝션 AP 다시 시도를 이번 부팅에 멈춤" $T/nc.out' || cat $T/nc.out
check "  busybox에 inotifyd가 없으면 깨어난 뒤는 지키지 않는다고 남기고 끝남(상주 없음)" 'grep -q "inotifyd가 없어" $T/nc.out && [ ! -f $T/ninoargs ]' || cat $T/nc.out
ncreset; echo other-boot > $T/nnochip; mkdir -p $NH/wifi; echo other-boot > $NH/wifi/ap.boot; ncrun
check "  지난 부팅의 기록·ap.boot는 이번 부팅 id로 바꿈" '[ "$(cat $T/nnochip)" = "$(cat $T/bootid)" ] && [ "$(cat $NH/wifi/ap.boot)" = "$(cat $T/bootid)" ]' || cat $T/nc.out
ncreset; ncrun BB=$T/bin/bbi
check "  inotifyd가 있으면 wifi 폴더의 지우기만 보고(- <NH>/wifi:d), 지기가 깨어나 ap.boot를 지우면 다시 씀(ap.fail은 그대로), 한 번만 알림" \
  '[ "$(cat $T/ninoargs)" = "inotifyd - $NH/wifi:d" ] && [ "$(cat $NH/wifi/ap.boot)" = "$(cat $T/bootid)" ] && [ "$(grep -c "ap.boot를 지움(QuickBoot에서 깨어남): 다시 씀" $T/nc.out)" = 1 ] && grep -q "wifi 폴더 보기를 마침" $T/nc.out && [ ! -e $T/nw/nochip.fifo ]' || cat $T/nc.out
ncreset; ncrun BB=$T/bin/bb BB_OWN=$T/bin/bbi
check "  내비 busybox에 inotifyd가 없으면 함께 넣은 busybox(BB_OWN)의 inotifyd를 씀(PR #86 리뷰 3)" \
  '[ "$(cat $T/ninoargs)" = "inotifyd - $NH/wifi:d" ] && [ "$(cat $NH/wifi/ap.boot)" = "$(cat $T/bootid)" ] && ! grep -q "inotifyd가 없어" $T/nc.out' || cat $T/nc.out
ncreset; ncrun BB=$T/bin/bbi NINO_PLUG=1
check "  기록 뒤에 동글을 꽂아 ap.boot가 지워지면 다시 쓰지 않고 칩 없음 기록을 지운 뒤 물러남(#80)" \
  '[ ! -e $NH/wifi/ap.boot ] && [ ! -e $T/nnochip ] && grep -q "동글이 보여 물러남" $T/nc.out && ! grep -q "다시 씀" $T/nc.out' || cat $T/nc.out
ncreset; ncrun BB=$T/bin/bbi NINO_LATE=1 NX4_NOCHIP_RECHECK=1
check "  ap.boot가 지워질 때 동글이 안 보여도 NX4_NOCHIP_RECHECK초 뒤 한 번 더 보고, 그때 보이면 물러남(포트 전원을 껐다 켜는 틈)" \
  '[ ! -e $NH/wifi/ap.boot ] && [ ! -e $T/nnochip ] && grep -q "동글이 보여 물러남" $T/nc.out && ! grep -q "다시 씀" $T/nc.out' || cat $T/nc.out
ncreset; usbdev $T/nusb 2-1 0bda b812; ncrun
check "  부팅 때 동글일 수 있는 USB 장치(0bda:b812)가 있으면 아무것도 쓰지 않음(동글 부팅에도 순정 드라이버가 먼저 포기함, #80)" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "칩이나 USB Wi-Fi 동글이 있음" $T/nc.out' || cat $T/nc.out
# 포기한 줄이 있어도 부팅 뒤 50초(NX4_NOCHIP_SETTLE)까지는 동글이 USB에 올라올 틈을 둔다(이 차는 약 40초에 포트 전원을 껐다 켜
# 43~44초에 다시 보임): 41초에 줄이 있고 동글이 안 보이다가, 1.5초 뒤 동글이 보이고 51초가 됨
ncreset; echo "41.00 10.00" > $T/nuptime; (/bin/sleep 1.5; usbdev $T/nusb 2-1 0bda b831; echo "51.00 10.00" > $T/nuptime) & _ncw=$!; ncrun; wait $_ncw
check "  부팅 뒤 50초 전이면 기다리고(포트 전원을 껐다 켜는 틈), 그사이 동글이 보이면 아무것도 쓰지 않음" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "동글이 있음" $T/nc.out' || cat $T/nc.out
# 부팅 때도 정하기 전에 NX4_NOCHIP_RECHECK초 뒤 한 번 더 본다(포트 전원을 껐다 켜는 때가 늦게 밀린 부팅, PR #86 리뷰 7): 60초에 줄이
# 있고 동글이 안 보이다가 0.5초 뒤 보임
ncreset; (/bin/sleep 0.5; usbdev $T/nusb 2-1 0bda b812) & _ncw=$!; ncrun NX4_NOCHIP_RECHECK=1; wait $_ncw
check "  부팅 때도 정하기 전에 NX4_NOCHIP_RECHECK초 뒤 한 번 더 보고, 그때 동글이 보이면 아무것도 쓰지 않음(PR #86 리뷰 7)" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "동글이 있음" $T/nc.out' || cat $T/nc.out
ncreset; : > $T/nseen; ncrun
check "  칩을 본 적이 있으면(public/wifi-chip) 아무것도 쓰지 않음" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "Wi-Fi 칩이나 USB Wi-Fi 동글이 있음: 할 일 없음" $T/nc.out' || cat $T/nc.out
ncreset; mkdir -p $T/nsysnet/wlan0; ncrun
check "  wlan0이 있으면(USB 동글 등) 아무것도 쓰지 않음" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "Wi-Fi 칩이나 USB Wi-Fi 동글이 있음" $T/nc.out' || cat $T/nc.out
ncreset; rm -f $T/nhot.xml; ncrun
check "  순정 핫스팟 기능 권한 파일이 없으면 쓰지 않음" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "핫스팟 기능 권한 파일이 없음" $T/nc.out' || cat $T/nc.out
ncreset; echo home > $NH/state/wifi.txt; ncrun
check "  프로젝션 AP를 요청한 모드가 없으면 쓰지 않음" '[ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "프로젝션 AP를 요청한 모드가 없음" $T/nc.out' || cat $T/nc.out
ncreset; echo "<4>[   18.102925] dhd_module_init out" > $T/ndmesg; echo "130.00 10.00" > $T/nuptime; ncrun
check "  부팅 뒤 NX4_NOCHIP_MAX(120)초까지 포기한 줄이 없으면(동글 드라이버, 칩 있음 등) 쓰지 않고 끝남" '[ "$(cat $T/nc.rc)" = 0 ] && [ ! -e $T/nnochip ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "부팅 뒤 130초까지 순정 Wi-Fi 드라이버가 칩을 포기한 줄이 없음" $T/nc.out' || cat $T/nc.out
# 드라이버의 결과가 늦게 나옴: 줄이 없는 동안 NX4_NOCHIP_POLL초마다 다시 본다
ncreset; : > $T/ndmesg; (/bin/sleep 1.5; echo "$DHDL" > $T/ndmesg) & _ncw=$!; ncrun; wait $_ncw
check "  포기한 줄이 늦게 나오면 기다렸다가 씀" '[ "$(cat $NH/wifi/ap.boot)" = "$(cat $T/bootid)" ] && [ "$(cat $T/nnochip)" = "$(cat $T/bootid)" ]' || cat $T/nc.out
# 줄도 부팅 뒤 초도 못 읽어도 끝이 있음(NX4_NOCHIP_MAX/POLL + 2번)
ncreset; : > $T/ndmesg; rm -f $T/nuptime; ncrun NX4_NOCHIP_MAX=2
check "  부팅 뒤 초를 못 읽어도 정해진 횟수 뒤 끝남" '[ "$(cat $T/nc.rc)" = 0 ] && [ ! -e $NH/wifi/ap.boot ] && grep -q "부팅 뒤 ?초까지" $T/nc.out' || cat $T/nc.out
part "j status.sh 부팅 보호 판정"
# HMG-API 부팅 보호(#18, HMG-API rc.6 이후 zygote.c: 올리기 전 값으로 이번 부팅 횟수 ≥ 3이거나 starts ≥ 6이면 그 시작의 훅을 끔).
# 파일 값은 이번 zygote 시작이 올린 뒤 값(hook/starts, hook/boot "<boot_id> <이번 부팅 횟수>"). 이번 부팅 커널 줄(NX4_DMESG)이
# 있으면 그것을 따르고, 없으면 파일로 본다. 다음 시작(재부팅)은 이번 부팅 횟수가 0부터라 starts < 6이면 재부팅만 안내(노랑),
# 아니면 다시 설치(빨강)
HK=$T/shook
# gset <starts, 빈 값이면 파일 없음> [hook/boot 내용, 없으면 파일 없음]. starts는 zygote처럼 줄바꿈 없이 쓴다
gset() { rm -f $HK/starts $HK/boot; [ -n "$1" ] && printf %s "$1" > $HK/starts; [ -n "$2" ] && echo "$2" > $HK/boot; return 0; }
zl() { printf '%s\n' "$@" > $T/sdmesg; }
ZL="hmgapid, exec /system/bin/app_process.hmgapi-stock"
GMSG1="HMG-API가 이번 부팅에만 무선 기능을 껐습니다(부팅 보호). 내비를 재부팅하고 3분 넘게 켜 두세요. 또 생기면 마지막으로 넣거나 바꾼 모드를 HMG-API 앱에서 꺼 주세요."
GMSG2="HMG-API가 재부팅이 너무 잦은 것으로 보고 무선 기능을 껐습니다. HMG-API를 지우지 말고 HMG-API USB로 다시 설치(업데이트)한 뒤 재부팅하고, 3분 넘게 켜 두세요."
# gv 1|2: 판정이 bootguard이고 그 수준·문구
gv() { [ "$(sv verdict)" = bootguard ] && [ "$(sv verdict_lv)" = $1 ] && if [ $1 = 1 ]; then [ "$(sv verdict_msg)" = "$GMSG1" ]; else [ "$(sv verdict_msg)" = "$GMSG2" ]; fi; }
streset; : > $HK/enable; zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=6, this boot 0), $ZL"; gset 7 "test-boot-id 1"; stsh
check "status.sh 부팅 보호: 이번 부팅 커널 줄이 boot guard이고 starts=7(다음 재부팅도 꺼짐) → bootguard 빨강(지우지 말고 다시 설치), 요약 '훅 꺼짐(부팅 보호)'" \
  'gv 2 && [ "$(sv s1)" = "설치: HMG-API 훅 꺼짐(부팅 보호)" ]' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL"; gset 4 "test-boot-id 4"; stsh
check "  한 부팅 안에서 3번 못 떠 꺼짐(this boot 3), starts=4 → 노랑 '이번 부팅에만 … 재부팅'(재부팅하면 이번 부팅 횟수 0부터, starts 4 < 6)" 'gv 1' || cat $T/status.txt
gset 5 "test-boot-id 4"; stsh; _g5=$(sv verdict_lv); gset 6 "test-boot-id 4"; stsh
check "  경계: starts=5면 노랑, 6이면 빨강(다음 시작이 starts 6으로 꺼짐)" '[ "$_g5" = 1 ] && gv 2' || cat $T/status.txt
gset 0; stsh
check "  그 사이 HMG-API를 다시 설치함(starts=0, hook/boot 지움) → 노랑 재부팅 안내" 'gv 1' || cat $T/status.txt
gset; stsh
check "  starts를 못 읽으면 빨강(다시 설치)" 'gv 2' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks on, start 6 (this boot 1), $ZL"; gset 6 "test-boot-id 1"; stsh
check "  커널 줄 'hooks on, start 6 (this boot 1)'이면 starts=6이어도 부팅 보호 아님(ready)" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks on, start 3 (this boot 3), $ZL" "<6>[  200.100000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL"
gset 4 "test-boot-id 4"; stsh; _gz1=$(sv verdict)
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL" "<6>[  300.100000] hmgapi-hook: zygote, hooks on, start 1 (this boot 1), $ZL"
gset 1 "test-boot-id 1"; stsh
check "  zygote가 같은 부팅에 다시 시작하면 마지막 줄을 따름(on → guard는 부팅 보호, guard → on은 아님)" '[ "$_gz1" = bootguard ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
zl "<6>[    3.000000] hmgapi-hook: zygote, hooks off (disable file), $ZL"; gset 9 "test-boot-id 9"; stsh
check "  커널 줄이 'hooks off (disable file)'이면 횟수가 높아도 부팅 보호 아님" '[ "$(sv verdict)" != bootguard ]' || cat $T/status.txt
# 커널 줄이 없을 때(로그가 밀려남 등): 파일로 본다. 이번 시작이 꺼짐 = 이번 부팅 횟수 ≥ 4, 또는 이번 부팅에 센 기록이 있고 starts ≥ 7
: > $T/sdmesg
gset 4 "test-boot-id 4"; stsh
check "status.sh 부팅 보호(커널 줄 없음): 이번 부팅 4번째 시작(hook/boot), starts=4 → bootguard 노랑" 'gv 1' || cat $T/status.txt
gset 3 "test-boot-id 3"; stsh
check "  이번 부팅 3번째 시작(올리기 전 2라 켜짐)이면 아님" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 7 "test-boot-id 1"; stsh
check "  재부팅을 넘어 7번째(올리기 전 6)이고 이번 부팅 1번째 → bootguard 빨강" 'gv 2' || cat $T/status.txt
gset 6 "test-boot-id 1"; stsh; _gf6=$(sv verdict); gset 5 "test-boot-id 2"; stsh
check "  starts=6·5(올리기 전 5·4라 켜짐)면 아님(rc.4 규칙의 starts≥4로 보지 않음)" '[ "$_gf6" = ready ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 7 "other-boot 5"; stsh; _gfo=$(sv verdict); gset 7; stsh
check "  hook/boot가 다른 부팅 것이거나 없으면(이번 부팅 zygote가 세지 않음·watcher가 지움) starts=7이 남아 있어도 아님" '[ "$_gfo" = ready ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 4 "test-boot-id 4"; stsh BOOT_ID=$T/nobootid; _gnb=$(sv verdict); _gnbl=$(sv verdict_lv); gset 3; stsh BOOT_ID=$T/nobootid
check "  boot_id를 못 읽으면 zygote처럼 모든 시작을 한 부팅으로 셈: starts=4면 bootguard 빨강(다음 시작도 꺼짐), 3이면 아님" \
  '[ "$_gnb" = bootguard ] && [ "$_gnbl" = 2 ] && [ "$(sv verdict)" != bootguard ]' || cat $T/status.txt
gset 7 "test-boot-id 4"; : > $HK/disable; stsh; _gd=$(sv verdict); rm -f $HK/disable $HK/enable; stsh; _ge=$(sv verdict); : > $HK/enable
rm -f $T/sinst; stsh
check "  hook/disable이 있거나 hook/enable이 없으면(횟수가 멈춘 옛 값) 아님, HMG-API가 없으면 nohmgapi" '[ "$_gd" = ready ] && [ "$_ge" = ready ] && [ "$(sv verdict)" = nohmgapi ]' || cat $T/status.txt
: > $T/sdmesg
rm -f $T/ps.out $T/features

part "k status.sh --take 요청"
# status.sh --take: 관리 앱이 [지금 재부팅]·[무선 다시 붙이기]를 누르면 요청 파일(앱 개인 폴더의 reboot.req·reconnect.req)을 쓰고
# 서비스 req(svc/req.sh)를 부른다(예전 [동글 켜기]의 dongle.req는 2026-12-05 [무선 다시 붙이기]에 합쳐 받지 않음). req는 status.sh --take를 한 번 돌리고 끝난다(감시자 없음, #82). 여기서는 요청마다 바로 돌린다
RW=$T/rw; rm -rf $RW; mkdir -p $RW/w $RW/bk $RW/proc
printf '#!/bin/sh\necho reboot >> %s/rbcalls\nexit 1\n' $RW > $T/bin/fakereboot; chmod +x $T/bin/fakereboot
echo "100.00 50.00" > $RW/uptime
rtake() { (env PATH=$P0 BB=$T/bin/bb APP=$TP W=$RW/w BK=$RW/bk PROG=$RW/prog NOTICE=$RW/notice BOOT_ID=$T/bootid UPTIME=$RW/uptime PROC=$RW/proc STATUS=$RW/status.txt \
   NX4_RBREQ=$RW/reboot.req RBRES=$RW/rbres NX4_REBOOT=$T/bin/fakereboot NX4_SYNC=true NX4_RB_WAIT=1 NX4_APLOG=$RW/ap.log \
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
# (도구·동글 켜기까지 가는 길은 아래 구간 "k2"). PC에는 setsid가 없어 이 블록에서만 그대로 돌리는 가짜를 둔다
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
part "k2 reconnect.sh --now(무선 다시 붙이기)"
# [무선 다시 붙이기](#122, 2026-12-04): 관리 앱 버튼 → status.sh --take(위 구간) → svc/reconnect.sh --now <id>. 블루투스·프로젝션 AP
# 껐다 켜기는 hooks.jar의 ReconnectTool이 한다(그 도구의 테스트는 static 영역). 여기서는 도구를 가짜(NX4_RCTOOL)로 둔다
# lib.sh cp_count peers: 센 연결의 폰 쪽 주소:포트(16진)를 한 줄씩(7000번 ESTABLISHED이고 wlan0 주소인 것만), 인자가 없으면 수 그대로
RA=$T/ra; rm -rf $RA; mkdir -p $RA/procnet $RA/net
echo "fe800000000000000000000000000001 03 40 20 80 wlan0" > $RA/procnet/if_inet6
CPA="  0: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C350 01 00000000:00000000 00:00000000 00000000 0 0 1"
CPB="  1: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C351 01 00000000:00000000 00:00000000 00000000 0 0 1"
printf '%s\n' "  sl  local_address                         remote_address                        st" "$CPA" \
  "  2: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C352 06 00000000:00000000 00:00000000 00000000 0 0 1" \
  "  3: 000080FE000000000000000001000000:0050 000080FE000000000000000002000000:C353 01 00000000:00000000 00:00000000 00000000 0 0 1" > $RA/procnet/tcp6
_cpn=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$RA/procnet SYSNET=$RA/net sh -c '. $APP/svc/lib.sh; cp_count')
_cpp=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$RA/procnet SYSNET=$RA/net sh -c '. $APP/svc/lib.sh; cp_count peers')
_cpe=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$RA/nothing SYSNET=$RA/net sh -c '. $APP/svc/lib.sh; cp_count peers; echo "[$(cp_count)]"')
check "lib.sh cp_count peers(#122): 센 연결(7000번 ESTABLISHED, wlan0 주소)의 폰 쪽 주소:포트만 한 줄씩(TIME_WAIT·다른 포트는 빼고), 수(cp_count)는 그대로 1, 파일이 없으면 peers는 빈 출력·수는 0" \
  '[ "$_cpn" = 1 ] && [ "$_cpp" = "000080FE000000000000000002000000:C350" ] && [ "$_cpe" = "[0]" ]' || echo "  [$_cpn] [$_cpp] [$_cpe]"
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
