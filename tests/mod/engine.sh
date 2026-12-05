#!/bin/sh
# tests/mod/engine.sh: HMG-API 엔진(PC JVM)의 훅 계획과 판 차례(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh engine
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin engine
part "u1 엔진 컴파일·훅 계획(HookPlanCheck)"
if [ -n "$HMGAPI_SRC" ]; then
  mkengine
  # HMG-API 엔진의 훅 계획(#67): 이 모드와 공식 무선 모드 v2.2.0(그 훅 선언, tests/fixtures)를 NX4 map(차에서 만든 393점)에 함께 올린다.
  # 같은 지점을 둘 다 replace할 때만 뒤쪽이 꺼지므로(HookPlan), 우리 change·observe는 공식 모드와 함께 올라와야 한다
  javac --release 8 -Xlint:-options -nowarn -cp $T/eh -d $T/eh $B/tests/tools/HookPlanCheck.java 2>/dev/null
  hpc() { java -cp $T/eh HookPlanCheck "$1" $B/tests/fixtures/wireless-carplay-aa-2.2.0-hooks.json $B/tests/fixtures/nx4-map-points.txt > $T/hp.out 2>&1; echo $? > $T/hp.rc; }
  hpc $PKG/mod.json
  # #122: 공식 모드 픽스처를 키 프레임 요청이 든 판으로 올려 이 검사가 "dipo.carplay." 때문에 깨지면, 공식 모드가 같은 요청을 하게
  # 된 것이다. 그때 cp_key_frame 기본값을 끌지, 공식 모드가 같은 지점을 선언하면 이 모드가 스스로 비킬지 정한다(#122, PR #144 리뷰 3)
  check "HMG-API 훅 계획: NX4 map에서 이 모드와 공식 무선 모드 2.2.0이 함께 올라옴(거부 없음, 순서 nx4-kor 다음 wireless-carplay-aa, 계기판 8곳 change와 replace 함께, Stop은 observe 둘, iAP2 서버 receive_connect·receive_disconnect(#131)와 DiPO 디코더 실패·화면 시간 초과(#122)는 이 모드만, 런타임 load·load_library도 모드 중에는 이 모드만(#90))" \
    '[ "$(cat $T/hp.rc)" = 0 ] && grep -qx "order \[nx4-kor, wireless-carplay-aa\]" $T/hp.out && [ "$(grep -c "^hooks    framework.navigation_cluster.update_[a-z0-9_]*: nx4-kor (change), wireless-carplay-aa (replace) share it$" $T/hp.out)" = 8 ] && grep -qx "hooks    dipo.iap2_proxy.stop_route_guidance: nx4-kor (observe), wireless-carplay-aa (observe) share it" $T/hp.out && ! grep -q "won.t load" $T/hp.out && ! grep -q "iap2.service.receive_" $T/hp.out && ! grep -q "dipo.carplay." $T/hp.out && grep -qx "iap2.service.receive_connect" $B/tests/fixtures/nx4-map-points.txt && grep -qx "iap2.service.receive_disconnect" $B/tests/fixtures/nx4-map-points.txt && ! grep -q "framework.runtime." $T/hp.out && grep -qx "framework.runtime.load" $B/tests/fixtures/nx4-map-points.txt && grep -qx "framework.runtime.load_library" $B/tests/fixtures/nx4-map-points.txt' || cat $T/hp.out
  # 이 테스트가 막아야 할 것을 막는지: 우리가 계기판 한 곳을 replace로 걸면 공식 모드가 통째로 꺼진다
  python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); m["hooks"]["points"]["framework.navigation_cluster.update_tbt_info"]="replace"; json.dump(m, open(sys.argv[2],"w"))' $PKG/mod.json $T/mod-replace.json
  hpc $T/mod-replace.json
  check "  우리가 한 곳이라도 replace로 걸면 공식 무선 모드가 꺼짐(HookPlan이 거부, 이 테스트가 잡음)" \
    '[ "$(cat $T/hp.rc)" != 0 ] && grep -q "^hooks    wireless-carplay-aa won.t load: .*both replace" $T/hp.out' || cat $T/hp.out
  # 이 차의 map에 없는 지점을 걸면 우리 훅이 올라오지 않는다(map에 있는지는 위 393점으로 본다)
  python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); m["hooks"]["points"]["dipo.no_such_point"]="observe"; json.dump(m, open(sys.argv[2],"w"))' $PKG/mod.json $T/mod-nopoint.json
  hpc $T/mod-nopoint.json
  check "  NX4 map에 없는 지점을 걸면 이 모드의 훅이 올라오지 않음(그래서 위 9점과 iAP2 서버 2점(#131), DiPO 키 프레임 2점(#122)이 모두 map에 있어야 함)" \
    '[ "$(cat $T/hp.rc)" != 0 ] && grep -q "^hooks    nx4-kor won.t load: " $T/hp.out' || cat $T/hp.out
  # ClusterOut(#77)의 메서드마다 건너뛰기에 쓰는 지점 이름이 HMG-API Cluster가 그 메서드로 부르는 지점과 같은지(PR #78 리뷰 2)
  check "  ClusterOut의 메서드 8개가 HMG-API Cluster와 같은 지점 이름으로 건너뛰기를 봄" 'python3 - "$HS/core/runtime/java/hmgapi/hook/Cluster.java" "$B/hooks/src/io/github/jayparklab/nx4kor/hook/dipo/ClusterOut.java" <<PY
import re, sys
cl, out = open(sys.argv[1]).read(), open(sys.argv[2]).read()
want = {}
for name, body in re.findall(r"\n    public void (\w+)\((.*?)\n    }\n", cl, re.S):
    pts = re.findall(r"call\(\"(update_[a-z0-9_]+)\"", body)
    if pts: want[name] = pts[0]
got = {}
for name, body in re.findall(r"\n    void (\w+)\((.*?)\n    }\n", out, re.S):
    got[name] = re.findall(r"skip\(\"(update_[a-z0-9_]+)\"", body)[0]
assert got and all(want.get(k) == v for k, v in got.items()), (got, want)
PY'
  part "u5 HMG-API 판 차례(VerChk)"
  # HMG-API가 모드를 설치할 때 보는 판 차례(Packages.check의 Version, 낮은 판은 --force 없이 거절): 베타 판이 정식보다 낮고 서로 차례대로
  cat > $T/VerChk.java <<'J'
import hmgapi.engine.Version;
public class VerChk {
    public static void main(String[] a) {
        for (int i = 0; i + 1 < a.length; i++) {
            if (new Version(a[i]).compareTo(new Version(a[i + 1])) >= 0) { System.out.println("not lower: " + a[i] + " " + a[i + 1]); System.exit(1); }
        }
        System.out.println("ok");
    }
}
J
  javac --release 8 -Xlint:-options -nowarn -cp $T/eh -d $T/eh $T/VerChk.java 2>/dev/null
  java -cp $T/eh VerChk 2.0.2 2.0.3 2.0.4-beta.1 2.0.4-beta.2 2.0.4-beta.10 2.0.4 2.0.5-beta.1 > $T/verchk.out 2>&1
  check "HMG-API 판 차례(모드 설치가 보는 것): 2.0.3(꼬리 없는 v2.0.3-beta.1) < 2.0.4-beta.1 < 2.0.4-beta.2 < 2.0.4-beta.10 < 2.0.4 < 2.0.5-beta.1" 'grep -qx ok $T/verchk.out' || cat $T/verchk.out
  java -cp $T/eh VerChk 2.0.3-beta.2 2.0.3 > $T/verchk.out 2>&1
  check "  정식 2.0.3이 들어간 차에는 2.0.3-beta.2가 낮은 판(그래서 새 방식은 2.0.4-beta.1부터)" 'grep -qx ok $T/verchk.out' || cat $T/verchk.out
else
  skip "HMG-API 엔진 시험(훅 계획·판 차례)(HMGAPI_SRC 없음)"
fi
area_end
