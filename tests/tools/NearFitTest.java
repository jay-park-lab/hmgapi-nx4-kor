package io.github.jayparklab.nx4kor.hook.dipo;

import java.util.Arrays;

/**
 * tests/mod-test.sh (#67, PR #74 review 6): runs the near-turn picture choices KP's mod 2.4.10 added
 * (CpTurnsFit.nearDisplay roundabout 32 and the on-ramp default, onRampDefault, facilityNear), CpIcons, and the
 * near-turn distance (PR #87: near() itself with ordinary roads at 600 m, out past 650 m, expressway exits at 1050 m;
 * dynamicD and bar) and far turns as the picture too (#89, farBig: bar 90 past D, the put-off hold, the stale-dist
 * picture, a jump held whatever its distance, the icon for kinds with no picture; off is KP's way), no distance and the first
 * put-off as the picture until the first distance (#109), a kind change on the same turn keeping the first distance and D
 * (#108, staysNear too), and "no turn" (type 0) with an exit angle drawn as that turn, the U-turn picture from 157 degrees
 * (#136), and the start of the route (11, 18) as the straight picture, then the first turn's own picture (#150) on the PC.
 * Compiled with hooks/src against the same classpath as scripts/build-hooks.sh (HMG-API runtime, iAP2 stubs, android.jar).
 * Prints one line per case and "ok" at the end; exits 1 on the first failure.
 */
public class NearFitTest {
    static int n;

    static void is(boolean c, String what) {
        n++;
        if (!c) {
            System.out.println("FAIL " + what);
            System.exit(1);
        }
        System.out.println("ok " + what);
    }

    static boolean eq(int[] got, int... want) {
        return Arrays.equals(got, want);
    }

    /** one phone update with distNext m for the maneuver (same turn, a fresh item 10), then near() as turn() asks it */
    static int[] nearAt(CpTurnsFit f, CpTurnsFit.Update u, CpTurnsFit.Maneuver x, int m) {
        f.clock += 1000L;
        u.distNext = m;
        u.distNextSeen = true;
        u.distNextFresh = true;
        return f.near(7, u, x, x.type == 23 ? 164 : 70);
    }

    public static void main(String[] a) {
        java.util.List<String> lines = new java.util.ArrayList<String>();
        LaneSession quiet = new LaneSession(1, lines::add);
        quiet.callback(false, false);
        quiet.summary("end");
        is(lines.get(lines.size() - 1).contains("session=1 end received=0 noBody=0 noGroup=0 emptyList=0 requested=0"), "session without lane 122");
        LaneSession lanes = new LaneSession(2, lines::add);
        lanes.callback(true, true);
        lanes.callback(true, false);
        lanes.emptyGroup();
        lanes.callback(true, false);
        lanes.output(0, 0);
        for (int i = 0; i < 700; i++) {
            lanes.callback(true, false);
            lanes.output(i, 3);
        }
        lanes.summary("end");
        is(lines.get(lines.size() - 1).endsWith("session=2 end received=703 noBody=1 noGroup=1 emptyList=1 requested=700 lastIndex=699 lastCount=3 bytesRead=0 bytesUnread=0"), "lane 122 totals at session end");
        LaneSession fresh = new LaneSession(3, lines::add);
        fresh.callback(false, false);
        is(lines.get(lines.size() - 1).endsWith("session=3 guidance received=0 noBody=0 noGroup=0 emptyList=0 requested=0 lastIndex=-1 lastCount=0 bytesRead=0 bytesUnread=0"), "new session resets counters");
        for (int type : new int[] { 1, 5 }) {
            com.tcc.iap2.Iap2NotiMsg msg = new com.tcc.iap2.Iap2NotiMsg();
            msg.getItemGroup().add(12, type, new int[] { 0 });
            CpTurnsFit.Maneuver turn = new CpTurnsFit.Maneuver(1, 0, msg);
            is(turn.hasLane && turn.linkedLane == 0, "linked lane zero, item 12 type " + type);
            com.tcc.iap2.Iap2NotiMsg next = new com.tcc.iap2.Iap2NotiMsg();
            next.getItemGroup().add(12, type, new int[] { 7 });
            turn.read(1, 0, next);
            is(turn.hasLane && turn.linkedLane == 7, "linked lane seven, item 12 type " + type);
            turn.read(1, 0, new com.tcc.iap2.Iap2NotiMsg());
            is(turn.hasLane && turn.linkedLane == 7, "partial update keeps lane, type " + type);
        }
        // roundabout 32 (2.4.10 L-1): right-hand traffic (side 0) with an exit angle, not when entering (type 6)
        is(eq(CpTurnsFit.nearDisplay(33, 0, 1, 90, 105), 32, 4, 12), "roundabout, side 0, exit 90: 32, bit 4, slot 12");
        is(eq(CpTurnsFit.nearDisplay(33, 0, 1, -90, 105), 32, 11, 36), "roundabout, side 0, exit -90: 32, bit 11, slot 36");
        is(eq(CpTurnsFit.nearDisplay(6, 0, 1, 90, 105), 105, 4, 12), "entering a roundabout (type 6): the exit icon stays");
        is(eq(CpTurnsFit.nearDisplay(33, 0, 1, 0, 105), 105, 0, 0), "roundabout without an exit angle: the exit icon stays");
        is(eq(CpTurnsFit.nearDisplay(33, 1, 1, 90, 105), 105, 4, 12), "left-hand traffic (side 1): the exit icon stays");
        is(CpTurnsFit.nearDisplay(33, 0, 1, 90, TurnArrow.NONE) == null, "roundabout with no icon: no near-turn picture");

        // on-ramp without an angle (2.4.10 L-2): the stock right on-ramp shape, its mirror for left-hand traffic
        is(eq(CpTurnsFit.nearDisplay(9, 0, 0, 0, 160), 13, 1, 3), "on-ramp, no angle, side 0: 13, bit 1, slot 3 (22.5 degrees)");
        is(eq(CpTurnsFit.nearDisplay(9, 1, 0, 0, 160), 13, 14, 45), "on-ramp, no angle, side 1: 13, bit 14, slot 45 (337.5 degrees)");
        is(eq(CpTurnsFit.nearDisplay(9, 0, 0, 45, 0), 13, 2, 6), "on-ramp with an angle: that angle, as before");
        is(CpTurnsFit.onRampDefault(9, 0) && !CpTurnsFit.onRampDefault(9, 45) && !CpTurnsFit.onRampDefault(3, 0),
                "onRampDefault: only an on-ramp without an angle");

        // underpass 46 (left or right) and overpass 44 (left only), 2.4.10 T1-1
        int[] left = CpTurnsFit.nearDisplay(1, 0, 0, -90, 70), right = CpTurnsFit.nearDisplay(2, 0, 0, 90, 67);
        is(eq(left, 13, 11, 36) && eq(right, 13, 4, 12), "left / right turn: 13 at slot 36 / 12");
        is(eq(CpTurnsFit.facilityNear(1, null, "해찬나래지하차도", left), 46, 36), "left turn into an underpass (road name): 46, slot 36");
        is(eq(CpTurnsFit.facilityNear(2, "지하도로 이용", null, right), 46, 12), "right turn into an underpass (guidance text): 46, slot 12");
        is(eq(CpTurnsFit.facilityNear(1, "", "서부고가도로", left), 44, 36), "left turn onto an overpass: 44, slot 36");
        is(CpTurnsFit.facilityNear(2, "", "서부고가도로", right) == null, "right turn onto an overpass: unchanged (no stock value seen)");
        is(eq(CpTurnsFit.facilityNear(13, null, "OO지하차도", CpTurnsFit.nearDisplay(13, 0, 0, 0, 0)), 46, 36),
                "keep left (fork, slot 45) into an underpass: 46, slot 36");
        is(CpTurnsFit.facilityNear(2, null, "해찬나래지하차도 방면", right) == null, "\"해찬나래지하차도 방면\" (the one name a phone sent): unchanged");
        is(CpTurnsFit.facilityNear(1, "측도 이용", "OO지하차도", left) == null, "a not-into word in the other text: unchanged");
        is(CpTurnsFit.facilityNear(1, "OO지하차도", "OO고가도로", left) == null, "both facility words: unchanged");
        is(CpTurnsFit.facilityNear(1, "좌회전", "OO로", left) == null && CpTurnsFit.facilityNear(1, null, null, left) == null,
                "no facility word: unchanged");
        is(CpTurnsFit.facilityNear(3, null, "OO지하차도", CpTurnsFit.nearDisplay(3, 0, 0, 0, 65)) == null, "straight ahead: unchanged");

        // 회전 없음(0)에 나가는 길 각도가 오면 그 각도의 회전(#136, 2026-12-03 TMAP: 종류 0, exit -120). 각도가 없으면 그대로 아이콘
        is(eq(CpTurnsFit.nearDisplay(0, 0, 0, -120, 69), 13, 10, 33), "no turn (0) with exit -120 (TMAP, #136): 13, bit 10, slot 33");
        is(eq(CpTurnsFit.nearDisplay(0, 0, 0, 90, 67), 13, 4, 12), "no turn (0) with exit 90: 13 at slot 12, like a right turn");
        is(CpTurnsFit.nearDisplay(0, 0, 0, 0, TurnArrow.NONE) == null, "no turn (0) without an angle: no near-turn picture (the icon)");
        is(eq(CpTurnsFit.nearDisplay(0, 0, 1, 90, 105), 32, 4, 12), "no turn (0) at a roundabout (junction 1): the roundabout picture as before");
        // #150(2026-12-07 사용자 결정): 출발(11·18)은 직진 큰 그림(13, 비트 0, 칸 0). 각도가 와도(PR #138 리뷰 1의 30·-90), 왼쪽 통행이어도
        // 직진이다(case 0에 휩쓸려 그 각도의 그림이 되면 실패하게 각도를 넣음). 종류 3(직진)의 각도 없는 그림과 같다
        is(eq(CpTurnsFit.nearDisplay(11, 0, 0, 0, 1), 13, 0, 0) && eq(CpTurnsFit.nearDisplay(18, 0, 0, 0, 72), 13, 0, 0)
                && eq(CpTurnsFit.nearDisplay(11, 0, 0, 30, 1), 13, 0, 0) && eq(CpTurnsFit.nearDisplay(18, 0, 0, -90, 72), 13, 0, 0)
                && eq(CpTurnsFit.nearDisplay(11, 1, 0, 0, 1), 13, 0, 0) && eq(CpTurnsFit.nearDisplay(18, 1, 0, 180, 73), 13, 0, 0),
                "start (11, 18), with an exit angle (30, -90, 180) or none, either side: the straight picture 13, bit 0, slot 0 (#150)");
        // 회전교차로(교차로 종류 1)의 출발도 직진: 전에는 회전교차로 갈래가 받아 아이콘 1을 그림 번호로 보냈다(11, 각도 없음 → {1, 0, 0})
        is(eq(CpTurnsFit.nearDisplay(11, 0, 1, 0, 1), 13, 0, 0) && eq(CpTurnsFit.nearDisplay(18, 0, 1, 90, 99), 13, 0, 0),
                "start (11, 18) at a roundabout (junction 1): the straight picture, not the roundabout branch (#150)");
        is(Arrays.equals(CpTurnsFit.nearDisplay(11, 0, 0, 0, 1), CpTurnsFit.nearDisplay(3, 0, 0, 0, 65)),
                "start (11): the same picture as straight ahead (3) without an angle (#150)");
        is(CpTurnsFit.facilityNear(11, null, "OO지하차도", CpTurnsFit.nearDisplay(11, 0, 0, 0, 1)) == null,
                "start (11): no underpass / overpass picture (#150)");
        // PR #138 리뷰 2: TurnArrow.pick이 유턴(72/73)을 고르는 157도부터는 유턴 그림(유턴 4와 같음), 156도까지는 그 각도의 회전
        is(eq(CpTurnsFit.nearDisplay(0, 0, 0, -157, 72), 31, -1, 36) && TurnArrow.pick(0, 0, 0, -157) == 72
                && eq(CpTurnsFit.nearDisplay(0, 0, 0, 170, 72), 31, -1, 36) && eq(CpTurnsFit.nearDisplay(0, 0, 0, 200, 72), 31, -1, 36)
                && eq(CpTurnsFit.nearDisplay(0, 1, 0, 180, 73), 31, -1, 12) && TurnArrow.pick(0, 1, 0, 180) == 73,
                "no turn (0) from 157 degrees (-157, 170, 200 = 160, 180 left-hand): the U-turn picture 31 as type 4, where the icon is the U-turn");
        int[] n156 = CpTurnsFit.nearDisplay(0, 0, 0, -156, 69);
        is(n156 != null && n156[0] == 13 && TurnArrow.pick(0, 0, 0, -156) == 69,
                "no turn (0) at -156: still the turn picture 13, where the icon is the sharp left 69");
        is(CpTurnsFit.facilityNear(0, null, "OO지하차도", CpTurnsFit.nearDisplay(0, 0, 0, -90, 70)) == null,
                "no turn (0) with an angle: no underpass / overpass picture (not a left / right kind)");
        is(CpTurnsFit.facilityNear(23, null, "OO지하차도", CpTurnsFit.nearDisplay(23, 0, 0, 0, 164)) == null, "highway exit (17): unchanged");
        is(CpTurnsFit.facilityNear(1, null, "OO지하차도", null) == null, "no near-turn picture: unchanged");
        is(CpTurnsFit.FACILITY_NOT_WORDS.length == 18, "18 not-into words");

        // CpIcons: KP's exactIcon (spot checks of the stock Korean table) and distStrState (log only)
        is(CpIcons.exactIcon(1, 0, 0, -90, 0) == 70 && CpIcons.exactIcon(2, 0, 0, 90, 0) == 67, "exactIcon left / right turn: 70 / 67");
        is(CpIcons.exactIcon(9, 0, 0, 0, 0) == 160 && CpIcons.exactIcon(22, 0, 0, 0, 0) == 165 && CpIcons.exactIcon(23, 0, 0, 0, 0) == 164,
                "exactIcon on-ramp 160, highway exit left 165 / right 164 (Korean stock)");
        is(CpIcons.exactIcon(12, 0, 0, 0, 2) == 3 && CpIcons.exactIcon(1, 0, 1, -90, 0) == 0, "exactIcon arrived 3, not in the table 0");
        is(CpIcons.distStrState(null) == 0 && CpIcons.distStrState("") == 0, "distStrState: none 0");
        is(CpIcons.distStrState("300") == 1 && CpIcons.distStrState("1.2") == 1, "distStrState: a number 1");
        is(CpIcons.distStrState("-1") == 2 && CpIcons.distStrState("NaN") == 2 && CpIcons.distStrState("Infinity") == 2
                && CpIcons.distStrState("1,2") == 2 && CpIcons.distStrState("abc") == 2, "distStrState: negative, NaN, infinite or not a number 2");

        // 곧 회전 거리(2026-11-26, PR #87 리뷰 5): 일반 600m, 고속도로 출구 1050m, 들어갈 때 D, 나갈 때 D + 50. near()를 직접 부른다
        is(CpTurnsFit.D_GENERAL == 600 && CpTurnsFit.D_EXPRESSWAY == 1050, "D: ordinary roads 600 m, expressway exits 1050 m");
        is(CpTurnsFit.dynamicD(CpTurnsFit.D_GENERAL, 900) == 600 && CpTurnsFit.dynamicD(CpTurnsFit.D_GENERAL, 450) == 450
                && CpTurnsFit.dynamicD(CpTurnsFit.D_GENERAL, 10) == CpTurnsFit.D_MIN, "dynamicD: 600 at most, the first distance when shorter, D_MIN at least");
        is(CpTurnsFit.bar(600, 600) == 90 && CpTurnsFit.bar(540, 600) == 90 && CpTurnsFit.bar(539, 600) == 80
                && CpTurnsFit.bar(300, 600) == 50 && CpTurnsFit.bar(59, 600) == 10, "bar over 600 m: 90 down to 10, a step every 60 m");
        CpTurnsFit f = new CpTurnsFit(null, null, null);
        f.clock = 1000L;
        CpTurnsFit.Update u = new CpTurnsFit.Update(0, null);
        CpTurnsFit.Maneuver turn = new CpTurnsFit.Maneuver(0, 0, null);
        turn.type = 1;   // left turn, no exit angle
        is(nearAt(f, u, turn, 900) == null && nearAt(f, u, turn, 601) == null, "left turn 900 m, 601 m: far card");
        int[] in = nearAt(f, u, turn, 600);
        is(in != null && in[0] == 13 && in[3] == 90 && in[4] == 600, "left turn at 600 m: near view 13, bar 90, D 600");
        is(nearAt(f, u, turn, 650) != null && nearAt(f, u, turn, 651) == null, "on the way back: near up to 650 m (D + 50), far at 651 m");
        CpTurnsFit.Update ue = new CpTurnsFit.Update(0, null);
        CpTurnsFit.Maneuver exit = new CpTurnsFit.Maneuver(0, 0, null);
        exit.type = 23;   // right expressway exit
        is(nearAt(f, ue, exit, 2000) == null && nearAt(f, ue, exit, 1051) == null, "expressway exit 2000 m, 1051 m: far card");
        int[] ex = nearAt(f, ue, exit, 1050);
        is(ex != null && ex[0] == 17 && ex[4] == 1050, "expressway exit at 1050 m: near view 17, D 1050 (unchanged)");

        // 먼 회전도 큰 그림(#89, 2026-11-27): farBig이면 D 밖도 같은 그림에 막대 90, D부터 줄어듦. 끄면 위처럼 먼 회전 칸(KP)
        CpTurnsFit g = new CpTurnsFit(null, null, null);
        g.farBig = true;
        g.clock = 1000L;
        CpTurnsFit.Update ub = new CpTurnsFit.Update(0, null);
        int[] far = nearAt(g, ub, turn, 2400);
        is(far != null && far[0] == 13 && far[3] == 90 && far[4] == 600 && "far-big".equals(g.nearWhy),
                "farBig, left turn 2400 m: near view 13, bar 90, D 600 (far-big)");
        int[] at = nearAt(g, ub, turn, 600), below = nearAt(g, ub, turn, 539);
        is(at != null && at[3] == 90 && "in-d".equals(g.nearWhy) && below != null && below[3] == 80,
                "farBig: in D from 600 m as before, bar 80 at 539 m");
        is(Arrays.equals(Arrays.copyOf(far, 3), Arrays.copyOf(at, 3)), "farBig: the far picture is the same picture (display, side, slot) as the near one");
        CpTurnsFit.Update ube = new CpTurnsFit.Update(0, null);
        int[] fex = nearAt(g, ube, exit, 5000);
        is(fex != null && fex[0] == 17 && fex[3] == 90 && fex[4] == 1050, "farBig, expressway exit 5000 m: near view 17, bar 90, D 1050");
        CpTurnsFit.Maneuver dest = new CpTurnsFit.Maneuver(0, 0, null);
        dest.type = 12;   // arrive at destination: no near-turn picture
        is(nearAt(g, new CpTurnsFit.Update(0, null), dest, 900) == null && "type".equals(g.nearWhy),
                "farBig, destination 900 m: the icon still (no picture for the kind)");
        // #136: TMAP의 회전 없음(0) + exit -120(2026-12-03 19:32~19:36 차 기록, 338 m → 11 m). 전에는 내내 아이콘 칸(far (type))
        CpTurnsFit.Maneuver noTurn = new CpTurnsFit.Maneuver(0, 0, null);
        noTurn.type = 0;
        noTurn.exit = -120;
        CpTurnsFit.Update u0 = new CpTurnsFit.Update(0, null);
        int[] n338 = nearAt(g, u0, noTurn, 338);
        is(n338 != null && n338[0] == 13 && n338[2] == 33 && n338[3] == 90 && n338[4] == 338 && "in-d".equals(g.nearWhy),
                "farBig, no turn (0) exit -120 first at 338 m (TMAP, #136): the picture at slot 33, bar 90, D 338");
        int[] n11 = nearAt(g, u0, noTurn, 11);
        is(n11 != null && n11[2] == 33 && n11[3] == 10, "then 11 m: the same picture, bar 10");
        noTurn.exit = 0;
        is(nearAt(g, new CpTurnsFit.Update(0, null), noTurn, 300) == null && "type".equals(g.nearWhy),
                "farBig, no turn (0) without an angle at 300 m: the icon still");
        noTurn.exit = -120;
        g.farBig = false;
        is(nearAt(g, new CpTurnsFit.Update(0, null), noTurn, 338) != null, "farBig off, no turn (0) exit -120 at 338 m: the near picture too");
        g.farBig = true;
        // #150: Apple 지도의 첫 회전이 출발(11), 남은 거리 3 m(2026-12-03 09:14:46 차 기록 `maneuver 0 type 11 remain 3m`). 전에는
        // 아이콘 칸(`-> far (type)`, display 1)이었다. 이제 직진 큰 그림(13, 옆길 비트 0 = side 1, 칸 0). 처음 거리가 3 m라 D는 바닥 30 m, 막대 10
        CpTurnsFit.Maneuver start = new CpTurnsFit.Maneuver(0, 0, null);
        start.type = 11;
        CpTurnsFit.Update ust = new CpTurnsFit.Update(0, null);
        ust.list = new int[] { 0 };
        int[] st3 = nearAt(g, ust, start, 3);
        is(st3 != null && st3[0] == 13 && st3[1] == 1 && st3[2] == 0 && st3[3] == 10 && st3[4] == CpTurnsFit.D_MIN && "in-d".equals(g.nearWhy),
                "farBig, start (11) first at 3 m (Apple Maps, #150): the straight picture 13, side 1, slot 0, bar 10, D 30 (in-d)");
        // 출발 뒤 첫 안내(회전 번호가 바뀜): 그 안내의 그림과 그 안내의 D로 넘어간다(출발의 처음 거리·D 30을 이어 가지 않음)
        ust.list = new int[] { 1 };
        CpTurnsFit.Maneuver firstRight = new CpTurnsFit.Maneuver(0, 0, null);
        firstRight.type = 2;
        int[] fr = nearAt(g, ust, firstRight, 450);
        is(fr != null && fr[0] == 13 && fr[2] == 12 && fr[3] == 90 && fr[4] == 450 && "in-d".equals(g.nearWhy),
                "start then the first turn (right, 450 m): the right turn's picture at slot 12, D 450, bar 90 (#150)");
        int[] frFar = nearAt(g, new CpTurnsFit.Update(0, null), firstRight, 2000);
        is(frFar != null && frFar[2] == 12 && frFar[3] == 90 && frFar[4] == 600, "a first turn past D: its far-big picture (slot 12, D 600)");
        // 같은 번호에서 종류만 출발 → 좌회전으로 바뀌어도 그림은 새 종류의 것(번호가 같아 처음 거리는 이어 감, #108)
        CpTurnsFit.Update usk = new CpTurnsFit.Update(0, null);
        usk.list = new int[] { 0 };
        nearAt(g, usk, start, 300);
        CpTurnsFit.Maneuver sameLeft = new CpTurnsFit.Maneuver(0, 0, null);
        sameLeft.type = 1;
        int[] sl = nearAt(g, usk, sameLeft, 290);
        is(sl != null && sl[0] == 13 && sl[2] == 36 && sl[4] == 300, "start (11) at 300 m, then the same number as a left turn: the left turn's picture (slot 36), D 300 kept");
        // 출발 18(StartRouteWithUTurn)도 직진 그림. 거리가 없을 때(no-dist)와 farBig을 끈 D 안도 그림
        CpTurnsFit.Maneuver startU = new CpTurnsFit.Maneuver(0, 0, null);
        startU.type = 18;
        int[] s18 = nearAt(g, new CpTurnsFit.Update(0, null), startU, 1200);
        is(s18 != null && s18[0] == 13 && s18[2] == 0 && s18[3] == 90 && s18[4] == 600 && "far-big".equals(g.nearWhy),
                "farBig, start (18) at 1200 m: the straight picture, bar 90, D 600 (far-big)");
        g.clock += 1000L;
        int[] sNd = g.near(7, new CpTurnsFit.Update(0, null), start, 1);
        is(sNd != null && sNd[0] == 13 && sNd[2] == 0 && sNd[3] == 90 && "no-dist".equals(g.nearWhy),
                "farBig, start (11) with no distance yet: the straight picture, bar 90 (no-dist)");
        g.farBig = false;
        int[] sOff = nearAt(g, new CpTurnsFit.Update(0, null), start, 3);
        is(sOff != null && sOff[0] == 13 && sOff[2] == 0, "farBig off, start (11) at 3 m (in D): the straight picture too");
        is(nearAt(g, new CpTurnsFit.Update(0, null), startU, 1200) == null && "far".equals(g.nearWhy),
                "farBig off, start (18) at 1200 m (past D): the far card (KP)");
        g.farBig = true;
        // PR #153 리뷰 1: 출발의 남은 거리 0은 "아직 거리 없음"(turn()이 보이는 거리 0을 그렇게 봄). 0 m로 받으면 D 30·막대 10이 되고,
        // 같은 번호에 실제 거리(250)가 오면 막대 10 그림을 한 번 붙잡았다(jump-hold). 이제 0은 거리 없음의 그림(막대 90), 250은 새로 시작
        CpTurnsFit.Update uz = new CpTurnsFit.Update(0, null);
        uz.list = new int[] { 0 };
        int[] z0 = nearAt(g, uz, start, 0);
        is(z0 != null && z0[0] == 13 && z0[2] == 0 && z0[3] == 90 && z0[4] == 600 && "no-dist".equals(g.nearWhy),
                "farBig, start (11) with item 10 = 0: no distance yet, the straight picture with bar 90 (PR #153 review 1)");
        int[] z250 = nearAt(g, uz, start, 250);
        is(z250 != null && !g.nearHeld && z250[3] == 90 && z250[4] == 250 && "in-d".equals(g.nearWhy),
                "then 250 m on the same start: in D, D 250, bar 90, not held (no jump-hold from 0)");
        int[] z240 = nearAt(g, uz, start, 240);
        is(z240 != null && z240[3] == 90 && z240[4] == 250, "then 240 m: D 250 kept, bar 90");
        CpTurnsFit.Update uz18 = new CpTurnsFit.Update(0, null);
        is(eq(nearAt(g, uz18, startU, 0), 13, 1, 0, 90, 600) && "no-dist".equals(g.nearWhy), "farBig, start (18) with item 10 = 0: the same");
        g.farBig = false;
        is(nearAt(g, new CpTurnsFit.Update(0, null), start, 0) == null && "no-dist".equals(g.nearWhy),
                "farBig off, start (11) with item 10 = 0: the icon (no distance, KP)");
        g.farBig = true;
        int[] l0 = nearAt(g, new CpTurnsFit.Update(0, null), turn, 0);
        is(l0 != null && l0[3] == 10 && l0[4] == CpTurnsFit.D_MIN && "in-d".equals(g.nearWhy),
                "a left turn with item 10 = 0: still 0 m (D 30, bar 10); only a start takes 0 as no distance");
        // PR #153 리뷰 3: 이미 거리를 받아 그리던 출발이 0까지 세어 내려가면 0은 0 m다(막대가 다시 차지 않음). 거리 없음은 처음 받은 0만
        CpTurnsFit.Update ud = new CpTurnsFit.Update(0, null);
        ud.list = new int[] { 0 };
        nearAt(g, ud, start, 3);
        nearAt(g, ud, start, 2);
        nearAt(g, ud, start, 1);
        int[] d0 = nearAt(g, ud, start, 0), d00 = nearAt(g, ud, start, 0);
        is(eq(d0, 13, 1, 0, 10, CpTurnsFit.D_MIN) && eq(d00, 13, 1, 0, 10, CpTurnsFit.D_MIN) && "in-d".equals(g.nearWhy),
                "farBig, start counting 3, 2, 1 m down to 0, 0: still bar 10, D 30 (in-d), not refilled to 90 (PR #153 review 3)");
        ud.list = new int[] { 1 };
        int[] dNext = nearAt(g, ud, firstRight, 400);
        is(dNext != null && dNext[2] == 12 && dNext[3] == 90 && dNext[4] == 400 && "in-d".equals(g.nearWhy),
                "then the first turn (right, 400 m): its picture, D 400, bar 90");
        CpTurnsFit.Update ud40 = new CpTurnsFit.Update(0, null);
        int[] a40 = nearAt(g, ud40, start, 40), a20 = nearAt(g, ud40, start, 20), a0 = nearAt(g, ud40, start, 0);
        is(a40[3] == 90 && a20[3] == 50 && a0[3] == 10 && a0[4] == 40, "farBig, start 40, 20, 0 m: bar 90, 50, 10 (D 40 kept)");
        // PR #153 리뷰 4: 같은 번호에서 종류만 11 → 18로 바뀐 0도 같은 출발이다(#108과 같은 회전 번호 기준). 막대가 다시 차지 않음
        CpTurnsFit.Update uk18 = new CpTurnsFit.Update(0, null);
        uk18.list = new int[] { 0 };
        nearAt(g, uk18, start, 3);
        int[] k18 = nearAt(g, uk18, startU, 0);
        is(eq(k18, 13, 1, 0, 10, CpTurnsFit.D_MIN) && "in-d".equals(g.nearWhy),
                "farBig, start (11) at 3 m, then the same number as 18 at 0: still bar 10, D 30 (in-d), not no-dist (PR #153 review 4)");
        g.farBig = false;
        CpTurnsFit.Update ukOff = new CpTurnsFit.Update(0, null);
        ukOff.list = new int[] { 0 };
        nearAt(g, ukOff, start, 3);
        is(eq(nearAt(g, ukOff, startU, 0), 13, 1, 0, 10, CpTurnsFit.D_MIN),
                "farBig off, start (11) at 3 m, then the same number as 18 at 0: the picture with bar 10, not the icon card");
        CpTurnsFit.Update udOff = new CpTurnsFit.Update(0, null);
        nearAt(g, udOff, start, 3);
        int[] off0 = nearAt(g, udOff, start, 0);
        is(eq(off0, 13, 1, 0, 10, CpTurnsFit.D_MIN), "farBig off, start 3 m then 0: the picture with bar 10, not the icon card");
        g.farBig = true;
        CpTurnsFit.Update un = new CpTurnsFit.Update(0, null);
        g.clock += 1000L;
        int[] nd = g.near(7, un, turn, 70);
        is(nd != null && nd[0] == 13 && nd[3] == 90 && nd[4] == 600 && "no-dist".equals(g.nearWhy),
                "farBig, no distance yet (a guidance start, #109): the picture, bar 90, D 600, not the icon card");
        // 네이버 지도는 안내를 시작하고 21초, 109초 뒤에 첫 거리를 보냈다(2026-12-03 beta.6 차): 그때까지 그림 그대로(#109, 5초 제한 없음)
        g.clock += 109_000L;
        int[] late = g.near(7, un, turn, 70);
        is(late != null && late[0] == 13 && late[3] == 90 && "no-dist".equals(g.nearWhy),
                "farBig, still no distance 109 s after the start (Naver Map, #109): the picture, bar 90, not the icon card");
        int[] first = nearAt(g, un, turn, 1500);
        is(first != null && first[3] == 90 && "far-big".equals(g.nearWhy), "then the first distance 1500 m: far-big, bar 90");
        un.nearForget();
        un.distNextSeen = false;
        un.distNext = -1;
        g.clock += 1000L;
        is(g.near(7, un, turn, 70) != null, "a new route (nearForget) with no distance: the picture again");
        is(g.near(7, new CpTurnsFit.Update(0, null), dest, 70) == null, "farBig, no distance, destination: the icon still (no picture for the kind)");
        g.farBig = false;
        is(g.near(7, new CpTurnsFit.Update(0, null), turn, 70) == null && "no-dist".equals(g.nearWhy), "farBig off, no distance: the icon (KP)");
        g.farBig = true;
        // 회전이 바뀌는 갱신(네이버 지도 꼴): 새 회전의 첫 거리가 앞 회전의 마지막 값과 같으면 put-off. farBig이고 이미 그린 것이
        // 있으면 계기판을 그대로 둔다(nearHeld). 그 뒤 refresh가 같은 묵은 거리로 다시 물으면(stale-dist) 새 회전의 그림, 막대 90
        CpTurnsFit h = new CpTurnsFit(null, null, null);
        h.farBig = true;
        h.shown = true;
        h.clock = 1000L;
        CpTurnsFit.Update uc = new CpTurnsFit.Update(0, null);
        uc.list = new int[] { 30 };
        is(nearAt(h, uc, turn, 93) != null && "in-d".equals(h.nearWhy), "turn 30 at 93 m: near view");
        uc.list = new int[] { 33 };
        CpTurnsFit.Maneuver rturn = new CpTurnsFit.Maneuver(0, 0, null);
        rturn.type = 2;   // right turn
        int[] po = nearAt(h, uc, rturn, 93);
        is(po == null && "put-off".equals(h.nearWhy) && h.nearHeld, "next turn 33 with the last value 93 m: put-off, the frame kept (nearHeld)");
        h.clock += 1000L;
        int[] st = h.near(7, uc, rturn, 67);
        is(st != null && st[0] == 13 && st[3] == 90 && !h.nearHeld && "stale-dist".equals(h.nearWhy),
                "refresh with the same old distance: stale-dist, turn 33's picture with bar 90 (no icon card)");
        int[] real = nearAt(h, uc, rturn, 61);
        is(real != null && real[3] == 90 && real[4] == 61 && "in-d".equals(h.nearWhy), "the real 61 m: in D, D 61, bar 90");
        // PR #94 리뷰 4: 아직 그린 것이 없으면(shown false) 미루기는 붙잡지 않는다(붙잡을 그림이 없음). #109(2026-11-28): 그때 아이콘 칸
        // 대신 새 회전의 그림(막대 90)을 보낸다
        CpTurnsFit s = new CpTurnsFit(null, null, null);
        s.farBig = true;
        s.clock = 1000L;
        CpTurnsFit.Update us = new CpTurnsFit.Update(0, null);
        us.list = new int[] { 30 };
        nearAt(s, us, turn, 93);
        us.list = new int[] { 33 };
        int[] ps = nearAt(s, us, rturn, 93);
        is(ps != null && ps[0] == 13 && ps[3] == 90 && "put-off".equals(s.nearWhy) && !s.nearHeld,
                "farBig, nothing shown yet: put-off is not held, turn 33's picture with bar 90 instead of the icon card (#109)");
        CpTurnsFit k = new CpTurnsFit(null, null, null);
        k.shown = true;
        k.clock = 1000L;
        CpTurnsFit.Update uk = new CpTurnsFit.Update(0, null);
        uk.list = new int[] { 30 };
        nearAt(k, uk, turn, 93);
        uk.list = new int[] { 33 };
        is(nearAt(k, uk, rturn, 93) == null && "put-off".equals(k.nearWhy) && !k.nearHeld, "farBig off: put-off is the far card, not held (KP)");
        k.clock += 1000L;
        is(k.near(7, uk, rturn, 67) == null && "stale-dist".equals(k.nearWhy), "farBig off: stale-dist is the far card (KP)");
        // 같은 회전에서 거리가 뛸 때(카카오내비 꼴): farBig이면 D 밖으로 뛰어도 한 번 붙잡는다(앞 회전 그림을 새 거리로 그리지 않게)
        CpTurnsFit j = new CpTurnsFit(null, null, null);
        j.farBig = true;
        j.clock = 1000L;
        CpTurnsFit.Update uj = new CpTurnsFit.Update(0, null);
        nearAt(j, uj, turn, 20);
        is(nearAt(j, uj, turn, 900) == null && j.nearHeld && "jump-hold".equals(j.nearWhy), "farBig, 20 m then 900 m on the same turn: held once (jump-hold)");
        int[] after = nearAt(j, uj, turn, 900);
        is(after != null && after[3] == 90 && "far-big".equals(j.nearWhy), "the next 900 m: far-big, bar 90");

        // #108(2026-11-28): 같은 회전 번호에서 종류만 바뀌면(고속도로 출구 23 → 오른쪽 유지 14, 약 600 m) 같은 회전이다. 처음 거리와
        // D(본 종류 중 큰 기준 1050 m)를 이어 가 막대가 다시 가득 차지 않는다. 번호가 바뀐 회전은 전처럼 그 자리에서 새로 시작한다
        CpTurnsFit t8 = new CpTurnsFit(null, null, null);
        t8.farBig = true;
        t8.clock = 1000L;
        CpTurnsFit.Update u8 = new CpTurnsFit.Update(0, null);
        u8.list = new int[] { 40 };
        nearAt(t8, u8, exit, 1900);
        int[] e8 = nearAt(t8, u8, exit, 700);
        is(e8 != null && e8[3] == 60 && e8[4] == 1050, "exit 23 at 700 m: bar 60, D 1050");
        CpTurnsFit.Maneuver keep = new CpTurnsFit.Maneuver(0, 0, null);
        keep.type = 14;   // keep right
        int[] k8 = nearAt(t8, u8, keep, 600);
        is(k8 != null && k8[0] == 13 && k8[3] == 50 && k8[4] == 1050 && "in-d".equals(t8.nearWhy),
                "same turn 40 becomes keep right 14 at 600 m: D stays 1050, bar 50 (no refill to 90)");
        int[] k8b = nearAt(t8, u8, keep, 300);
        is(k8b != null && k8b[3] == 20 && k8b[4] == 1050, "keep right 14 at 300 m: still D 1050, bar 20");
        int[] k8c = nearAt(t8, u8, exit, 250);
        is(k8c != null && k8c[3] == 20 && k8c[4] == 1050, "back to exit 23 on the same turn at 250 m: D 1050, bar 20");
        u8.list = new int[] { 41 };
        int[] n8 = nearAt(t8, u8, turn, 400);
        is(n8 != null && n8[3] == 90 && n8[4] == 400, "the next turn number 41 at 400 m: a new turn, D 400, bar 90");
        CpTurnsFit t8g = new CpTurnsFit(null, null, null);
        t8g.clock = 1000L;
        CpTurnsFit.Update u8g = new CpTurnsFit.Update(0, null);
        u8g.list = new int[] { 50 };
        nearAt(t8g, u8g, turn, 500);
        int[] g8 = nearAt(t8g, u8g, rturn, 350);
        is(g8 != null && g8[3] == 70 && g8[4] == 500, "farBig off, left 1 becomes right 2 on the same turn: D stays 500, bar 70");
        // PR #112 리뷰 3: farBig을 꺼도 staysNear는 nearBase를 본다. 출구 23 → 오른쪽 유지 14에서 800 m로 뛰면 D 1050 안이라 한 번 붙잡는다
        CpTurnsFit t8s = new CpTurnsFit(null, null, null);
        t8s.clock = 1000L;
        CpTurnsFit.Update u8s = new CpTurnsFit.Update(0, null);
        u8s.list = new int[] { 60 };
        nearAt(t8s, u8s, exit, 1000);
        nearAt(t8s, u8s, keep, 600);
        nearAt(t8s, u8s, keep, 550);
        is(nearAt(t8s, u8s, keep, 800) == null && t8s.nearHeld && "jump-hold".equals(t8s.nearWhy),
                "farBig off, keep right 14 (was exit 23) jumps 550 -> 800 m: held once, D 1050 from nearBase");

        // #108 (2026-11-30, 2.2.0-beta.5 car, 11-28 log): the phone sends the same exit under a new number and its first distance is
        // the old number's last: 54 at 620 m, then 57 at 620 m (held once as put-off), then 538 m. Same spot: the gauge goes on
        CpTurnsFit t9 = new CpTurnsFit(null, null, null);
        t9.farBig = true;
        t9.shown = true;
        t9.clock = 1000L;
        CpTurnsFit.Update u9 = new CpTurnsFit.Update(0, null);
        u9.list = new int[] { 54 };
        int[] f9 = nearAt(t9, u9, exit, 2474);
        is(f9 != null && f9[3] == 90 && "far-big".equals(t9.nearWhy), "exit 54 first seen at 2474 m: far-big, bar 90");
        int[] g9 = nearAt(t9, u9, exit, 1034);
        is(g9 != null && g9[3] == 90 && g9[4] == 1050, "exit 54 at 1034 m: in D 1050, bar 90");
        int[] a9 = nearAt(t9, u9, exit, 620);
        is(a9 != null && a9[3] == 50 && a9[4] == 1050, "exit 54 at 620 m: bar 50");
        u9.list = new int[] { 57 };
        is(nearAt(t9, u9, exit, 620) == null && "put-off".equals(t9.nearWhy), "the same exit as 57 at 620 m: held once (put-off)");
        int[] b9 = nearAt(t9, u9, exit, 620);
        is(b9 != null && b9[3] == 50 && b9[4] == 1050 && "in-d+same".equals(t9.nearWhy),
                "57 at 620 m accepted as the same spot: bar stays 50, D 1050 (before: refilled to 90, D 620)");
        int[] c9 = nearAt(t9, u9, exit, 538);
        is(c9 != null && c9[3] == 50 && c9[4] == 1050 && "in-d".equals(t9.nearWhy), "57 at 538 m: bar 50, D 1050");
        int[] d9 = nearAt(t9, u9, exit, 485);
        is(d9 != null && d9[3] == 40, "57 at 485 m: bar 40");
        nearAt(t9, u9, exit, 180);
        int[] e9 = nearAt(t9, u9, exit, 101);
        is(e9 != null && e9[3] == 10, "57 at 101 m: bar 10");
        // 57 goes on to 22 m (the log shows a line only when the bar changes), then number 60 arrives at 22 m: put-off once, then the
        // same spot, bar 10, not a new turn at D 30 (bar 70)
        t9.clock += 3000L;
        nearAt(t9, u9, exit, 22);
        u9.list = new int[] { 60 };
        is(nearAt(t9, u9, exit, 22) == null && "put-off".equals(t9.nearWhy), "60 at 22 m: held once (put-off)");
        int[] h9 = nearAt(t9, u9, exit, 22);
        is(h9 != null && h9[3] == 10 && h9[4] == 1050 && "in-d+same".equals(t9.nearWhy), "60 at 22 m: the same spot, bar 10, D 1050 (before: bar 70, D 30)");
        // a new number whose distance is lower than the last by what the car drove in 4 s (no equal value, so no put-off): same spot
        CpTurnsFit t9f = new CpTurnsFit(null, null, null);
        t9f.farBig = true;
        t9f.shown = true;
        t9f.clock = 1000L;
        CpTurnsFit.Update u9f = new CpTurnsFit.Update(0, null);
        u9f.list = new int[] { 54 };
        nearAt(t9f, u9f, exit, 700);
        nearAt(t9f, u9f, exit, 600);
        t9f.clock += 3000L;
        u9f.list = new int[] { 57 };
        int[] w9 = nearAt(t9f, u9f, exit, 500);
        is(w9 != null && w9[3] == 70 && w9[4] == 700 && "in-d+same".equals(t9f.nearWhy),
                "57 at 500 m, 4 s and 100 m after 54's 600 m: the same spot, D stays 700 (54's first distance), bar 70 (a new turn: D 500, bar 90)");
        // boundary (PR #125 review 3): nearAt moves the fake clock 1 s per call, so 1 s after 54 at 700 m the allowed fall is
        // SAME_SPOT_M 20 + SAME_SPOT_MPS 40 = 60 m: a fall of exactly 60 m is the same spot, 61 m is a new turn
        CpTurnsFit t9g = new CpTurnsFit(null, null, null);
        t9g.farBig = true;
        t9g.clock = 1000L;
        CpTurnsFit.Update u9g = new CpTurnsFit.Update(0, null);
        u9g.list = new int[] { 54 };
        nearAt(t9g, u9g, exit, 700);
        u9g.list = new int[] { 57 };
        int[] q9 = nearAt(t9g, u9g, exit, 640);
        is(q9 != null && q9[4] == 700 && t9g.nearWhy.endsWith("+same"), "57 at 640 m, 1 s and exactly 60 m after 54's 700 m: the same spot, D stays 700");
        CpTurnsFit t9h = new CpTurnsFit(null, null, null);
        t9h.farBig = true;
        t9h.clock = 1000L;
        CpTurnsFit.Update u9h = new CpTurnsFit.Update(0, null);
        u9h.list = new int[] { 54 };
        nearAt(t9h, u9h, exit, 700);
        u9h.list = new int[] { 57 };
        int[] q9b = nearAt(t9h, u9h, exit, 639);
        is(q9b != null && q9b[4] == 639 && !t9h.nearWhy.endsWith("+same"), "57 at 639 m, 1 s and 61 m after 54's 700 m: a new turn, D 639");
        // not the same spot: the new number's distance grew (the next real turn), or fell more than the car could drive, or another kind
        CpTurnsFit t9b = new CpTurnsFit(null, null, null);
        t9b.farBig = true;
        t9b.shown = true;
        t9b.clock = 1000L;
        CpTurnsFit.Update u9b = new CpTurnsFit.Update(0, null);
        u9b.list = new int[] { 54 };
        nearAt(t9b, u9b, exit, 700);
        u9b.list = new int[] { 57 };
        nearAt(t9b, u9b, exit, 700);
        int[] n9 = nearAt(t9b, u9b, exit, 400);
        is(n9 != null && n9[3] == 90 && n9[4] == 400 && !"in-d+same".equals(t9b.nearWhy),
                "put-off at 700, then 57 at 400 m (300 m closer in 2 s, more than a car drives): a new turn, D 400, bar 90");
        CpTurnsFit t9c = new CpTurnsFit(null, null, null);
        t9c.farBig = true;
        t9c.clock = 1000L;
        CpTurnsFit.Update u9c = new CpTurnsFit.Update(0, null);
        u9c.list = new int[] { 54 };
        nearAt(t9c, u9c, exit, 700);
        u9c.list = new int[] { 57 };
        int[] r9 = nearAt(t9c, u9c, exit, 900);
        is(r9 != null && r9[3] == 90 && r9[4] == 900 && !"in-d+same".equals(t9c.nearWhy), "new number with a bigger distance (900 after 700): a new turn, D 900, bar 90");
        CpTurnsFit t9d = new CpTurnsFit(null, null, null);
        t9d.farBig = true;
        t9d.clock = 1000L;
        CpTurnsFit.Update u9d = new CpTurnsFit.Update(0, null);
        u9d.list = new int[] { 54 };
        nearAt(t9d, u9d, exit, 700);
        u9d.list = new int[] { 57 };
        int[] s9 = nearAt(t9d, u9d, exit, 300);
        is(s9 != null && s9[3] == 90 && s9[4] == 300 && !"in-d+same".equals(t9d.nearWhy), "new number 400 m closer in 1 s (more than a car drives): a new turn, D 300, bar 90");
        CpTurnsFit t9e = new CpTurnsFit(null, null, null);
        t9e.farBig = true;
        t9e.clock = 1000L;
        CpTurnsFit.Update u9e = new CpTurnsFit.Update(0, null);
        u9e.list = new int[] { 54 };
        nearAt(t9e, u9e, exit, 700);
        u9e.list = new int[] { 57 };
        int[] y9 = nearAt(t9e, u9e, turn, 690);
        is(y9 != null && y9[3] == 90 && y9[4] == 600 && !"in-d+same".equals(t9e.nearWhy), "new number of another kind (left 1) at 690 m: a new turn, its own D 600, bar 90");

        laneBytes();

        System.out.println(n + " cases");
        System.out.println("ok");
    }

    /** "00 06 ..." (spaces allowed) as bytes */
    static byte[] bytes(String hex) {
        String h = hex.replace(" ", "");
        byte[] b = new byte[h.length() / 2];
        for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(h.substring(2 * i, 2 * i + 2), 16);
        return b;
    }

    static int[] laneOf(byte[] f, int k) {
        return new int[] { f[k + 3] & 0xff, f[k * 3 + 19], f[k * 3 + 20], f[k * 3 + 21] };
    }

    /**
     * #90 (2026-12-04): lanes that come as bytes (item type 11) once Iap2Lanes lets 0x5204 through the iAP2 server:
     * LaneBytes, laneFrame, itemsLine and LaneArrows.lane's route-angle rule. The lane bytes follow the library's lane table;
     * the per-app shapes (Naver's straight among the arrows, TMAP's and Kakao's only as the route angle) are from other
     * 260902 cars' logs (2026-11-30) and are still to be seen on this car.
     */
    static void laneBytes() {
        // LaneBytes.of: sub-params "size BE16 (head included) | id BE16 | value"; id 0 number, 1 state, 2 arrow, 3 route
        String naverLeft = "000600000000 0005000100 00060002ffa6";
        String tmapStraight = "000600000001 0005000102 000600030000";
        String straightRight = "000600000002 0005000101 00060002005a 000600030000";
        LaneBytes l = LaneBytes.of(bytes(naverLeft));
        is(l != null && l.state == 0 && Arrays.equals(l.arrows, new int[] { -90 }) && l.routes == null,
                "lane bytes, Naver left (number 0, state 0, arrow -90): state 0, arrows [-90], no route");
        l = LaneBytes.of(bytes(tmapStraight));
        is(l != null && l.state == 2 && l.arrows == null && Arrays.equals(l.routes, new int[] { 0 }),
                "lane bytes, TMAP straight (state 2, route 0, no arrow): state 2, routes [0]");
        l = LaneBytes.of(bytes(straightRight));
        is(l != null && l.state == 1 && Arrays.equals(l.arrows, new int[] { 90 }) && Arrays.equals(l.routes, new int[] { 0 }),
                "lane bytes, straight + right (arrow 90, route 0): state 1, arrows [90], routes [0]");
        l = LaneBytes.of(bytes("00060002ffa6 000600020000 0005000101 000600030000"));
        is(l != null && Arrays.equals(l.arrows, new int[] { -90, 0 }) && Arrays.equals(l.routes, new int[] { 0 }),
                "lane bytes, two arrows: [-90, 0] in the phone's order");
        l = LaneBytes.of(bytes("000f0002 0005000101 00060002005a"));
        is(l != null && l.state == 1 && Arrays.equals(l.arrows, new int[] { 90 }),
                "lane bytes inside the lane param's own head (size 15 = all, id 2): read inside it");
        l = LaneBytes.of(bytes("000600010002 00060002005a"));
        is(l != null && l.state == 2, "lane bytes, state in 2 bytes: 2");
        l = LaneBytes.of(bytes("0006000900ff 0005000101"));
        is(l != null && l.state == 1 && l.arrows == null && l.routes == null, "lane bytes, unknown id 9: passed over");
        l = LaneBytes.of(bytes("00060002005a"));
        is(l != null && l.state == -1 && Arrays.equals(l.arrows, new int[] { 90 }), "lane bytes without a state: -1 (LaneArrows.lane takes it as 1)");
        is(LaneBytes.of(bytes("0003000100")) == null && LaneBytes.of(bytes("0008000100")) == null,
                "lane bytes, size under 4 or past the end: not a lane");
        is(LaneBytes.of(bytes("0005000200")) == null && LaneBytes.of(bytes("00070001000000")) == null,
                "lane bytes, arrow of 1 byte, state of 3 bytes: not a lane");
        is(LaneBytes.of(bytes("000500010100")) == null && LaneBytes.of(bytes("0001")) == null && LaneBytes.of(null) == null
                && LaneBytes.of(new byte[0]) == null, "lane bytes, one byte left over, 2 bytes, null, empty: not a lane");
        is(LaneBytes.guidanceIndex(bytes("0007")) == 7 && LaneBytes.guidanceIndex(bytes("0102")) == 258
                && LaneBytes.guidanceIndex(bytes("000007")) == -1 && LaneBytes.guidanceIndex(null) == -1,
                "guidance index: 2 bytes big-endian, else -1");
        is("ab01".equals(LaneBytes.toHex(bytes("ab01"), 8)) && "abcd..".equals(LaneBytes.toHex(bytes("abcdef"), 2))
                && "-".equals(LaneBytes.toHex(null, 8)), "toHex: cut with .., null as -");

        // LaneArrows.lane: a route direction none of the lane's arrows has is an arrow of the lane too, on the route, in front
        is(eq(LaneArrows.lane(2, null, new int[] { 0 }), 2, 1, 0, 0), "straight only as the route (state 2, no arrow, route 0): blue straight");
        is(eq(LaneArrows.lane(1, new int[] { 90 }, new int[] { 0 }), 13, 16, 18, 0),
                "arrow 90, route 0: straight white, right grey (16, 18)");
        is(eq(LaneArrows.lane(1, new int[] { 0 }, new int[] { -90 }), 7, 9, 12, 0),
                "arrow 0, route -90: left on the route (white), straight grey (9, 12)");
        is(eq(LaneArrows.lane(1, new int[] { 90 }, new int[] { 90 }), 1, 3, 0, 0), "route among the arrows: as before (right, white)");
        is(eq(LaneArrows.lane(1, new int[] { 0, 90 }, new int[] { 0 }), 13, 16, 18, 0),
                "arrows 0, 90, route 0: as before, the same as arrow 90 with route 0");
        is(eq(LaneArrows.lane(1, new int[] { 90 }, new int[] { 0, 0, -90 }), 53, 28, 22, 24),
                "two new route directions (0 twice, -90): each once, on the route (left, straight white; right grey)");
        is(eq(LaneArrows.lane(0, new int[] { -90 }, null), 3, 7, 0, 0), "no route: as before (state 0 grey left)");
        is(eq(LaneArrows.lane(1, null, new int[] { 1000 }), 1, 0, 0, 0), "route 1000 (none): as before, the lane's value on slot 0");

        // laneFrame with lanes as bytes: index from item 1 (2 bytes), lanes from item 2, item 3 (description) not read
        java.util.List<String> got = new java.util.ArrayList<String>();
        LaneSession s = new LaneSession(9, got::add);
        CpTurnsFit f = new CpTurnsFit(null, null, null);
        com.tcc.iap2.Iap2NotiMsg msg = new com.tcc.iap2.Iap2NotiMsg();
        msg.getItemGroup().add(1, LaneBytes.ITEM_TYPE, bytes("0005")).add(2, LaneBytes.ITEM_TYPE, bytes(naverLeft))
                .add(2, LaneBytes.ITEM_TYPE, bytes(tmapStraight)).add(2, LaneBytes.ITEM_TYPE, bytes(straightRight))
                .add(3, LaneBytes.ITEM_TYPE, bytes("414243"));
        int[] at = { -1 };
        byte[] fr = f.laneFrame(msg.getItemGroup(), msg.getItemGroup().getItemCnt(), s, at);
        is(fr != null && (fr[0] & 0xff) == 0xF1 && fr.length == 81 && fr[1] == 3 && at[0] == 5,
                "lane bytes message: frame 0xF1, 3 lanes, index 5");
        is(eq(laneOf(fr, 0), 3, 7, 0, 0) && eq(laneOf(fr, 1), 2, 1, 0, 0) && eq(laneOf(fr, 2), 13, 16, 18, 0),
                "lane bytes in the frame: grey left, blue straight, straight white + right grey");
        is(s.bytesRead == 1 && s.bytesUnread == 0 && got.size() == 1 && got.get(0).contains("session=9 lane bytes read")
                && got.get(0).endsWith("bytesRead=1 bytesUnread=0"), "lane bytes message: counted, one line on the first");
        f.laneFrame(msg.getItemGroup(), msg.getItemGroup().getItemCnt(), s, at);
        is(s.bytesRead == 2 && got.size() == 1, "second lane bytes message: counted, no line");
        is(f.laneFrame(msg.getItemGroup(), msg.getItemGroup().getItemCnt(), null, at) != null, "lane bytes message without a session: the frame");
        com.tcc.iap2.Iap2NotiMsg many = new com.tcc.iap2.Iap2NotiMsg();
        for (int k = 0; k < 10; k++) many.getItemGroup().add(2, LaneBytes.ITEM_TYPE, bytes(tmapStraight));
        at[0] = -1;
        byte[] fm = f.laneFrame(many.getItemGroup(), 10, null, at);
        is(fm != null && fm[1] == 8 && at[0] == -1, "10 lanes as bytes: 8 in the frame, no index");
        com.tcc.iap2.Iap2NotiMsg bad = new com.tcc.iap2.Iap2NotiMsg();
        byte[] broken = bytes("0005000200");
        bad.getItemGroup().add(1, LaneBytes.ITEM_TYPE, bytes("0006")).add(2, LaneBytes.ITEM_TYPE, bytes(naverLeft)).add(2, LaneBytes.ITEM_TYPE, broken);
        is(f.laneFrame(bad.getItemGroup(), 3, s, at) == null && f.unreadLane == broken && s.bytesUnread == 1 && s.bytesRead == 2
                && got.size() == 2 && got.get(1).contains("lane bytes unread"), "a lane whose bytes don't read: no frame, the lane kept for the line, one line");
        f.laneFrame(bad.getItemGroup(), 3, s, at);
        is(s.bytesUnread == 2 && got.size() == 2, "second message with a lane that doesn't read: counted, no line");
        // the decoded lanes (item type 13, as the official mod's tests build them) are read as before
        com.tcc.iap2.Iap2NotiMsg dec = new com.tcc.iap2.Iap2NotiMsg();
        com.tcc.iap2.Iap2NotiMsg.Iap2ObjGroup lane = dec.new Iap2ObjGroup();
        lane.add(1, 5, new int[] { 2 }).add(2, 8, new int[] { -90 }).add(3, 8, new int[] { -90 });
        dec.getItemGroup().add(1, 5, new int[] { 4 }).add(2, 13, new com.tcc.iap2.Iap2NotiMsg.Iap2ObjGroup[] { lane });
        LaneSession s2 = new LaneSession(10, got::add);
        byte[] fd = f.laneFrame(dec.getItemGroup(), 2, s2, at);
        is(fd != null && fd[1] == 1 && at[0] == 4 && eq(laneOf(fd, 0), 2, 7, 0, 0) && s2.bytesRead == 0 && s2.bytesUnread == 0,
                "decoded lanes (type 13): as before, blue left, index 4, not counted as bytes");

        // itemsLine (the kor_tbt_log line of the first such message): every item's head, bytes in hex up to
        // LINE_ITEM_BYTES each, item 3 (the description) by size only
        com.tcc.iap2.Iap2NotiMsg one = new com.tcc.iap2.Iap2NotiMsg();
        one.getItemGroup().add(1, LaneBytes.ITEM_TYPE, bytes("0005")).add(2, LaneBytes.ITEM_TYPE, bytes(naverLeft))
                .add(3, LaneBytes.ITEM_TYPE, bytes("414243"));
        is(" items=3 1/11/2=0005 2/11/17=000600000000000500010000060002ffa6 3/11/3".equals(CpTurnsFit.itemsLine(one.getItemGroup(), 3)),
                "itemsLine: index and lane in hex, the description by size");
        com.tcc.iap2.Iap2NotiMsg big = new com.tcc.iap2.Iap2NotiMsg();
        big.getItemGroup().add(1, LaneBytes.ITEM_TYPE, new byte[200]).add(2, LaneBytes.ITEM_TYPE, null)
                .add(2, LaneBytes.ITEM_TYPE, bytes(naverLeft));
        String line = CpTurnsFit.itemsLine(big.getItemGroup(), 3);
        is(line.equals(" items=3 1/11/200=" + new String(new char[2 * CpTurnsFit.LINE_ITEM_BYTES]).replace('\0', '0') + ".. 2/11/- 2/11/17=000600000000000500010000060002ffa6"),
                "itemsLine: each item cut at LINE_ITEM_BYTES, an item without bytes as -, the next item still whole");
    }
}
