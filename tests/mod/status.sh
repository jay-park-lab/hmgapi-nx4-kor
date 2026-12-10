#!/bin/sh
# tests/mod/status.sh: preun.sh와 status.sh 판정(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh status
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin status
part "g preun.sh"
# --- 진짜 스크립트: preun.sh·status.sh(svc/lib.sh) ---
mkpkg
# 2.2.0-beta.9~10의 뒷좌석 버클 테스트 값 공개 파일(#127, 2026-12-09 뺌)이 남은 차
pureset; mkdir -p $T/uh/public; echo "belt=1" > $T/uh/public/nx4-kor-belt.txt; echo x > $T/uh/public/nx4-kor-belt.txt.tmp; prun NX4_UPDATE=1
check "preun.sh: NX4_UPDATE=1이면 작업 폴더·상태 안내와 옛 판의 버클 테스트 값 파일(PR #159 리뷰 1)을 지우고 끝남, 진행 기록(설치기가 씀)·알림은 둠, HMG-API를 부르지 않음" \
  '[ "$(cat $T/pu.rc)" = 0 ] && grep -q "NX4 KOR 업데이트: 이전 판 정리" $T/pu.out && [ ! -d $T/uw ] && [ ! -f $T/uhint ] && [ ! -e $T/uh/public/nx4-kor-belt.txt ] && [ ! -e $T/uh/public/nx4-kor-belt.txt.tmp ] && [ -f $T/uprog ] && [ -f $T/unotice ] && [ -f $T/unochip ] && ! grep -q "^hmgapid" $T/calls' || { cat $T/pu.out; ls -la $T/uh/public; }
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
# 지운 뒤 HMG-API 폴더에 남는 이 모드의 서비스 기록(logs/nx4-kor)과 설정(settings/nx4-kor.json)도 지운다(2026-12-11 사용자 결정).
# 다른 모드(공식 무선 모드)의 것은 둔다. 업데이트 때와 HMG-API에서 빼지 못했을 때도 둔다
puleft() { mkdir -p $T/uh/logs/nx4-kor $T/uh/logs/wireless-carplay-aa $T/uh/settings; : > $T/uh/logs/nx4-kor/launch.log; echo '{}' > $T/uh/settings/nx4-kor.json; echo '{}' > $T/uh/settings/wireless-carplay-aa.json; }
pureset; puleft; prun
check "preun.sh: 삭제면 HMG-API 폴더의 이 모드 기록(logs/nx4-kor)·설정(settings/nx4-kor.json)도 지우고, 공식 무선 모드의 것은 둠" \
  '[ ! -e $T/uh/logs/nx4-kor ] && [ ! -e $T/uh/settings/nx4-kor.json ] && [ -d $T/uh/logs/wireless-carplay-aa ] && [ -f $T/uh/settings/wireless-carplay-aa.json ] && grep -q "남은 것 지움: .*settings/nx4-kor.json" $T/pu.out' || cat $T/pu.out
pureset; puleft; prun NX4_UPDATE=1
check "  업데이트(NX4_UPDATE=1)면 이 모드의 기록·설정을 둠" '[ -f $T/uh/logs/nx4-kor/launch.log ] && [ -f $T/uh/settings/nx4-kor.json ]'
pureset; puleft; echo always > $T/ping.fails; prun; rm -f $T/ping.fails
check "  HMG-API에서 빼지 못했으면(데몬 응답 없음) 이 모드의 기록·설정을 둠" '[ -f $T/uh/logs/nx4-kor/launch.log ] && [ -f $T/uh/settings/nx4-kor.json ] && grep -q "HMG-API 앱에서 NX4 KOR를 지워 주세요" $T/pu.out' || cat $T/pu.out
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
# lib.sh cp_count peers([무선 다시 붙이기], #122): 센 연결의 폰 쪽 주소:포트(16진)를 한 줄씩(7000번 ESTABLISHED이고 wlan0 주소인 것만),
# 인자가 없으면 수 그대로. svc/reconnect.sh가 누르기 전의 연결을 적어 둘 때 쓴다(그 스크립트의 테스트는 reconnect 영역)
CPD=$T/cpp; rm -rf $CPD; mkdir -p $CPD/procnet $CPD/net
echo "fe800000000000000000000000000001 03 40 20 80 wlan0" > $CPD/procnet/if_inet6
CPA="  0: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C350 01 00000000:00000000 00:00000000 00000000 0 0 1"
printf '%s\n' "  sl  local_address                         remote_address                        st" "$CPA" \
  "  2: 000080FE000000000000000001000000:1B58 000080FE000000000000000002000000:C352 06 00000000:00000000 00:00000000 00000000 0 0 1" \
  "  3: 000080FE000000000000000001000000:0050 000080FE000000000000000002000000:C353 01 00000000:00000000 00:00000000 00000000 0 0 1" > $CPD/procnet/tcp6
_cpn=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$CPD/procnet SYSNET=$CPD/net sh -c '. $APP/svc/lib.sh; cp_count')
_cpp=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$CPD/procnet SYSNET=$CPD/net sh -c '. $APP/svc/lib.sh; cp_count peers')
_cpe=$(env PATH=$P0 BB=$T/bin/bb APP=$TP PROCNET=$CPD/nothing SYSNET=$CPD/net sh -c '. $APP/svc/lib.sh; cp_count peers; echo "[$(cp_count)]"')
check "lib.sh cp_count peers(#122): 센 연결(7000번 ESTABLISHED, wlan0 주소)의 폰 쪽 주소:포트만 한 줄씩(TIME_WAIT·다른 포트는 빼고), 수(cp_count)는 그대로 1, 파일이 없으면 peers는 빈 출력·수는 0" \
  '[ "$_cpn" = 1 ] && [ "$_cpp" = "000080FE000000000000000002000000:C350" ] && [ "$_cpe" = "[0]" ]' || echo "  [$_cpn] [$_cpp] [$_cpe]"
rm -rf $CPD
area_end
