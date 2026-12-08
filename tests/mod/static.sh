#!/bin/sh
# tests/mod/static.sh: 저장소·소스 정적 검사(구문, mod.json·훅 소스, 작은 JVM 테스트, ReportTest, 셸 파일)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh static
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin static
part "a 구문 검사(mksh·ksh·dash)"
# --- 구문 검사: 차의 셸은 mksh. 있는 ksh 계열과 dash로 본다(PC sh만으로는 ksh 계열에서만 틀리는 구문을 못 잡는다) ---
[ -n "$KSHS" ] || bad "구문 검사: mksh/ksh/dash 없음"
for f in $PKG/svc/*.sh $PKG/bin/*.sh $PKG/scripts/*.sh $B/usb/troubleShooter $B/scripts/*.sh $B/tests/emu/*.sh $B/tests/qemu/*.sh $B/tests/qemu/nx4init; do
  for KSH in $KSHS; do check "구문 검사 $(basename $KSH): ${f#$B/}" '$KSH -n $f'; done
done

part "b mod.json·훅 소스·작은 JVM 테스트"
check "한국 길안내: 일반 도로 곧 회전 거리 600m(2026-11-26 사용자 결정, KP는 350m), 고속도로 출구 1050m 그대로" \
  'grep -q "static final int D_GENERAL = 600, D_EXPRESSWAY = 1050;" $B/hooks/src/io/github/jayparklab/nx4kor/hook/dipo/CpTurnsFit.java'

# --- mod.json: NX4 KOR 모드(관리 앱과 그 서비스, 한국 카플레이 길안내 훅 #67. 무선은 HMG-API와 공식 무선 모드 wireless-carplay-aa가 맡음) ---
check "mod.json: launch 서비스·앱·런처, 한국 길안내 훅(DiPO), iAP2 서버 넘기기 다시 부르기 observe 2점(#131), 차선 들이기 런타임 load observe 2점(#90), DiPO 키 프레임 요청 observe 2점(#122), NX4.KOR 260902만, HMG-API 1.1.0 이상, 무선 부분·Wi-Fi 요청·충돌·requires 없음" 'python3 - "$PKG" "$B" <<PY
import json, os, sys
d = sys.argv[1]
m = json.load(open(os.path.join(d, "mod.json")))
assert m["id"] == "nx4-kor"
assert m["hmgapi"] == ">=1.1.0", m["hmgapi"]
for s in m["services"]:
    assert os.path.isfile(os.path.join(d, s["script"])), s
# launch: 관리 앱이 열릴 때 부름. req: 관리 앱이 [지금 재부팅]·[무선 다시 붙이기]를 누를 때 부름(한 번 돌고 끝남, 감시자 없음, #82).
# nochip: 칩 없는 차에서 HMG-API 지기의 다시 시도를 멈춤(부팅 때 한 번, 상주는 inotifyd뿐).
# dongle: USB Wi-Fi 동글 드라이버를 순정 자리에 걺(부팅 때 한 번, 상주 없음, #80)
assert [(s["name"], s["start"], s["user"], s["restart"]) for s in m["services"]] == [("launch", "manual", "root", False), ("req", "manual", "root", False), ("diag", "manual", "root", False), ("nochip", "boot", "root", False), ("dongle", "boot", "root", False)], m["services"]
# 차 이벤트(car_events)를 쓰면 HMG-API가 차량 서비스(상주 Dalvik)를 새로 띄우므로(ModRuntime) 두지 않는다
assert "car_events" not in m and "vehicle" not in m, m.keys()
assert m["apps"] == [{"apk": "app/NX4KOR.apk", "package": "io.github.jayparklab.nx4kor"}], m["apps"]
assert m["system"] == {"model": ["NX4", "NX4HEV"], "region": ["KOR"], "firmware": ["260902"]}
# 앱 메뉴 타일은 하나. 그림 키(icon*)는 아래 타일 그림 테스트가 본다
assert list(m["provides"]) == ["launcher"] and len(m["provides"]["launcher"]) == 1, m["provides"]
t = m["provides"]["launcher"][0]
assert {k: t[k] for k in t if not k.startswith("icon")} == {"package": "io.github.jayparklab.nx4kor", "class": ".StatusActivity"}, t
# 한국 길안내 훅(#67): DiPO의 계기판 호출 8곳은 change(공식 모드의 replace와 함께 걸림, #17), DiPO의 길안내 Stop은 observe.
# replace는 쓰지 않는다(id가 앞이라 공식 모드와 겹치면 공식 모드가 꺼진다). requires로 걸면 공식 모드가 없거나 꺼질 때
# HMG-API가 이 모드의 앱·서비스까지 멈춘다
h = m["hooks"]
assert h["jar"] == "hooks.jar" and h["entry"] == "io.github.jayparklab.nx4kor.hook.Nx4KorHooks", h
nc = ["update_tbt_info", "update_tbt_sub_info_b", "update_tbt_sub_info_2c", "update_tp_turn_list_new", "update_lane_info",
      "update_tp_destination_name", "update_tp_crossroad_name", "update_tp_turn_list"]
want = {"dipo.iap2_proxy.stop_route_guidance": "observe"}
want.update({"framework.navigation_cluster." + p: "change" for p in nc})
# 넘기기 다시 부르기(#131): iAP2 서버의 receive_connect·receive_disconnect는 observe만(공식 모드는 Points.call로 부르고 선언하지 않음)
want.update({"iap2.service.receive_connect": "observe", "iap2.service.receive_disconnect": "observe"})
# 차선 들이기(#90): iAP2 서버에서 libiap2session.so가 올라오는 것을 런타임 load·load_library로 본다(observe만, 결과를 바꾸지 않음)
want.update({"framework.runtime.load": "observe", "framework.runtime.load_library": "observe"})
# 키 프레임 요청(#122): DiPO의 디코더 실패·화면 시간 초과는 observe만. force_key_frame은 Points.call로 부르기만 하고 선언하지 않음
want.update({"dipo.carplay.decode_failure": "observe", "dipo.carplay.screen_timeout": "observe"})
assert h["points"] == want, h["points"]
assert set(h) == {"jar", "entry", "points"}, h
assert "replace" not in h["points"].values()
e = os.path.join(sys.argv[2], "hooks", "src", *h["entry"].split(".")) + ".java"
assert os.path.isfile(e), e
for k in ("parts", "feature_flags", "wifi", "conflicts", "requires", "logs", "probe", "network"):
    assert k not in m, k
PY'
check "빠진 것: 한국 포크 무선 모드(레시피·libleafiaaac.so·patches.json, wireless/), 핫스팟 서비스(svc/ap.sh·hotspot.sh, scripts/post.sh), 만든 hooks.jar(빌드가 넣음)" \
  '[ ! -e $PKG/hooks.jar ] && [ ! -e $PKG/recipes ] && [ ! -e $PKG/files ] && [ ! -e $PKG/patches.json ] && [ ! -e $B/wireless ] && [ ! -e $PKG/svc/ap.sh ] && [ ! -e $PKG/svc/hotspot.sh ] && [ ! -e $PKG/scripts/post.sh ] && [ -f $PKG/svc/lib.sh ]'
# kor_tbt_log(#77, 2026-11-26 사용자 결정): 켜고 끄는 설정으로 두고 기본은 끔(2.1.2-beta.2부터). KorTbt가 settingBoolean에
# 주는 기본값도 settings.json과 같아야 한다(설정 파일이 없을 때 같은 뜻)
# kor_tbt_far_big(#89, 2026-11-27 사용자 결정): 먼 회전도 큰 그림, 기본 켬. 끄면 KP처럼 먼 회전 칸
# kor_tbt_lanes(#90, 2026-12-04): 카플레이 차선, 기본 켬. 끄면 iAP2 라이브러리를 바꾸지 않음(순정처럼 차선 없음)
check "settings.json: 한국 길안내(kor_tbt, 기본 켬), 먼 회전도 큰 그림(kor_tbt_far_big, 기본 켬), 카플레이 차선(kor_tbt_lanes, 기본 켬), 진단 줄(kor_tbt_log, 기본 끔), 카플레이 그림 멈춤 복구(cp_key_frame, 기본 켬, #122)만, 다시 시작해 적용. KorTbt·Iap2Lanes·CpKeyFrame의 기본값도 같음" 'python3 - "$PKG" "$B/hooks/src/io/github/jayparklab/nx4kor/hook" <<PY
import json, os, sys
s = json.load(open(os.path.join(sys.argv[1], "settings.json")))
assert s["version"] == 1
got = [(x["key"], x["type"], x["default"], x["apply"]) for x in s["settings"]]
assert got == [("kor_tbt", "toggle", True, "restart"), ("kor_tbt_far_big", "toggle", True, "restart"), ("kor_tbt_lanes", "toggle", True, "restart"),
               ("kor_tbt_log", "toggle", False, "restart"), ("cp_key_frame", "toggle", True, "restart")], got
lanes = open(os.path.join(sys.argv[2], "Iap2Lanes.java")).read()
assert "SETTING = \"kor_tbt_lanes\";" in lanes and "m.settingBoolean(SETTING, true)" in lanes and "m.settingBoolean(\"kor_tbt\", true)" in lanes
# cp_key_frame(#122): 공식 모드가 같은 일을 하게 되면 끌 수 있게, 기본 켬. CpKeyFrame이 settingBoolean에 주는 기본값도 같음
kf = open(os.path.join(sys.argv[2], "CpKeyFrame.java")).read()
assert "SETTING = \"cp_key_frame\";" in kf and "m.settingBoolean(SETTING, true)" in kf
part = open(os.path.join(sys.argv[2], "dipo", "KorTbt.java")).read()
assert "settingBoolean(\"kor_tbt_log\", false)" in part
assert "turns.farBig = m.settingBoolean(\"kor_tbt_far_big\", true);" in part
fit = open(os.path.join(sys.argv[2], "dipo", "CpTurnsFit.java")).read()
assert "    boolean farBig;\n" in fit   # false in the class (KP), the setting turns it on
for x in s["settings"]:
    assert x["title"] and x["description"], x
PY'
# 한국 길안내 소스(#67): KP·공식 모드에서 가져온 파일은 출처 줄을 남기고, 진입 클래스·DiPO 부분이 설정 이름과 같은 이름을 쓴다
HK=$B/hooks/src/io/github/jayparklab/nx4kor/hook
check "hooks 소스: KP(korea-build ebca56f, 모드 2.4.10)에서 온 CpTurnsFit·CpTbt·CpIcons와 6258357 꼴의 PhoneBarOut, 공식 모드 스텁 4개에 출처·바꾼 것 줄(2026-11-26 다시 가져온 줄 포함), 진단 줄 한도 300" \
  '( for f in CpTurnsFit CpTbt CpIcons; do grep -q "korea-build ebca56f3824a2234e48b336abda927d7a635e243" $HK/dipo/$f.java && grep -q "Modified by NX4 KOR" $HK/dipo/$f.java || exit 1; done
     grep -q "6258357" $HK/dipo/PhoneBarOut.java && grep -q "Modified by NX4 KOR" $HK/dipo/PhoneBarOut.java || exit 1
     grep -q "static int distStrState" $HK/dipo/CpIcons.java && grep -q "CpIcons.distStrState" $HK/dipo/CpTurnsFit.java || exit 1
     for f in CpTurnsFit CpTbt CpIcons; do grep -q "^// Updated by NX4 KOR, 2026-11-26: taken again from KP.s mod 2.4.10" $HK/dipo/$f.java || exit 1; done
     grep -q "^    static final int DIAG_LOGS_MAX = 300;$" $HK/dipo/CpTurnsFit.java || exit 1
     for f in IIap2Listener IIap2Service Iap2ListenerInfo Iap2NotiMsg; do head -n 1 $B/hooks/stubs/com/tcc/iap2/$f.java | grep -q "hmgapi-wireless-cp-aa v2.2.0" || exit 1; done )'
check "hooks 소스: 설정 kor_tbt·kor_tbt_log, DiPO 패키지, 앱 파트 클래스 이름, 리스너 종류 4096, 계기판 호출 8곳이 mod.json과 같음" 'python3 - "$PKG/mod.json" "$HK" <<PY
import json, re, sys
m = json.load(open(sys.argv[1]))
entry = open(sys.argv[2] + "/Nx4KorHooks.java").read()
part = open(sys.argv[2] + "/dipo/KorTbt.java").read()
assert "settingBoolean(\"kor_tbt\", true)" in entry
assert "settingBoolean(\"kor_tbt_log\", " in part   # its default is checked against settings.json above (#77)
# #77: CpTurnsFit sends through ClusterOut, which skips a call the official mod already carried (TbtGate.skipOurs)
fit = open(sys.argv[2] + "/dipo/CpTurnsFit.java").read()
assert "final ClusterOut cluster;" in fit and "CpTurnsFit(Context context, ClusterOut cluster, Runnable restart)" in fit
assert "new CpTurnsFit(app.context, new ClusterOut(c, gate)," in part
assert "\"com.daudio.app.dipo\"" in entry and "\"io.github.jayparklab.nx4kor.hook.dipo.KorTbt\"" in entry
assert "LISTENER_ROUTE_GUIDANCE = 4096" in part
a = re.search(r"CLUSTER_POINTS = \{(.*?)\};", part, re.S).group(1)
got = sorted(re.findall(r"\"(update_[a-z0-9_]+)\"", a))
want = sorted(p.split(".")[-1] for p, v in m["hooks"]["points"].items() if v == "change")
assert got == want, (got, want)
# ClusterOut checks the same 8 calls, each by the point name the hook records ours under (#77)
out = open(sys.argv[2] + "/dipo/ClusterOut.java").read()
assert sorted(re.findall(r"if \(skip\(\"(update_[a-z0-9_]+)\"", out)) == got, out
# and each method under the point the HMG-API Cluster calls for that method (rc.10 hook/Cluster.java), then that method
# of Cluster, once (PR #78 review 2: two names swapped passed the line above)
CL = {"tbtInfo": "update_tbt_info", "tbtSubInfo": "update_tbt_sub_info_b", "tbtSubInfo2C": "update_tbt_sub_info_2c",
      "turnListNew": "update_tp_turn_list_new", "laneInfo": "update_lane_info", "destinationName": "update_tp_destination_name",
      "crossroadName": "update_tp_crossroad_name", "turnList": "update_tp_turn_list"}
pairs = {}
for name, body in re.findall(r"\n    void (\w+)\((.*?)\n    }\n", out, re.S):
    pts = re.findall(r"skip\(\"(update_[a-z0-9_]+)\"", body)
    calls = re.findall(r"\bc\.(\w+)\(", body)
    assert len(pts) == 1 and calls == [name], (name, pts, calls)
    pairs[name] = pts[0]
assert pairs == CL, pairs
# CpTurnsFit starts the KorTbt restart on a thread of its own, so the restart runs it there (PR #78 review 6)
assert "restart.run()" not in fit and fit.count("new Thread(restart, ") >= 1, "restart"
assert "\"dipo.iap2_proxy.stop_route_guidance\"" in part
# 판단은 TbtGate가 한다(아래 호스트 테스트): 우리 호출 기록, 남의 호출에 줄 인자, 남의 Stop 미루기, 비켜 주기, 앱에서 끔
for s in ("gate.ours(point, p.args)", "gate.forOther(point, p.args.length, SystemClock.elapsedRealtime(), on)",
          "gate.stopSeen(", "gate.stopDue(", "gate.yielding(", "gate.heard(", "gate.setActive(turns.active())",
          # 2.1.2-beta.4: a call ours has nothing for yet waits for this thread (TbtGate.held), never on the main thread;
          # the listener numbers the update and its post says when this thread is through (done wakes the call)
          "boolean on = mod.enabled();", "c = gate.held(point, p.args.length, on, WAITS, waited);",
          # PR #85 리뷰 2: 붙잡은 호출은 kor_tbt_log일 때만, 우리 값·그대로 통과 모두. 리뷰 6: 줄 수는 TbtGate.heldLog가
          # 정함(모두 HELD_LOGS_MAX, 한 지점 HELD_LOGS_PER_POINT, 길안내가 꺼질 때(setActive)·연결이 끝날 때 다시 셈)
          "waited[0] >= 0L && t != null && t.debug && gate.heldLog(point)",
          "gate.heldLogsReset();",
          "Looper.myLooper() != Looper.getMainLooper()", "lock.wait(ms);", "final long seq = gate.heard(", "}, seq);",
          "if (seq > 0L) gate.done(seq);",
          # 앱에서 끄면 받지 않고, 상태와 "그렸다" 표시를 비우고, 다시 켜면 길안내 전체를 다시 요청한다(PR #68 리뷰 2·11)
          "if (!mod.enabled()) {", "turns.reset();", "turns.shown = false;", "turns.hudShown = false;", "if (wasOff) {",
          # giving way: REFRESH waits for the way to end, hearing again brings it back (#77, PR #78 review 5·10)
          "refreshBackedOff = yielding && turns.active();", "h.post(RESUME);", "handler.removeCallbacks(REFRESH);"):
    assert s in part, s
# PR #85 리뷰 5: post(r, seq)에서 done(seq)는 noteActive() 다음, finally 안(붙잡힌 공식 호출은 이 스레드가 길안내가
# 켜졌는지 적은 뒤에 다시 봄. 앞에 오면 우리 값이 생기기 전에 깨어 공식 값으로 통과)
body = part[part.index("static void post(final Runnable r, final long seq)"):]
body = body[:body.index("\n    }\n")]
assert re.search(r"noteActive\(\);\s*\}\s*finally\s*\{\s*if \(seq > 0L\) gate\.done\(seq\);", body), body
run = body[body.index("h.post(new Runnable()"):]
assert run.count("gate.done(") == 1 and run.index("noteActive();") < run.index("gate.done(seq);"), run
# 리뷰 6: 연결이 끝나면(리스너의 disconnected를 이 스레드가 처리한 뒤) 붙잡기 기록 줄 수를 다시 셈
assert re.search(r"turns\.disconnected\(\);\s*//[^\n]*\n\s*gate\.heldLogsReset\(\);", part), "heldLogsReset"
PY'
# KorTbt의 판단(TbtGate: 덮어쓰기, 비켜 주기, 남의 Stop 미루기, 앱에서 끔. PR #68 리뷰 1~4)을 PC에서 돌린다
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/gate
  javac --release 8 -Xlint:-options -nowarn -d $T/gate $HK/dipo/TbtGate.java $B/tests/tools/TbtGateTest.java > $T/gate.err 2>&1
  java -cp $T/gate io.github.jayparklab.nx4kor.hook.dipo.TbtGateTest > $T/gate.out 2>&1
  check "TbtGate(한국 길안내의 판단) $(grep -c '^ok ' $T/gate.out)개: 켜졌고 들을 때만 공식 호출을 덮음, 앱에서 끄면 통과, 공식은 계속 부르는데 우리만 3초 못 들으면 비켜 줌, 남의 Stop은 2초 안에 폰이 다시 보내면 지우지 않음(150ms 안에 온 것은 세지 않음), 공식 모드가 우리 최신 값을 900ms 안에 실어 보냈으면 같은 값의 우리 호출을 건너뜀(#77), 우리 값이 아직 없는 공식 호출은 우리 스레드가 들은 것을 모두 끝낼 때까지 250ms(길안내가 꺼져 있고 못 들었으면 50ms)까지 기다려 우리 값을 실음(2.1.2-beta.4, PR #85 리뷰 1·3·4), 그 기록은 길안내마다 100줄·한 지점 20줄까지(리뷰 6)" \
    'tail -n 1 $T/gate.out | grep -qx ok && ! grep -q "^FAIL" $T/gate.out' || cat $T/gate.err $T/gate.out
else
  skip "TbtGate 테스트(javac 없음)"
fi
check "hooks 소스: KP의 순정 층(CpTurns)은 옮기지 않음" \
  '[ ! -e $HK/dipo/CpTurns.java ] && ! grep -qE "new CpTurns\(|[^/ ]CpTurns\.[A-Za-z]+\(" $HK/dipo/*.java'
# #96(2026-11-27): 계기판 곧 회전 게이지는 순정 내비의 단속 정보 프레임 막대 칸으로 그려진다. DiPO가 막대를 방송하고(PhoneBarOut)
# 순정 내비 프로세스의 TrapBar가 그 칸만 바꾼다(KP 1.7.2 시험판 3과 같음). 진입 클래스가 순정 내비에서 TrapBar를 건다
check "hooks 소스(#96): DiPO의 PhoneBarOut이 이 모드의 방송 이름으로 막대를 보내고, 진입 클래스가 순정 내비(com.mnsoft.navi)에서 kor_tbt일 때 TrapBar를 검, KP 출처·바꾼 것 줄" \
  'grep -q "sendBroadcast" $HK/dipo/PhoneBarOut.java && grep -q "\"io.github.jayparklab.nx4kor.PHONE_BAR\"" $HK/dipo/PhoneBarOut.java && grep -q "\"io.github.jayparklab.nx4kor.PHONE_BAR\"" $HK/PhoneBar.java && grep -q "NAVIGATION = \"com.mnsoft.navi\"" $HK/Nx4KorHooks.java && grep -q "TrapBar.install(mod, app)" $HK/Nx4KorHooks.java && grep -q "barOut.send(context" $HK/dipo/CpTurnsFit.java && ( for f in TrapBar PhoneBar TrapArgs dipo/PhoneBarOut; do grep -q "korea-build ebca56f3824a2234e48b336abda927d7a635e243" $HK/$f.java && grep -q "Modified by NX4 KOR" $HK/$f.java || exit 1; done )'
# PR #98 리뷰 2·3·5: DiPO는 모드를 끌 때와 공식 모드에 비켜 줄 때 NONE을 보내고(그동안 turn()이 돌지 않음), TrapBar는 모드 끔을 직접 보고
# 폰 안내는 카플레이만 본다
check "hooks 소스(#96, PR #98 리뷰 2·3·5): KorTbt가 모드 끔·비켜 주기에 막대 NONE을 보냄, TrapBar가 mod.enabled()와 Car.carPlayGuiding을 봄(phoneGuiding 아님)" \
  '[ "$(grep -c "turns.barOut.send(turns.context, PhoneBarOut.NONE" $HK/dipo/KorTbt.java)" = 2 ] && grep -q "mod.enabled()" $HK/TrapBar.java && grep -q "Car.carPlayGuiding(app.context)" $HK/TrapBar.java && ! grep -q "Car.phoneGuiding(" $HK/TrapBar.java'
# TrapBar를 KP의 PC 시험 틀(가짜 시계·대기열·계기판, tests/tools/trapbar/stubs)로 돌린다. 안드로이드 SDK 없이 javac만
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/trapbar
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/trapbar $(find $B/tests/tools/trapbar -name '*.java') \
    $HK/Nx4KorHooks.java $HK/TrapBar.java $HK/PhoneBar.java $HK/TrapArgs.java $HK/dipo/PhoneBarOut.java $HK/RearBelt.java $HK/BeltLog.java $HK/Iap2Handover.java $HK/Iap2Lanes.java $HK/CpKeyFrame.java $HK/KeyFrameGate.java > $T/trapbar.err 2>&1
  java -Dfile.encoding=UTF-8 -cp $T/trapbar io.github.jayparklab.nx4kor.hook.TrapBarTest > $T/trapbar.out 2>&1
  check "TrapBar(#96, 곧 회전 게이지) $(grep -c '^ok ' $T/trapbar.out)개: 순정 내비의 단속 정보 프레임 두 판에 훅, kor_tbt를 끄면 아무것도 안 함, 폰 안내 중 막대 칸만 폰 막대(카메라 칸 그대로), 200ms 간격, NONE·3분 끊김·폰 안내 끝이면 순정 막대, 끼어든 순정 호출, 로그 30줄, 모드를 끄면 순정 그대로·방송은 NONE, 처음 방송·처음 순정 호출 한 줄씩, DiPO PhoneBarOut과 이름·값·간격이 같고 방송 이름으로 끝에서 끝까지 닿음" \
    'tail -n 1 $T/trapbar.out | grep -qx ok && ! grep -q "^FAIL" $T/trapbar.out' || cat $T/trapbar.err $T/trapbar.out
else
  skip "TrapBar 테스트(javac 없음)"
fi
# #126(2026-12-03 사용자 요청): 뒷좌석 벨트 버클·SBR 매트를 조회할 때 로그를 남긴다. 판단(BeltLog)은 PC에서 javac로 돌리고,
# 훅(RearBelt)은 읽기만 하는지와 거는 자리를 소스로 본다(컴파일은 fit 영역의 hooks.jar 빌드·NearFitTest가 android.jar로 함)
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/belt
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/belt $HK/BeltLog.java $B/tests/tools/BeltLogTest.java > $T/belt.err 2>&1
  java -cp $T/belt io.github.jayparklab.nx4kor.hook.BeltLogTest > $T/belt.out 2>&1
  check "BeltLog(#126, 뒷좌석 벨트 조회 기록) $(grep -c '^ok ' $T/belt.out)개: Tilepad의 뒷좌석 버클 3개·SBR 매트 2개 조회와 rear·belt가 든 get/is 이름만 훅(앞좌석·문·set·콜백은 아님), 줄은 처음 조회·값이 바뀔 때·같으면 1분에 한 번(그사이 조회 수), 프로세스마다 200줄·메서드-호출자 64쌍까지. #127 테스트 값은 버클 3개만, 파일의 belt= 줄(1·0, 그 밖은 끔), 조회의 형(byte·int·short·long·boolean)으로" \
    'tail -n 1 $T/belt.out | grep -qx ok && ! grep -q "^FAIL" $T/belt.out' || cat $T/belt.err $T/belt.out
  # RearBelt를 TrapBar 테스트 틀(HMG-API·안드로이드 가짜, Binder·Parcel·Process 더함)과 AIDL 모양의 가짜 HSCAN(tests/tools/rearbelt/fakehscan)으로
  # 돌린다. Nx4KorHooks.zygoteInit·appLoaded로 들어가(NX4의 HSCAN은 boot classpath 밖 공유 라이브러리라 가짜 Points가 그 앱의 클래스로더에만
  # 클래스를 줌, PR #129 리뷰 1) 서비스 쪽(Stub.onTransact)과 부르는 쪽(Stub$Proxy) 호출을 훅이 걸린 순정처럼 부른다
  mkdir -p $T/rearbelt
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/rearbelt $(find $B/tests/tools/trapbar/stubs $B/tests/tools/rearbelt -name '*.java') \
    $HK/Nx4KorHooks.java $HK/TrapBar.java $HK/PhoneBar.java $HK/TrapArgs.java $HK/RearBelt.java $HK/BeltLog.java $HK/Iap2Handover.java $HK/Iap2Lanes.java $HK/CpKeyFrame.java $HK/KeyFrameGate.java > $T/rearbelt.err 2>&1
  java -Dfile.encoding=UTF-8 -cp $T/rearbelt io.github.jayparklab.nx4kor.hook.RearBeltTest > $T/rearbelt.out 2>&1
  check "RearBelt(#126, 뒷좌석 벨트 조회 기록) $(grep -c '^ok ' $T/rearbelt.out)개: zygote의 boot 클래스로더로 못 찾으면 까닭을 적은 한 줄(지점 없음·클래스 없음), HSCAN 라이브러리가 있는 앱에서만 프로세스마다 한 번 찾아 걸고(없는 앱은 줄 없음, boot에 있으면 zygote에서 한 번), 뒷좌석 조회가 없으면 한 줄만(있는 벨트 이름), 있으면 onTransact와 Proxy의 뒷좌석 5개에만 훅, 같은 바인더 스레드의 중첩 호출은 바깥 조회를 건드리지 않음, 서비스 쪽은 부른 pid·uid와 응답에서 읽은 값(응답 위치·내용 그대로, 예외 머리면 null), 부르는 쪽은 순정 결과 그대로 숫자로, 같은 값 1분에 한 줄, HMG-API 앱에서 모드를 끄면 기록 없음. #127 테스트 값: 파일이 없으면 순정, 체결(1)이 남아 있으면 첫 조회에서 한 번 읽어 시작 줄과 함께 버클 3개에 1(매트·서비스 쪽은 그대로), 방송 없이는 파일을 다시 읽지 않고 방송이 오면 다시 읽어 바뀐 줄, 미체결(0)·끔, 같은 파일로 방송이 또 와도 줄 없음, 모드를 끄면 순정, 수신기를 못 걸어도 시작 때 읽은 값, 값이 꺼져 있어도 앱 context가 없거나 수신기를 못 걸면 그 까닭을 시작 줄로" \
    'tail -n 1 $T/rearbelt.out | grep -qx ok && ! grep -q "^FAIL" $T/rearbelt.out' || cat $T/rearbelt.err $T/rearbelt.out
else
  skip "BeltLog·RearBelt 테스트(javac 없음)"
fi
check "뒷좌석 버클 테스트(#127): 공개 파일 경로·방송 이름·요청 파일 이름이 훅(RearBelt)·root(lib.sh)·관리 앱(Report·StatusActivity)에서 같음" \
  'grep -q "testFile = \"/data/hmgapi/public/nx4-kor-belt.txt\";" $HK/RearBelt.java && grep -q "BT_FILE = \"/data/hmgapi/public/nx4-kor-belt.txt\";" $B/app/java/io/github/jayparklab/nx4kor/Report.java && grep -q "^BTPUB=\${BTPUB:-\$HMGDATA/public/nx4-kor-belt.txt}$" $B/mod/svc/lib.sh && grep -q "^HMGDATA=\${HMGDATA:-/data/hmgapi}$" $B/mod/svc/lib.sh && grep -q "TEST_ACTION = \"io.github.jayparklab.nx4kor.BELT_TEST\";" $HK/RearBelt.java && grep -q "^BTACT=io.github.jayparklab.nx4kor.BELT_TEST$" $B/mod/svc/lib.sh && grep -q "BT_NAME = \"belt.req\";" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && grep -q "^BTREQ=\${NX4_BTREQ:-/data/data/io.github.jayparklab.nx4kor/files/belt.req}$" $B/mod/svc/lib.sh'
check "hooks 소스(#126·#127): 진입 클래스가 zygoteInit와 appLoaded(kor_tbt와 상관없이 맨 앞)에서 RearBelt를 검(못 걸면 한 줄), RearBelt는 기록은 읽기만(setThrowable·인자 대입 없음, 응답 위치를 되돌림)이고 바꾸는 것은 부르는 쪽 뒷좌석 버클 3개의 테스트 값 한 곳뿐(setResult 하나, 테스트 값이 있을 때만), 순정 HSCAN(framework.hscan_service)을 boot 클래스로더와 앱 클래스로더로 찾아 Stub.onTransact와 Stub.Proxy에 이름으로 검" \
  'grep -q "public void zygoteInit(ModContext mod)" $HK/Nx4KorHooks.java && grep -q "RearBelt.zygote(mod);" $HK/Nx4KorHooks.java && grep -A2 "public void appLoaded(ModContext mod, LoadedApp app)" $HK/Nx4KorHooks.java | grep -q "RearBelt.app(mod, app);" && ! grep -qE "setThrowable|args\[[0-9]+\] *=[^=]" $HK/RearBelt.java && [ "$(grep -c setResult $HK/RearBelt.java)" = 1 ] && grep -q "if (put != null) p.setResult(put);" $HK/RearBelt.java && grep -q "int t = buckle ? testValue() : BeltLog.TEST_OFF;" $HK/RearBelt.java && grep -q "clientHook(i, BeltLog.buckle(nm\[i\]))" $HK/RearBelt.java && grep -q "r.setDataPosition(end);" $HK/RearBelt.java && grep -q "\"onTransact\", int.class, Parcel.class, Parcel.class, int.class, serverHook()" $HK/RearBelt.java && grep -q "Stub.Proxy\", false, cl)" $HK/RearBelt.java && grep -q "POINT = \"framework.hscan_service\"" $HK/RearBelt.java && grep -q "Points.cls(null, POINT)" $HK/RearBelt.java && grep -q "Points.cls(app.classLoader, POINT)" $HK/RearBelt.java'
# #131(2026-12-03): 공식 무선 모드가 iAP2를 카플레이 채널(component 5)로 넘길 때(세션마다 한 번: 기본은 카플레이 채널로 iAP2가 처음 들어올 때,
# 그 전에 블루투스가 끊기면 그때) 순정 iAP2 서버의 receive_connect(5)가
# 던지면(InitSupportLanguage 경합) 같은 호출을 0.3·1·3초 뒤 다시 부른다. TrapBar 테스트 틀(가짜 Param이 원래 메서드의 예외를 받고, 가짜
# Points.call이 테스트의 가짜 iAP2 서버로 감)로 진입 클래스부터 돌린다
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/iap2h
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/iap2h $(find $B/tests/tools/trapbar/stubs $B/tests/tools/iap2handover -name '*.java') \
    $HK/Nx4KorHooks.java $HK/TrapBar.java $HK/PhoneBar.java $HK/TrapArgs.java $HK/RearBelt.java $HK/BeltLog.java $HK/Iap2Handover.java $HK/Iap2Lanes.java $HK/CpKeyFrame.java $HK/KeyFrameGate.java > $T/iap2h.err 2>&1
  java -Dfile.encoding=UTF-8 -cp $T/iap2h io.github.jayparklab.nx4kor.hook.Iap2HandoverTest > $T/iap2h.out 2>&1
  check "Iap2Handover(#131, 카플레이 채널 넘기기 다시 부르기) $(grep -c '^ok ' $T/iap2h.out)개: iAP2 서버(com.tcc.iap2server)에서만 kor_tbt와 상관없이 한 번 걸고(receive_disconnect를 먼저), 넘기기가 되면 줄 없음, 남의 receive_connect(5)가 던지면 같은 서비스에 0.3·1·3초 뒤(최대 3번, 4.3초) 다시 부르고 순정 예외·몇 번째인지·첫 실패부터 걸린 시간을 적음, 우리 호출은 남의 호출로 치지 않음, 그사이 receive_disconnect(5)·다른 receive_connect(공식 re-attach, USB)면 그만둠(공식과 둘이 붙이지 않음), 그사이 다시 던지면 새로 셈, component 4·receive_disconnect(4)는 건드리지 않음, HMG-API 앱에서 끄면 부르지 않음, 프로세스마다 60줄" \
    'tail -n 1 $T/iap2h.out | grep -qx ok && ! grep -q "^FAIL" $T/iap2h.out' || cat $T/iap2h.err $T/iap2h.out
else
  skip "Iap2Handover 테스트(javac 없음)"
fi
check "hooks 소스(#131): 진입 클래스가 iAP2 서버에서 kor_tbt를 보기 전에 Iap2Handover를 검(못 걸면 한 줄), 두 지점을 mod.hook(observe 선언)으로만 걸고(그만두는 receive_disconnect를 먼저: 하나가 못 걸려도 그만두는 길 없이 다시 부르지 않음) 결과·예외·인자를 바꾸지 않음, 다시 부르기는 메인 Looper의 Handler에서 Points.call로, 기다림 0.3·1·3초" \
  'grep -q "Iap2Handover.install(mod, app);" $HK/Nx4KorHooks.java && [ "$(grep -n "Iap2Handover.install(mod, app);" $HK/Nx4KorHooks.java | cut -d: -f1)" -lt "$(grep -n "settingBoolean(\"kor_tbt\"" $HK/Nx4KorHooks.java | head -n 1 | cut -d: -f1)" ] && grep -q "IAP2 = \"com.tcc.iap2server\"" $HK/Iap2Handover.java && grep -q "m.hook(cl, CONNECT, new MethodHook()" $HK/Iap2Handover.java && grep -q "m.hook(cl, DISCONNECT, new MethodHook()" $HK/Iap2Handover.java && [ "$(grep -n "m.hook(cl, DISCONNECT, new MethodHook()" $HK/Iap2Handover.java | cut -d: -f1)" -lt "$(grep -n "m.hook(cl, CONNECT, new MethodHook()" $HK/Iap2Handover.java | cut -d: -f1)" ] && ! grep -qE "setResult|setThrowable|args\[[0-9]+\] *=[^=]|Hooks\.|findAndHook" $HK/Iap2Handover.java && grep -q "new Handler(Looper.getMainLooper())" $HK/Iap2Handover.java && grep -q "Points.call(cl, CONNECT, s, Integer.valueOf(CARPLAY))" $HK/Iap2Handover.java && grep -q "WAITS = { 300L, 1000L, 3000L }" $HK/Iap2Handover.java'
# #90(2026-12-04): 순정 libiap2session.so는 차선 안내(0x5204)를 라이브러리 안에서 버린다. iAP2 서버에서 그 라이브러리의 여섯 곳을
# 메모리에서만 바꿔(파일은 그대로) DiPO까지 오게 한다. 가짜 /proc/self/maps·ELF·메모리로 진입 클래스부터 돌린다(차 라이브러리는 쓰지 않음)
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/iap2lanes
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/iap2lanes $(find $B/tests/tools/trapbar/stubs $B/tests/tools/iap2lanes -name '*.java') \
    $HK/Nx4KorHooks.java $HK/TrapBar.java $HK/PhoneBar.java $HK/TrapArgs.java $HK/RearBelt.java $HK/BeltLog.java $HK/Iap2Handover.java $HK/Iap2Lanes.java $HK/CpKeyFrame.java $HK/KeyFrameGate.java > $T/iap2lanes.err 2>&1
  java -Dfile.encoding=UTF-8 -Djava.io.tmpdir=$T/iap2lanes -cp $T/iap2lanes io.github.jayparklab.nx4kor.hook.Iap2LanesTest > $T/iap2lanes.out 2>&1
  check "Iap2Lanes(#90, 카플레이 차선 들이기) $(grep -c '^ok ' $T/iap2lanes.out)개: iAP2 서버에서만 런타임 load·load_library를 걸고 라이브러리가 올라온 뒤 한 번만 봄, 이 차 라이브러리(md5)·HMG-API 앱에서 켜짐·kor_tbt·kor_tbt_lanes일 때만, 여섯 곳이 모두 라이브러리 자리(코드 읽기+실행, 데이터 읽기+쓰기)에 있고 순정 바이트일 때만 씀(아니면 하나도 안 쓰고 까닭 한 줄), 파일 위치를 메모리 주소로 바꿈(데이터는 0x1000 뒤), 코드는 HMG-API 쓰개로·데이터는 그냥 저장으로, 차선 줄(0x5202 → 0x5204)은 맨 끝(중간에 못 쓰면 그대로), 다 쓴 뒤 읽어 확인, 이미 바뀌었으면 그대로, 던지지 않음" \
    'tail -n 1 $T/iap2lanes.out | grep -qx ok && ! grep -q "^FAIL" $T/iap2lanes.out' || cat $T/iap2lanes.err $T/iap2lanes.out
else
  skip "Iap2Lanes 테스트(javac 없음)"
fi
check "hooks 소스(#90): 진입 클래스가 iAP2 서버에서 Iap2Handover 다음에 Iap2Lanes를 검(못 걸면 한 줄), 런타임 load·load_library를 mod.hook(observe 선언)으로만 걸고 결과·예외·인자를 바꾸지 않음, 파일은 쓰지 않음, 이 차 라이브러리 md5, 차선 줄(0x30c80)을 맨 끝에 씀" \
  'grep -q "Iap2Lanes.install(mod, app);" $HK/Nx4KorHooks.java && [ "$(grep -n "Iap2Handover.install(mod, app);" $HK/Nx4KorHooks.java | cut -d: -f1)" -lt "$(grep -n "Iap2Lanes.install(mod, app);" $HK/Nx4KorHooks.java | cut -d: -f1)" ] && grep -q "m.hook(null, LOAD_LIBRARY, after);" $HK/Iap2Lanes.java && grep -q "m.hook(null, LOAD, after);" $HK/Iap2Lanes.java && [ "$(grep -c "m.hook(" $HK/Iap2Lanes.java)" = 2 ] && ! grep -qE "setResult|setThrowable|args\[[0-9]+\] *=[^=]|Hooks\.|findAndHook|FileOutputStream|RandomAccessFile" $HK/Iap2Lanes.java && grep -q "LIB_MD5 = \"fc7cb675b46a44bd893a1edc054c5e71\";" $HK/Iap2Lanes.java && grep "new Spot(0x" $HK/Iap2Lanes.java | tail -n 1 | grep -q "new Spot(0x30c80, 4,"'
# #122(2026-12-04): DiPO가 카플레이 디코더 실패·화면 시간 초과를 알려도 순정은 기록만 해, 그림이 멈추거나 검은 채 남는다. 그때 폰에
# 키 프레임(그림 한 장 전체)을 요청한다(2초에 한 번까지, 주기 요청 없음). TrapBar 테스트 틀(가짜 Points.call이 테스트로 감)로 진입 클래스부터 돌린다
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/keyframe
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/keyframe $(find $B/tests/tools/trapbar/stubs $B/tests/tools/keyframe -name '*.java') \
    $HK/Nx4KorHooks.java $HK/TrapBar.java $HK/PhoneBar.java $HK/TrapArgs.java $HK/RearBelt.java $HK/BeltLog.java $HK/Iap2Handover.java $HK/Iap2Lanes.java $HK/CpKeyFrame.java $HK/KeyFrameGate.java > $T/keyframe.err 2>&1
  java -Dfile.encoding=UTF-8 -cp $T/keyframe io.github.jayparklab.nx4kor.hook.CpKeyFrameTest > $T/keyframe.out 2>&1
  check "CpKeyFrame(#122, 카플레이 그림 멈춤 복구) $(grep -c '^ok ' $T/keyframe.out)개: DiPO에서만 kor_tbt와 상관없이 한 번 걸고(cp_key_frame을 끄면 한 줄만, 세 지점 중 하나라도 map에 없으면 아무것도 걸지 않음), 디코더 실패(종류 1~3)·화면 시간 초과면 그 서비스에 forceKeyFrame()을 콜백 스레드가 아닌 이 부분의 스레드(처음 불릴 때 띄움)에서 부르고, 마지막 요청 2초 안이면 부르지 않음, 주기 요청 없음, 종류 0(초기화)·모르는 종류는 부르지 않음, 부를 때마다 한 줄(결과·예외·횟수), 그런 줄은 프로세스마다 100줄(실패가 아닌 것은 10줄)까지이고 그 뒤에도 요청은 함, HMG-API 앱에서 끄면 부르지 않음, 인자·결과를 바꾸지 않음" \
    'tail -n 1 $T/keyframe.out | grep -qx ok && ! grep -q "^FAIL" $T/keyframe.out' || cat $T/keyframe.err $T/keyframe.out
else
  skip "CpKeyFrame 테스트(javac 없음)"
fi
check "hooks 소스(#122): 진입 클래스가 DiPO에서 kor_tbt를 보기 전에 CpKeyFrame을 검(못 걸면 한 줄), 두 지점을 mod.hook(observe 선언)의 after로만 걸고 결과·예외·인자를 바꾸지 않음, 세 지점(forceKeyFrame·두 콜백)을 훅 전에 모두 찾고(PR #144 리뷰 2) Points.call로 콜백의 서비스에 부름, 간격 2초, 주기 요청(postDelayed) 없음, 세 지점이 NX4 map에 있음, gen5w-suite·공식 모드 PR #16 출처 줄" \
  'grep -q "CpKeyFrame.install(mod, app);" $HK/Nx4KorHooks.java && [ "$(grep -n "CpKeyFrame.install(mod, app);" $HK/Nx4KorHooks.java | cut -d: -f1)" -gt "$(grep -n "if (!DIPO.equals(app.packageName)) return;" $HK/Nx4KorHooks.java | cut -d: -f1)" ] && [ "$(grep -n "CpKeyFrame.install(mod, app);" $HK/Nx4KorHooks.java | cut -d: -f1)" -lt "$(grep -n "settingBoolean(\"kor_tbt\"" $HK/Nx4KorHooks.java | tail -n 1 | cut -d: -f1)" ] && [ "$(grep -c "m.hook(cl, " $HK/CpKeyFrame.java)" = 2 ] && grep -q "m.hook(cl, DECODE_FAILURE, new MethodHook()" $HK/CpKeyFrame.java && grep -q "m.hook(cl, SCREEN_TIMEOUT, new MethodHook()" $HK/CpKeyFrame.java && ! grep -q "beforeHookedMethod" $HK/CpKeyFrame.java && ! grep -qE "setResult|setThrowable|args\[[0-9]+\] *=[^=]|a\[[0-9]+\] *=[^=]|(^|[^A-Za-z0-9_])Hooks\.|findAndHook|postDelayed" $HK/CpKeyFrame.java $HK/KeyFrameGate.java && [ "$(grep -n "Points.method(cl, FORCE_KEY_FRAME);" $HK/CpKeyFrame.java | cut -d: -f1)" -lt "$(grep -n "m.hook(cl, DECODE_FAILURE" $HK/CpKeyFrame.java | cut -d: -f1)" ] && [ "$(grep -n "Points.method(cl, DECODE_FAILURE);" $HK/CpKeyFrame.java | cut -d: -f1)" -lt "$(grep -n "m.hook(cl, DECODE_FAILURE" $HK/CpKeyFrame.java | cut -d: -f1)" ] && [ "$(grep -n "Points.method(cl, SCREEN_TIMEOUT);" $HK/CpKeyFrame.java | cut -d: -f1)" -lt "$(grep -n "m.hook(cl, DECODE_FAILURE" $HK/CpKeyFrame.java | cut -d: -f1)" ] && grep -q "Points.call(cl, FORCE_KEY_FRAME, service)" $HK/CpKeyFrame.java && grep -q "MIN_GAP_MS = 2000L;" $HK/KeyFrameGate.java && grep -q "DIPO = \"com.daudio.app.dipo\"" $HK/Nx4KorHooks.java && grep -qx "dipo.carplay.decode_failure" $B/tests/fixtures/nx4-map-points.txt && grep -qx "dipo.carplay.screen_timeout" $B/tests/fixtures/nx4-map-points.txt && grep -qx "dipo.carplay.force_key_frame" $B/tests/fixtures/nx4-map-points.txt && grep -q "lemoyneiv/gen5w-suite" $HK/KeyFrameGate.java && grep -q "d7fb3dacf98e1e416a249899afd3142d12421eaa patches/wireless-picture/Keyframes.java" $HK/KeyFrameGate.java && grep -q "hmgapi-wireless-cp-aa PR #16" $HK/CpKeyFrame.java'
# #122(2026-12-04): 관리 앱 [무선 다시 붙이기]가 부르는 도구(hooks.jar의 ReconnectTool, app_process로 돎). 블루투스·프로젝션 AP 껐다 켜기를
# 가짜 블루투스·AP와 가짜 시계로 PC에서 돌린다(안드로이드 클래스는 리플렉션으로만 부르므로 javac만으로 됨). 스크립트(svc/reconnect.sh)는 status 영역
if command -v javac >/dev/null 2>&1; then
  mkdir -p $T/rctool
  javac --release 8 -Xlint:-options -nowarn -encoding UTF-8 -d $T/rctool $HK/ApTool.java $HK/ReconnectTool.java $B/tests/tools/reconnect/ReconnectToolTest.java > $T/rctool.err 2>&1
  java -Dfile.encoding=UTF-8 -cp $T/rctool io.github.jayparklab.nx4kor.hook.ReconnectToolTest > $T/rctool.out 2>&1
  check "ReconnectTool(#122, 무선 다시 붙이기) $(grep -c '^ok ' $T/rctool.out)개: 블루투스 끄기(설정은 켠 채) → AP 끄기 → 둘 다 꺼지길 기다림(AP는 끄는 중을 벗어날 때까지) → AP 켜기 → 블루투스 켜기, 처음부터 꺼진 블루투스는 둠, 켜는 중이던 블루투스는 켜진 것으로 봄, 꺼져 있던 AP는 켜기만, 차의 Wi-Fi 클라이언트가 켜져 있으면 아무것도 안 함(4), 서비스가 없거나 AP를 만지기 전에 던지면 5, AP가 던지거나 안 켜지거나 순정이 거절해도 블루투스는 다시 켬(1, 다른 설정으로 다시 부르지 않음), 블루투스가 안 켜지면 켜는 중을 가를 수 있을 때(getState)만 3초마다 다시 요청하고 Android 4.4(isEnabled만)에서는 한 번만, 10초 뒤 3, 켜기가 3초보다 길어도 켜는 중·켜진 블루투스에는 enable을 부르지 않음, 모두 멈춰도 35초 안" \
    'tail -n 1 $T/rctool.out | grep -qx ok && ! grep -q "^FAIL" $T/rctool.out' || cat $T/rctool.err $T/rctool.out
else
  skip "ReconnectTool 테스트(javac 없음)"
fi
check "hooks 소스(#122): ReconnectTool은 안드로이드 클래스를 리플렉션으로만 부름(import android 없음), 가져온 순서·호출의 출처(커밋·파일·라이선스)를 머리말에 적음, 블루투스 끄기는 저장하지 않는 disable(false), AP는 setWifiApEnabledForConnectivity(null, …)(순정 연결용 SSID·키 그대로), 진입 클래스는 이것을 걸지 않음" \
  '! grep -q "^import android" $HK/ReconnectTool.java && grep -q "5748e8701d506ee8ed0446c702c408fb91ae22ee" $HK/ReconnectTool.java && grep -q "BounceRunner.java" $HK/ReconnectTool.java && grep -q "AGPL-3.0" $HK/ReconnectTool.java && grep -q "getMethod(\"disable\", boolean.class).invoke(btm, false)" $HK/ReconnectTool.java && grep -q "setAp.invoke(wifi, null, on)" $HK/ReconnectTool.java && ! grep -q "ReconnectTool" $HK/Nx4KorHooks.java'
check "lib.sh: 모드 id·HMG-API 최소 판이 mod.json과 같음, 공식 무선 모드 최소 판, env.sh의 NX4_MOD_ID도 같음, 앱 Report의 최소 판도 같음" \
  'grep -q "^MOD_ID=\${NX4_MOD_ID:-nx4-kor}$" $PKG/svc/lib.sh && grep -q "^HMG_MIN=1.1.0$" $PKG/svc/lib.sh && grep -q "^WM_ID=wireless-carplay-aa$" $PKG/svc/lib.sh && grep -q "^WM_MIN=2.2.0$" $PKG/svc/lib.sh && grep -q "^NX4_MOD_ID=nx4-kor$" $PKG/svc/env.sh && grep -q "MIN_HMGAPI = \"1.1.0\"" $B/app/java/io/github/jayparklab/nx4kor/Report.java && grep -q "MIN_WIRELESS = \"2.2.0\"" $B/app/java/io/github/jayparklab/nx4kor/Report.java'
check "launch·req 서비스 이름 = 앱이 부르는 이름, 관리 앱이 넘기는 기능 목록 파일 = status.sh가 읽는 곳(#82)" \
  'grep -q "\"service-start\", name" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && grep -q "svcStart(\"launch\")" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && grep -q "svcStart(\"req\")" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && grep -q "FEAT_NAME = \"features.txt\"" $B/app/java/io/github/jayparklab/nx4kor/StatusActivity.java && grep -q "^FEATF=\${NX4_FEATS:-/data/data/io.github.jayparklab.nx4kor/files/features.txt}$" $PKG/bin/status.sh'
# 앱 메뉴 타일 그림(#47): HMG-API tools/mkicon.sh가 만드는 순정 꼴(99x99 투명 타일) 넷. 원본 모양은 art/tile.svg
check "mod.json: 앱 메뉴 타일에 낮·밤·꺼짐(낮·밤) 그림 넷(icons/), 모두 모드 안의 99x99 투명 PNG(RGBA, 꺼짐은 투명 팔레트일 수 있음)" 'python3 - "$PKG" <<PY
import json, os, struct, sys
d = sys.argv[1]
t = json.load(open(os.path.join(d, "mod.json")))["provides"]["launcher"][0]
want = {"icon": "icons/icon.png", "icon_night": "icons/icon_night.png",
        "icon_disabled": "icons/icon_disabled.png", "icon_disabled_night": "icons/icon_disabled_night.png"}
assert {k: t.get(k) for k in want} == want, t
for f in want.values():
    b = open(os.path.join(d, f), "rb").read()
    assert b[1:4] == b"PNG" and b[12:16] == b"IHDR", f
    w, h, depth, ctype = struct.unpack(">IIBB", b[16:26])
    assert (w, h, depth) == (99, 99, 8) and (ctype == 6 or (ctype == 3 and b"tRNS" in b)), (f, w, h, depth, ctype)
PY'
check "관리 앱 아이콘(android:icon) = 앱 메뉴 타일의 낮·밤 그림" \
  'grep -q "android:icon=\"@drawable/ic_launcher\"" $B/app/AndroidManifest.xml && cmp -s $B/app/res/drawable-hdpi/ic_launcher.png $PKG/icons/icon.png && cmp -s $B/app/res/drawable-night-hdpi/ic_launcher.png $PKG/icons/icon_night.png'
# HMG-API USB 묶음 안의 파일 이름 NEMESIS.data(빌드가 빼는 파일)는 그대로 둔다.
# USB 설치기의 Korea Projection 패키지 확인(#13)만 예외: NEMESIS·korea.projection은 세 가지 줄에서만 받는다.
#   설치기의 폴더 경로 한 줄(KORPROJ=…), 설치기의 문구 정의 한 줄(KORPROJ_MSG="…", 줄 전체가 tests/lib.sh의 KORPROJ_TEXT와 같을 때만),
#   스틱 README에서 "NEMESIS에서 Korea Projection을 지우고 내비를 재부팅한 뒤"가 든 안내 줄.
# 2.1.1부터 스틱 README의 HMG-API 지우기 경고(NEMESIS 1.17, Open-HMG/HMG-API#397)도 받는다: 스틱 README에서
#   "NEMESIS 1.16"·"NEMESIS 1.17"·"NEMESIS 비상 USB"·"NEMESIS를 지우"가 든 줄. 모드·설치기·빌드 스크립트에는 여전히 두지 않는다.
# 2.1.2부터 NEMESIS가 깔린 차를 거절하는 확인(#75)도 받는다: 설치기의 실행 파일 경로 한 줄(NMS=…), 문구 정의 한 줄(NMS_MSG="…",
#   줄 전체가 tests/lib.sh의 NMS_TEXT와 같을 때만), "#75"를 적은 설치기의 주석 줄, 스틱 README에서 "NEMESIS가 깔린 차"가 든 줄.
# 설치기의 다른 줄(문구를 주석으로 단 코드 줄 등)은 잡는다(PR #57 리뷰 3). 다른 흔적(KP_*, wireless.projection, 제보 등)은
# 그 줄들에서도 잡는다(앞의 grep은 예외 없이 본다)
TRACE_IN="$PKG $B/usb $B/scripts --include=*.sh --include=troubleShooter --include=*.json --include=*.txt"
check "NEMESIS·다른 차·제보 흔적 없음(모드·USB·빌드 스크립트. 설치기의 Korea Projection 패키지 확인(#13)·NEMESIS 거절(#75)과 스틱 README 안내·HMG-API 지우기 경고(#397)만 뺌)" \
  '! grep -rnE "KP_[A-Z]|korea-projection|KoreaProjection|CARS_OK|CARS_TRY|CARS_SEEN|req_tick|report\.req|carreport|wireless\.projection|제보|QR" $TRACE_IN && ! grep -rnE "NEMESIS|nemesis|korea\.projection" $TRACE_IN | grep -v "NEMESIS\.data" | grep -vE "^[^:]*/usb/troubleShooter:[0-9]+:KORPROJ=[$]ROOT/data/nemesis/apps/korea[.]projection$" | grep -vE "^[^:]*/usb/troubleShooter:[0-9]+:KORPROJ_MSG=\"$KORPROJ_TEXT\"$" | grep -vE "^[^:]*/usb/troubleShooter:[0-9]+:NMS=[$]ROOT/system/xbin/nemesis$" | grep -vE "^[^:]*/usb/troubleShooter:[0-9]+:NMS_MSG=\"$NMS_TEXT\"$" | grep -vE "^[^:]*/usb/troubleShooter:[0-9]+: *#.*#75" | grep -vE "^[^:]*/usb/README[.]txt:[0-9]+:.*NEMESIS에서 Korea Projection을 지우고 내비를 재부팅한 뒤" | grep -vE "^[^:]*/usb/README[.]txt:[0-9]+:.*(NEMESIS 1[.]1[67]|NEMESIS 비상 USB|NEMESIS를 지우|NEMESIS가 깔린 차)"'
# 정적 검사: 맨 위(함수 밖) 기본값 대입이 아래에서 정해지는 변수를 먼저 쓰지 않음, "> 파일 2>/dev/null" 순서가 없음
python3 $B/tests/tools/defuse-check.py $PKG > $T/defuse.out 2>&1; DEFRC=$?
check "정적 검사: 정의 전에 쓰는 변수·'> 파일 2>/dev/null' 순서가 모드 스크립트에 없음(tests/tools/defuse-check.py)" '[ $DEFRC = 0 ] && [ ! -s $T/defuse.out ]'
part "c ReportTest"
# 관리 앱: Report(상태 파일 읽기·판정 문구·상태표·재부팅 요청). android.* 없이 PC JVM으로 돈다
if command -v javac >/dev/null 2>&1; then
  J=$T/java; mkdir -p $J
  if javac -nowarn -encoding UTF-8 -d $J $B/app/java/io/github/jayparklab/nx4kor/Report.java $B/tests/ReportTest.java 2>$T/javac.err; then
    java -cp $J io.github.jayparklab.nx4kor.ReportTest > $T/java.out 2>&1; jr=$?
    grep -E "^FAIL" $T/java.out | sed 's/^/  [Java] /'
    check "관리 앱 ReportTest 전부($(grep -c "^ok" $T/java.out)개)" '[ $jr -eq 0 ]'
  else
    cat $T/javac.err; check "관리 앱 Report 컴파일" 'false'
  fi
else
  skip "ReportTest(javac 없음)"
fi

part "s 저장소 셸 파일 검사"
# 맥의 /bin/sh(bash 3.2)는 UTF-8 로캘에서 $VAR 바로 뒤의 한글 바이트를 이름으로 읽어 set -u로 멈춘다("USB�: unbound variable",
# PR #103 테스트 중). 이 테스트는 부른 쪽 로캘을 물려받아 C 로캘인 PC에서는 그 실패를 못 보므로, 셸 파일에 그 꼴(${VAR}로 써야 함)이
# 없는지 글자로 본다(#104). 차의 mksh·busybox에서도 ${VAR}는 같은 뜻이다. drivers/lib.sh의 make_retry도 이 테스트가 맥에서 돌리므로 넣는다
# 파일 목록은 정해 두지 않고 git이 아는 파일 중 셸 파일(.sh·워크플로 .yml, 또는 첫 줄이 #!…sh)을 모두 본다(PR #105 리뷰 1)
# (맥 bash 3.2는 $( ) 안의 case 패턴 끝 ")"를 잘못 읽으므로 앞에 "("를 붙인 꼴을 쓴다)
_shf=$(cd $B && git ls-files | while read -r f; do
  case $f in (*.sh|.github/workflows/*.yml) echo "$B/$f" ;; (*) head -1 "$f" 2>/dev/null | grep -q '^#!.*sh' && echo "$B/$f" ;; esac
done)
# 파일을 하나도 못 찾았을 때(git이 없는 곳 등) grep이 표준 입력을 기다리지 않게 /dev/null을 준다. 그때는 아래 대표 파일 확인이 실패한다(리뷰 2)
_ub=$(LC_ALL=C grep -n '\$[A-Za-z_][A-Za-z0-9_]*[^ -~]' $_shf < /dev/null)
_shn=$(echo "$_shf" | grep -c .)
check "  셸 파일(git이 아는 것 모두, ${_shn}개)에 \$VAR 바로 뒤 한글이 없음(맥 sh가 UTF-8 로캘에서 이름으로 읽어 멈춤, #104)" \
  '[ -z "$_ub" ] && echo "$_shf" | grep -q "/usb/troubleShooter$" && echo "$_shf" | grep -q "/tests/qemu/nx4init$" && echo "$_shf" | grep -q "/drivers/lib.sh$"' || echo "$_ub"
# 차의 셸(Android 4.4 mksh)에는 printf가 없다(mod/bin/status.sh 머리말). 차에서 도는 스크립트는 busybox의 printf(lib.sh의 $BB printf)만
# 쓰고 맨 printf를 쓰지 않는다(PR #129 리뷰 7: diag.sh가 $(printf '\t')로 탭을 만들어 차에서 탭이 빠짐). 주석 줄과 awk의 sprintf는 뺀다
_pf=$(LC_ALL=C grep -nE '(^|[^A-Za-z0-9_])printf([^A-Za-z0-9_]|$)' $B/mod/bin/*.sh $B/mod/scripts/*.sh $B/mod/svc/*.sh $B/usb/troubleShooter < /dev/null | grep -vE '^[^:]*:[0-9]+:[[:space:]]*#' | grep -vE '\$\{?(BB|_bb)\}? printf')
check "  차에서 도는 셸 스크립트(mod/bin·scripts·svc, usb/troubleShooter)에 맨 printf가 없음(차의 셸에 없어 busybox printf만 씀, PR #129 리뷰 7)" \
  '[ -z "$_pf" ] && grep -q "\$BB printf" $B/mod/svc/lib.sh' || echo "$_pf"
# PC에서 도는 스크립트(scripts/*.sh, 이 테스트가 맥에서 부르는 drivers/lib.sh)는 고정 /tmp 경로에 쓰지 않는다. 같은 PC에서 함께 도는
# 다른 테스트·빌드와 서로 덮는다(#124, PR #140 리뷰 1: check_cflags의 /tmp/cflags.sets 때문에 함께 돈 테스트가 FAIL). 임시 파일은
# mktemp나 변수로 둔다. 컨테이너(drivers/build-in-container.sh)와 QEMU 게스트(tests/qemu)는 저마다 떨어진 곳이라 뺀다. 주석 줄은 뺀다
_tp=$(LC_ALL=C grep -nE '(^|[^A-Za-z0-9_.])/tmp/' $B/scripts/*.sh $B/drivers/lib.sh < /dev/null | grep -vE '^[^:]*:[0-9]+:[[:space:]]*#')  # test-rule-ok: R4 고정 /tmp를 찾는 grep 식(쓰지 않음)
check "  PC에서 도는 스크립트(scripts/*.sh, drivers/lib.sh)에 고정 /tmp 경로가 없음(함께 도는 테스트·빌드끼리 덮음, PR #140 리뷰 1)" \
  '[ -z "$_tp" ] && grep -q "^check_cflags()" $B/drivers/lib.sh && [ -f $B/scripts/build.sh ]' || echo "$_tp"
# case의 [a-f] 같은 범위는 UTF-8 로캘에서 대문자까지 받으므로(맥 sh) VID:PID 확인은 글자를 늘어놓는다(#104)
check "  QEMU 테스트의 VID:PID 확인은 로캘에 기대는 범위([0-9a-f]) 없이 글자를 늘어놓음" \
  '! grep -q "\[0-9a-f\]" $B/scripts/qemu-dongle-test.sh && grep -q "\[0123456789abcdef\]" $B/scripts/qemu-dongle-test.sh'
# 호스트가 기록을 찾는 줄은 바이트로(LC_ALL=C) 찾는다: 맥 grep은 UTF-8 로캘에서 기록 원본의 한글 패턴을 못 찾아, 끝까지 돈 게스트를
# "끝까지 돌지 못했습니다"로 알렸다(PR #103 첫 실행, 리뷰 4)
check "  호스트의 기록 판정은 LC_ALL=C로 찾음(맥 grep이 UTF-8 로캘에서 기록의 한글 줄을 못 찾음)" \
  '[ "$(grep -c "LC_ALL=C grep -aq \"^== 끝\" \"\$LOG\"" $B/scripts/qemu-dongle-test.sh)" = 1 ] && grep -q "LC_ALL=C grep -av .\^== 끝." $B/scripts/qemu-dongle-test.sh && ! grep -q "^grep -a" $B/scripts/qemu-dongle-test.sh'
check "  게스트 init: 차 HAL 인자 그대로 insmod(우리 패치의 기본 KR), matrix는 국가 코드 없음(rtw_country_code= 빈 값)·HAL 인자만 채널 표와 5GHz 149번 AP 넷(국가 코드 없음 + hostapd KR 포함), interactive는 HAL 인자만, 결과 줄에 insmod·채널·rmmod(경고·멈춤 수)" \
  'grep -q "^HAL_ARGS=\"iface_name=wlan0 firmware_path=/data/misc/wifi/fw_bcmdhd.bin nvram_path=/data/misc/wifi/bcmdhd.cal clm_path=/system/wifi/89359.clm_blob\"" $B/tests/qemu/nx4init && grep -q "^  load none rtw_country_code=$" $B/tests/qemu/nx4init && grep -q "^  load none2 rtw_country_code=$" $B/tests/qemu/nx4init && [ "$(grep -c "^  load hal$" $B/tests/qemu/nx4init)" = 2 ] && ! grep -q "rtw_country_code=KR" $B/tests/qemu/nx4init && grep -q "ap a149 a 149 \"\"" $B/tests/qemu/nx4init && grep -q "ap a149kr a 149 KR" $B/tests/qemu/nx4init && grep -q "ap a149none a 149 \"\"" $B/tests/qemu/nx4init && grep -q "ap a149nonekr a 149 KR" $B/tests/qemu/nx4init && grep -q "echo \"-- rmmod 결과(\$1): 종료 코드 \$rc, 경고" $B/tests/qemu/nx4init && grep -q "echo \"-- 채널 결과(\$1)" $B/tests/qemu/nx4init && grep -q "echo \"-- insmod 결과(" $B/tests/qemu/nx4init'
part "v 테스트 규칙"
# 테스트 규칙(docs/development.md "테스트", #124)의 정적 검사(tests/tools/test-rules.py). 어긴 곳마다 "R<규칙>	<파일>:<줄>	<내용>",
# 끝에 "exceptions <수>"(# test-rule-ok: 표시가 붙은 줄 수). 규칙 번호는 문서의 규칙 번호(x는 예외 표시의 잘못: 규칙·까닭이 없거나,
# 적은 규칙을 그 줄이 어기지 않음)
_tab=$(printf '\t')
python3 -I $B/tests/tools/test-rules.py $B > $T/rules.out 2>&1; _rr=$?
_rx=$(sed -n 's/^exceptions //p' $T/rules.out)
rule_ok() { grep -q "^exceptions [0-9]" $T/rules.out && ! grep -q "^R$1$_tab" $T/rules.out; }
check "테스트 규칙 2: 영역 목록(AREAS)·tests/mod/*.sh·docs/development.md 코드 경로와 영역 표가 같고, 영역 파일의 머리·끝이 꼴대로, tests/lib.sh의 이름을 바꾸지 않고, 입구·tests/lib.sh에 테스트가 없음" \
  'rule_ok 2' || cat $T/rules.out
# 규칙 4의 저장소 아래 쓰기는 $B, 그리고 $B 아래를 담은 경로 변수(PKG 등)를 파일마다 모아 본다. status는 HK=$T/shook 아래에 쓰므로
# (static의 HK=$B/hooks/…와 다른 변수), 변수를 모든 파일에서 한데 모으면 이 테스트가 실패한다
check "테스트 규칙 4: 영역 파일·tests/lib.sh가 고정 /tmp 경로에, 저장소(\$B, 그리고 \$PKG 같은 그 아래 경로 변수) 아래에 쓰지 않음" 'rule_ok 4' || grep "^R4" $T/rules.out
check "테스트 규칙 5: 영역 파일·tests/lib.sh가 기계 전체의 프로세스를 보지 않음(ps의 -A·ax, pkill·killall)" 'rule_ok 5' || grep "^R5" $T/rules.out
check "테스트 규칙 6: scripts/build.sh는 build 영역의 bld로만 부름(HMGAPI_SRC에 쓰는 일은 build.sh의 잠금 안에서)" 'rule_ok 6' || grep "^R6" $T/rules.out
check "테스트 규칙 8: 영역 파일·tests/lib.sh가 인터넷에서 받지 않음(curl·wget·원격 git clone)" 'rule_ok 8' || grep "^R8" $T/rules.out
check "테스트 규칙 9: 테스트 이름에 실행마다 바뀌는 값(테스트 폴더 \$T, 그 아래 경로를 담은 변수, \$\$)이 없음" 'rule_ok 9' || grep "^R9" $T/rules.out
# 예외 표시의 수: 새 예외는 이 수를 함께 고치고 PR에 까닭을 적는다(리뷰에서 보이게). 표시는 "# test-rule-ok: R<규칙> <까닭>"이고
# 그 줄에서 적은 규칙만 건너뛴다(build.sh의 lkb R6, static·drivers의 /tmp 문구를 찾는 식 셋 R4)
_rxn=4
check "테스트 규칙 예외(# test-rule-ok: R<규칙> <까닭>)는 ${_rxn}개이고 모두 규칙·까닭이 있고 그 줄이 적은 규칙을 어김, 검사기 종료 코드가 어긴 곳 유무와 맞음" \
  'rule_ok x && [ "$_rx" = "$_rxn" ] && { { [ $_rr = 0 ] && ! grep -q "^R" $T/rules.out; } || { [ $_rr = 1 ] && grep -q "^R" $T/rules.out; }; }' || cat $T/rules.out
# 검사기 자기 테스트: 입구·tests/lib.sh·영역 파일·docs/development.md의 사본($T/rr)에 규칙마다 어김을 넣어 검사기가 모두 잡는지 본다.
# 손대지 않은 사본의 결과는 저장소 검사와 같아야 한다(사본이 검사에 쓰는 파일을 다 담았는지). 어김은 fetch 영역 사본의 끝(area_end 앞)에
# 넣고, 잡은 수는 손대지 않은 사본과의 차이로 센다(저장소가 이미 어긴 곳은 위 규칙 테스트가 알림).
# 고정 /tmp/는 이 파일이 규칙 4에 걸리지 않게 @TMP@로 적어 두고 바꿔 넣는다
rm -rf $T/rr; mkdir -p $T/rr/tests $T/rr/docs
cp -R $B/tests/mod $T/rr/tests/; cp $B/tests/mod-test.sh $B/tests/lib.sh $T/rr/tests/; cp $B/docs/development.md $T/rr/docs/
python3 -I $B/tests/tools/test-rules.py $T/rr > $T/rr0.out 2>&1; _rr0=$?
cat > $T/rr.inj <<'INJ'
T=$T/other
echo x > @TMP@nx4-x
echo x > $B/x
cp $T/a $B/mod/x
echo x > $PKG/x
ps -A | grep x
pkill -f x
sh $B/scripts/build.sh
curl -fsSL https://example.invalid/x -o $T/x
git clone https://example.invalid/y $T/y
true  # test-rule-ok:
true  # test-rule-ok: R4
echo x > $B/z  # test-rule-ok: R5 다른 규칙을 적은 표시
echo x > $B/w  # test-rule-ok: R4 이 규칙을 적은 표시
check "rr name $T/y" true
check "rr name $NH/y" true
ok "rr name $$"
if true; then
  check "rr name in if $T/z" true
  check "rr name cat $(cat $T/a)" true
  check "rr count $(grep -c x $T/a)개, $(ls $T | wc -l)개" true
fi
INJ
_tmpd=/t; _tmpd=${_tmpd}mp/
sed "s#@TMP@#$_tmpd#" $T/rr.inj > $T/rr.inj2
awk -v f=$T/rr.inj2 '/^area_end$/ { while ((getline l < f) > 0) print l } { print }' $T/rr/tests/mod/fetch.sh > $T/rr.fetch; mv $T/rr.fetch $T/rr/tests/mod/fetch.sh
printf '#!/bin/sh\n# zz\narea_begin static\narea_end\n' > $T/rr/tests/mod/zz.sh
printf '%s\n' 'check "lib" true' 'if true; then' '  check "lib in if" true' 'fi' >> $T/rr/tests/lib.sh
sed '/^| `fetch` |/d' $B/docs/development.md > $T/rr/docs/development.md
python3 -I $B/tests/tools/test-rules.py $T/rr > $T/rr1.out 2>&1; _rr1=$?
rrn() { echo $(( $(grep -c "^R$1$_tab$2" $T/rr1.out) - $(grep -c "^R$1$_tab$2" $T/rr0.out) )); }
check "테스트 규칙 검사기: 손대지 않은 사본의 결과가 저장소 검사와 같음(예외 수도), 어김을 넣은 사본은 종료 코드 1" \
  '[ $_rr0 = $_rr ] && cmp -s $T/rules.out $T/rr0.out && [ $_rr1 = 1 ]' || diff $T/rules.out $T/rr0.out
check "  규칙 2 어김을 모두 잡음: 목록에 없는 영역 파일·머리(area_begin 다른 이름)·둘째 줄, 표에서 빠진 영역, tests/lib.sh의 테스트(if 안에 들여쓴 것도), 영역 파일이 바꾼 T" \
  '[ "$(rrn 2 tests/mod/zz.sh)" = 3 ] && [ "$(rrn 2 docs/development.md)" = 1 ] && grep -q "^R2${_tab}docs/development.md:0${_tab}.*영역 fetch" $T/rr1.out && [ "$(rrn 2 tests/lib.sh)" = 2 ] && [ "$(rrn 2 tests/mod/fetch.sh)" = 1 ] && [ "$(rrn 2)" = 7 ]' || cat $T/rr1.out
# 규칙 4는 다섯: 고정 /tmp, > $B/x, cp … $B/mod/x, > $PKG/x(tests/lib.sh의 PKG=$B/mod), 다른 규칙(R5)을 적은 표시의 > $B/z.
# R4를 적은 표시의 > $B/w는 세지 않는다
check "  규칙 4·5·6·8 어김을 모두 잡음: 고정 /tmp 경로·\$B 아래 쓰기(>·cp)·\$B 아래를 담은 경로 변수(\$PKG) 아래 쓰기, ps의 -A·pkill, bld 밖 build.sh, curl·원격 git clone" \
  '[ "$(rrn 4 tests/mod/fetch.sh)" = 5 ] && [ "$(rrn 5 tests/mod/fetch.sh)" = 2 ] && [ "$(rrn 6 tests/mod/fetch.sh)" = 1 ] && [ "$(rrn 8 tests/mod/fetch.sh)" = 2 ]' || cat $T/rr1.out
check "  규칙 9 어김을 모두 잡음: 테스트 이름의 \$T, \$T 아래를 담은 다른 영역의 변수, \$\$, if 안에 들여쓴 check, 개수가 아닌 명령 치환(\$(cat \$T/…)). 개수 치환(grep -c·wc -l)은 받음" '[ "$(rrn 9 tests/mod/fetch.sh)" = 5 ] && ! grep -q "^R9${_tab}tests/mod/fetch.sh:$(grep -n "rr count" $T/rr/tests/mod/fetch.sh | cut -d: -f1)${_tab}" $T/rr1.out' || cat $T/rr1.out
check "  예외 표시의 잘못을 모두 잡음(규칙이 없음·까닭이 없음·그 줄이 어기지 않는 규칙을 적음), 표시는 적은 규칙만 건너뜀" \
  '[ "$(rrn x tests/mod/fetch.sh)" = 3 ] && grep -q "^Rx${_tab}tests/mod/fetch.sh:[0-9]*${_tab}쓰이지 않는 예외 표시(R5)" $T/rr1.out' || cat $T/rr1.out
area_end
