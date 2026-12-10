package io.github.jayparklab.nx4kor.hook.dipo;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146).

import com.tcc.iap2.Iap2NotiMsg;
import hmgapi.hook.Cluster;
import hmgapi.hook.ModContext;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import java.util.TimeZone;

/**
 * tests/mod-test.sh (#146): CpTurnsFit's turn icons, lane arrows, HUD list and resend give, over fixed inputs, exactly
 * the output they gave before #146 wrote them anew. Each part's whole output is hashed (SHA-256) and compared with the
 * hash the code gave before (WANT):
 *   icons     every icon function over type -1..60, side -1..2, junction -1..2 and exit -400..400 (icon() at state 0..7),
 *             and the roundabout icon over side -1..2 and exit -400..400
 *   laneDir   the direction class of a lane angle, -1000..1000
 *   lanes     one lane's status byte and glyphs: every status -1..3 with every arrow list up to 3 long (or none) and every
 *             route list up to 2 long (or none) over 17 angles (two per direction class, one out of range), then 1M
 *             seeded random lanes (up to 8 arrows, 4 routes, any angle -400..400)
 *   turns     turn() through the cluster for every type -1..55, side 0..2, junction 0..1 and 43 exit angles, with two
 *             upcoming turns (HUD list, turn list), then refresh at 0.95 s and 2.05 s, an update, refresh, state 0
 *   resend    60 seeded random timelines of phone updates, refresh at the timer's edges (0.9 s, 2 s, 5 min), stop,
 *             source name changes and disconnect
 *   laneMsgs  3000 seeded random lane messages (lanes as groups and as bytes) through lanes()
 *   scenes    set orders that turn on what the HUD list remembers (PR #148 review 2): lanes then a start of route, a
 *             start first, a turn then starts, a route search then a start, a source name back to one just seen then
 *             the same turn, a start, or no turn for 10 s
 * The last four note every cluster call, log line and active() in order. Run with tests/tools/fitsame/shadow ahead of
 * android.jar and the HMG-API runtime on the class path (a Cluster and a ModContext that note what they get, SystemClock
 * at 0). -Dfitsame.dump=<dir> also writes each part's lines to <dir>/<part>.txt, to see where two builds differ.
 * Prints one line per part and "ok" at the end; exits 1 when a part differs.
 */
public class FitSameTest {
    /**
     * each part's SHA-256 from the code before #146's rewrite, but for the output changed on purpose since:
     *   #150 (2026-12-07): a start of the route (types 11, 18) is the straight near picture, not the icon card. turns, resend
     *   and scenes were taken anew; the old ones were turns 3e7b9670…, resend 4e68ba53…, scenes 0087190d…. Dumped before
     *   and after (-Dfitsame.dump), only start output differed: in turns all 516 cases of types 11 and 18 and no other, in
     *   resend 45 steps of 13 runs (each a type 11 turn shown or held), in scenes the start lines (tbtInfo, crossroadName,
     *   the near layout line), the HUD list lines unchanged. A start's distance 0 is no distance (PR #153 review 1): of
     *   these, one resend step (a start with distNext 0, farBig off) is the icon, not the picture with bar 10
     */
    static final String[][] WANT = {
        { "icons", "119ec4735fd59264779e338e45d4a04728cdbe5cc0f888fe7ec5e65de2035614" },
        { "laneDir", "f4230a912f809643c758ad6c49e6564c1c74237142fb5369131988c1ee1f6b03" },
        { "lanes", "471971f4f8c15854602d393fb473b261d5a39c0285674dd6710956983b29574b" },
        { "turns", "a4c0e6ef7aef3458ac1fd0486ff6b00a01ea84d7bcfb64cc3e98f27229117d69" },
        { "resend", "92e80aebbb78ae2a77d567657c1cb48ab322445de4e9a96b448666a84dafb60f" },
        { "laneMsgs", "0df0a8ee1d02130facbacf668ce5b12751b176daa6a5f5de701da28e64bb26b5" },
        { "scenes", "9fbe48309f2382278d41ccb42c126d81f5f4e17d1a6a8f32bb4882c524d06726" },
    };

    static final List<String> out = new ArrayList<String>();

    /** one part's output: hashed as it comes, and written to a file with -Dfitsame.dump */
    static final class Part {
        final String name;
        final MessageDigest md;
        private final byte[] buf = new byte[1 << 16];
        private int at;
        long lines;
        private final PrintWriter dump;

        Part(String name) throws Exception {
            this.name = name;
            md = MessageDigest.getInstance("SHA-256");
            String dir = System.getProperty("fitsame.dump");
            dump = dir == null ? null
                    : new PrintWriter(new OutputStreamWriter(new FileOutputStream(new File(dir, name + ".txt")), StandardCharsets.UTF_8));
        }

        private void put(int x) {
            buf[at++] = (byte) (x >>> 24);
            buf[at++] = (byte) (x >>> 16);
            buf[at++] = (byte) (x >>> 8);
            buf[at++] = (byte) x;
        }

        private void flush() {
            md.update(buf, 0, at);
            at = 0;
        }

        /** one record of numbers (its length first, so records don't run together) */
        void ints(int... v) {
            if (at + 4 * (v.length + 1) > buf.length) flush();
            put(v.length);
            for (int x : v) put(x);
            lines++;
            if (dump != null) {
                StringBuilder s = new StringBuilder();
                for (int x : v) s.append(s.length() == 0 ? "" : " ").append(x);
                dump.println(s);
            }
        }

        void line(String s) {
            flush();
            md.update(s.getBytes(StandardCharsets.UTF_8));
            md.update((byte) '\n');
            lines++;
            if (dump != null) dump.println(s);
        }

        /** what the cluster and the log got since the last step, then whether refresh() still has something to resend */
        void step(CpTurnsFit f) {
            for (String s : out) line(s);
            out.clear();
            line("active " + f.active());
        }

        String done() {
            flush();
            if (dump != null) dump.close();
            StringBuilder s = new StringBuilder();
            for (byte b : md.digest()) s.append(Character.forDigit((b >> 4) & 15, 16)).append(Character.forDigit(b & 15, 16));
            return s.toString();
        }
    }

    static boolean same(Part p) {
        String got = p.done(), want = null;
        for (String[] w : WANT) if (w[0].equals(p.name)) want = w[1];
        if (got.equals(want)) {
            System.out.println("ok " + p.name + ": " + p.lines + " records, sha256 " + got);
            return true;
        }
        System.out.println("FAIL " + p.name + ": " + p.lines + " records, sha256 " + got + " (want " + want + ")");
        return false;
    }

    public static void main(String[] a) throws Exception {
        TimeZone.setDefault(TimeZone.getTimeZone("UTC"));
        Cluster.out = out;
        ModContext.out = out;
        KorTbt.mod = new ModContext();
        boolean ok = same(icons());
        ok &= same(laneDir());
        ok &= same(lanes());
        ok &= same(turns());
        ok &= same(resend());
        ok &= same(laneMsgs());
        ok &= same(scenes());
        if (!ok) System.exit(1);
        System.out.println("ok");
    }

    // ---- icons

    static Part icons() throws Exception {
        Part p = new Part("icons");
        for (int type = -1; type <= 60; type++) {
            for (int side = -1; side <= 2; side++) {
                for (int junction = -1; junction <= 2; junction++) {
                    for (int exit = -400; exit <= 400; exit++) {
                        p.ints(type, side, junction, exit,
                                TurnArrow.pick(type, side, junction, exit),
                                TurnArrow.small(type, side, junction, exit),
                                TurnArrow.angled(type, junction, exit),
                                CpTurnsFit.icon(type, side, junction, exit, 0), CpTurnsFit.icon(type, side, junction, exit, 1),
                                CpTurnsFit.icon(type, side, junction, exit, 2), CpTurnsFit.icon(type, side, junction, exit, 3),
                                CpTurnsFit.icon(type, side, junction, exit, 4), CpTurnsFit.icon(type, side, junction, exit, 5),
                                CpTurnsFit.icon(type, side, junction, exit, 6), CpTurnsFit.icon(type, side, junction, exit, 7));
                    }
                }
            }
        }
        for (int side = -1; side <= 2; side++) {
            for (int exit = -400; exit <= 400; exit++) p.ints(side, exit, TurnArrow.roundabout(side, exit));
        }
        p.ints(TurnArrow.NONE);
        return p;
    }

    // ---- lanes

    /** two angles of each lane direction class (straight, slight / plain / sharp right, U-turn, sharp / plain / slight left), one out of range */
    static final int[] ANGLES = { 0, -22, 23, 67, 90, 112, 113, 157, 180, -158, -113, -157, -90, -68, -23, -45, 200 };

    static Part laneDir() throws Exception {
        Part p = new Part("laneDir");
        for (int x = -1000; x <= 1000; x++) p.ints(x, LaneArrows.dir(x));
        return p;
    }

    /** every list of ANGLES up to max long, and null */
    static List<int[]> lists(int max) {
        List<int[]> r = new ArrayList<int[]>();
        r.add(null);
        r.add(new int[0]);
        List<int[]> last = new ArrayList<int[]>();
        last.add(new int[0]);
        for (int len = 1; len <= max; len++) {
            List<int[]> next = new ArrayList<int[]>();
            for (int[] l : last) {
                for (int x : ANGLES) {
                    int[] m = java.util.Arrays.copyOf(l, len);
                    m[len - 1] = x;
                    next.add(m);
                }
            }
            r.addAll(next);
            last = next;
        }
        return r;
    }

    static void lane(Part p, int status, int[] arrows, int[] routes) {
        int[] v = LaneArrows.lane(status, arrows, routes);
        int na = arrows == null ? 0 : arrows.length, nr = routes == null ? 0 : routes.length;
        int[] rec = new int[3 + na + nr + v.length];
        int k = 0;
        rec[k++] = status;
        rec[k++] = arrows == null ? -1 : na;
        for (int i = 0; i < na; i++) rec[k++] = arrows[i];
        rec[k++] = routes == null ? -1 : nr;
        for (int i = 0; i < nr; i++) rec[k++] = routes[i];
        for (int x : v) rec[k++] = x;
        p.ints(rec);
    }

    static int angle(Random r) {
        return r.nextBoolean() ? ANGLES[r.nextInt(ANGLES.length)] : r.nextInt(801) - 400;
    }

    static Part lanes() throws Exception {
        Part p = new Part("lanes");
        List<int[]> arrows = lists(3), routes = lists(2);
        for (int status = -1; status <= 3; status++) {
            for (int[] x : arrows) {
                for (int[] y : routes) lane(p, status, x, y);
            }
        }
        Random r = new Random(146L);
        for (int k = 0; k < 1000000; k++) {
            int status = r.nextInt(7) - 2;
            int[] x = null, y = null;
            if (r.nextInt(20) > 0) {
                x = new int[r.nextInt(9)];
                for (int i = 0; i < x.length; i++) x[i] = angle(r);
            }
            if (r.nextInt(10) > 0) {
                y = new int[r.nextInt(5)];
                for (int i = 0; i < y.length; i++) y[i] = x != null && x.length > 0 && r.nextBoolean() ? x[r.nextInt(x.length)] : angle(r);
            }
            lane(p, status, x, y);
        }
        return p;
    }

    // ---- through the cluster

    static final int COMP = 1;

    static CpTurnsFit fit(int i) {
        CpTurnsFit f = new CpTurnsFit(null, new ClusterOut(new Cluster(), new TbtGate()), null);
        f.clock = 100000L;
        f.debug = (i & 1) == 0;
        f.farBig = (i & 2) != 0;
        return f;
    }

    static Iap2NotiMsg maneuver(int comp, int index, int type, int side, int junction, int exit, int distance, String road) {
        Iap2NotiMsg m = new Iap2NotiMsg();
        m.getItemGroup().add(0, 5, new int[] { comp }).add(1, 5, new int[] { index }).add(3, 8, new int[] { type })
                .add(8, 8, new int[] { side }).add(9, 8, new int[] { junction }).add(11, 1, new int[] { exit })
                .add(5, 6, new int[] { distance }).add(4, 10, new String[] { road }).add(2, 10, new String[] { "안내 " + index });
        return m;
    }

    /** a route guidance update for comp: list null leaves item 13 out, distNext below 0 item 10, next null item 11, eta 0 item 5, source null item 19 */
    static Iap2NotiMsg guidance(int comp, int state, int[] list, int distNext, String next, int distLeft, long eta, String source) {
        Iap2NotiMsg m = new Iap2NotiMsg();
        Iap2NotiMsg.Iap2ObjGroup g = m.getItemGroup();
        g.add(0, 5, new int[] { comp }).add(1, 8, new int[] { state });
        if (list != null) g.add(13, 5, list).add(14, 5, new int[] { list.length });
        if (distNext >= 0) g.add(10, 6, new int[] { distNext });
        if (next != null) g.add(11, 10, new String[] { next }).add(12, 8, new int[] { 2 });
        g.add(7, 6, new int[] { distLeft }).add(9, 8, new int[] { 2 });
        if (eta > 0L) g.add(5, 7, new long[] { eta });
        g.add(3, 10, new String[] { "현재 도로" }).add(4, 10, new String[] { "목적지" });
        if (source != null) g.add(19, 10, new String[] { source });
        return m;
    }

    static final int[] EXITS = { 0, 1, -1, 22, -22, 23, -23, 30, -30, 45, -45, 60, -60, 67, -67, 68, -68, 90, -90, 112, -112,
        113, -113, 120, -120, 135, -135, 156, -156, 157, -157, 158, -158, 180, -180, 200, -200, 270, -270, 359, 360, -360, 400 };

    /** upcoming turns: type, side, junction, exit, distance (0 or less: not in the HUD list or the turn list) */
    static final int[][] AHEAD = {
        { 1, 0, 0, -120, 200 }, { 1, 0, 0, -90, 200 }, { 1, 1, 0, -90, 200 }, { 1, 0, 0, -60, 200 }, { 1, 0, 1, -90, 200 },
        { 1, 0, 0, -45, 200 }, { 2, 0, 0, 60, 300 }, { 2, 0, 0, 90, 300 }, { 2, 1, 0, 90, 300 }, { 2, 0, 0, 120, 300 },
        { 2, 0, 1, 90, 300 }, { 3, 0, 0, 0, 400 }, { 4, 0, 0, 0, 150 }, { 4, 1, 0, 0, 150 }, { 47, 0, 0, 0, 250 },
        { 48, 0, 0, 0, 250 }, { 49, 0, 0, 0, 250 }, { 50, 0, 0, 0, 1250 }, { 0, 0, 0, 0, 100 }, { 5, 0, 0, 0, 100 },
        { 6, 0, 1, 90, 100 }, { 11, 0, 0, 0, 100 }, { 2, 0, 0, 90, 0 }, { 1, 0, 0, -90, -5 }, { 26, 0, 0, 0, 500 },
        { 13, 0, 0, 0, 600 },
    };

    static Part turns() throws Exception {
        Part p = new Part("turns");
        int i = 0;
        int[] list = { 0, 1, 2 };
        for (int type = -1; type <= 55; type++) {
            for (int side = 0; side <= 2; side++) {
                for (int junction = 0; junction <= 1; junction++) {
                    for (int exit : EXITS) {
                        CpTurnsFit f = fit(i);
                        int[] b = AHEAD[i % AHEAD.length], c = AHEAD[(i / AHEAD.length + 3 * i) % AHEAD.length];
                        p.line("turn " + type + " " + side + " " + junction + " " + exit + " then " + b[0] + " " + b[3] + " " + b[4]
                                + ", " + c[0] + " " + c[3] + " " + c[4]);
                        f.maneuver(maneuver(COMP, 0, type, side, junction, exit, 500, "다음 길 " + (i % 3)));
                        f.maneuver(maneuver(COMP, 1, b[0], b[1], b[2], b[3], b[4], "B"));
                        f.maneuver(maneuver(COMP, 2, c[0], c[1], c[2], c[3], c[4], "C"));
                        f.routeGuidance(guidance(COMP, i % 5 == 0 ? 6 : 1, list, 300, "300", 4200, 1800000000L, "Maps"));
                        p.step(f);
                        f.clock += 950L;
                        f.refresh();
                        p.step(f);
                        f.clock += 1100L;
                        f.refresh();
                        p.step(f);
                        f.routeGuidance(guidance(COMP, 1, list, 150, "150", 4000, 1800000000L, null));
                        p.step(f);
                        f.clock += 2000L;
                        f.refresh();
                        p.step(f);
                        f.routeGuidance(guidance(COMP, 0, null, -1, null, 0, 0L, null));
                        p.step(f);
                        i++;
                    }
                }
            }
        }
        return p;
    }

    static final long[] DELTAS = { 0L, 1L, 99L, 100L, 899L, 900L, 901L, 1000L, 1999L, 2000L, 2001L, 2999L, 3000L, 10000L, 60000L };
    static final long[] LONG_GAPS = { 299000L, 299999L, 300000L, 300001L };
    static final int[] STATES = { 1, 1, 1, 1, 2, 3, 5, 6, 6, 0 };
    static final String[] NEXT = { "300", "150", "0", "", "1.2", "abc", null };
    static final String[] SOURCES = { null, null, null, null, "Maps", "Maps", "TMAP", "Naver" };
    static final int[][] LISTS = { { 0, 1, 2 }, { 0, 1, 2 }, { 1, 2 }, { 2 }, { 0 }, {}, { 5 }, { 1, 2, 0 }, null };
    static final int[] TYPES = { 0, 1, 2, 3, 4, 5, 6, 8, 11, 13, 14, 19, 22, 27, 33, 47, 48, 49, 50, 53 };
    static final int[] INDEXES = { 0, 1, 2, 5 };
    static final int[] DISTANCES = { 0, 100, 400, 1500 };
    static final int[] DIST_NEXT = { -1, 0, 50, 150, 300, 700, 1200 };
    static final long[] ETAS = { 0L, 1800000000L, 700000000L };

    static Part resend() throws Exception {
        Part p = new Part("resend");
        Random r = new Random(1460L);
        for (int run = 0; run < 60; run++) {
            CpTurnsFit f = fit(run);
            // component 0 isn't read the first time (as DiPO): some runs use it
            int comp = run % 7 == 6 ? 0 : COMP;
            LaneSession session = new LaneSession(run, out::add);
            p.line("run " + run + " comp " + comp);
            for (int s = 0; s < 300; s++) {
                int x = r.nextInt(100);
                String what;
                if (x < 40) {
                    long d = DELTAS[r.nextInt(DELTAS.length)];
                    f.clock += d;
                    f.refresh();
                    what = "refresh +" + d;
                } else if (x < 56) {
                    int state = STATES[r.nextInt(STATES.length)], dn = DIST_NEXT[r.nextInt(DIST_NEXT.length)];
                    int[] list = LISTS[r.nextInt(LISTS.length)];
                    String next = NEXT[r.nextInt(NEXT.length)], source = SOURCES[r.nextInt(SOURCES.length)];
                    long eta = ETAS[r.nextInt(ETAS.length)];
                    f.routeGuidance(guidance(comp, state, list, dn, next, 3000 + 100 * r.nextInt(30), eta, source));
                    what = "guidance state " + state + " list " + (list == null ? "-" : java.util.Arrays.toString(list)) + " next " + next
                            + " distNext " + dn + " eta " + eta + " source " + source;
                } else if (x < 72) {
                    int index = INDEXES[r.nextInt(INDEXES.length)], type = TYPES[r.nextInt(TYPES.length)];
                    int side = r.nextInt(2), junction = type == 33 || type == 6 ? 1 : r.nextInt(5) == 0 ? 1 : 0;
                    int exit = EXITS[r.nextInt(EXITS.length)], dist = DISTANCES[r.nextInt(DISTANCES.length)];
                    f.maneuver(maneuver(comp, index, type, side, junction, exit, dist, "길 " + r.nextInt(3)));
                    what = "maneuver " + index + " type " + type + " side " + side + " junction " + junction + " exit " + exit + " dist " + dist;
                } else if (x < 80) {
                    f.lanes(laneMsg(r), session);
                    what = "lanes";
                } else if (x < 83) {
                    f.stop();
                    what = "stop";
                } else if (x < 85) {
                    f.disconnected();
                    what = "disconnected";
                } else if (x < 88) {
                    long d = LONG_GAPS[r.nextInt(LONG_GAPS.length)];
                    f.clock += d;
                    f.refresh();
                    what = "refresh +" + d;
                } else {
                    f.refresh();
                    what = "refresh +0";
                }
                p.line(s + " " + what);
                p.step(f);
            }
        }
        return p;
    }

    // ---- HUD list scenes (PR #148 review 2)

    /** a lane message with two lanes as groups: preferred straight on, right turn */
    static Iap2NotiMsg twoLanes() {
        Iap2NotiMsg m = new Iap2NotiMsg();
        Iap2NotiMsg.Iap2ObjGroup a = new Iap2NotiMsg().getItemGroup(), b = new Iap2NotiMsg().getItemGroup();
        a.add(1, 8, new int[] { 2 }).add(2, 5, new int[] { 0 }).add(3, 5, new int[] { 0 });
        b.add(1, 8, new int[] { 1 }).add(2, 5, new int[] { 90 });
        m.getItemGroup().add(1, 5, new int[] { 0 }).add(2, 13, new Iap2NotiMsg.Iap2ObjGroup[] { a, b });
        return m;
    }

    /** the phone's update for turn index (state 1, source name or null), after the clock moved on by ms */
    static void update(Part p, CpTurnsFit f, String label, long ms, int index, String source) {
        f.clock += ms;
        f.routeGuidance(guidance(COMP, 1, new int[] { index }, 300, "300", 4200, 1800000000L, source));
        p.line(label);
        p.step(f);
    }

    static void turnTo(Part p, CpTurnsFit f, String label, int index, int type, int exit) {
        f.clock += 100L;
        f.maneuver(maneuver(COMP, index, type, 0, 0, exit, 300, "다음 길"));
        p.line(label);
        p.step(f);
    }

    static void tick(Part p, CpTurnsFit f, long ms) {
        f.clock += ms;
        f.refresh();
        p.line("refresh +" + ms);
        p.step(f);
    }

    /**
     * Set orders that turn on what the HUD list remembers between updates (HudList): an arrow of the app before may be
     * up until something was sent or cleared, so a start of route (type 11) clears it once; a source name back to one
     * just seen stops the resend but keeps what the HUD shows, so the same turn again isn't sent again. Each scene runs
     * with the four debug / farBig settings.
     */
    static Part scenes() throws Exception {
        Part p = new Part("scenes");
        for (int i = 0; i < 4; i++) {
            CpTurnsFit f = fit(i);
            p.line("scene lanes, then start " + i);
            f.lanes(twoLanes(), new LaneSession(i, out::add));
            p.line("lanes");
            p.step(f);
            turnTo(p, f, "start", 0, 11, 0);
            update(p, f, "update", 100L, 0, null);
            update(p, f, "update again", 1000L, 0, null);
            tick(p, f, 2000L);

            f = fit(i);
            p.line("scene start first " + i);
            turnTo(p, f, "start", 0, 11, 0);
            update(p, f, "update", 100L, 0, null);
            tick(p, f, 2000L);

            f = fit(i);
            p.line("scene turn, start, start " + i);
            turnTo(p, f, "right", 0, 2, 90);
            update(p, f, "update", 100L, 0, null);
            turnTo(p, f, "start", 1, 11, 0);
            update(p, f, "update start", 100L, 1, null);
            update(p, f, "update start again", 1000L, 1, null);
            tick(p, f, 2000L);

            f = fit(i);
            p.line("scene lanes, search, start " + i);
            f.lanes(twoLanes(), new LaneSession(i, out::add));
            p.line("lanes");
            p.step(f);
            f.clock += 100L;
            f.routeGuidance(guidance(COMP, CpTurnsFit.STATE_LOADING, null, -1, null, 0, 0L, null));
            p.line("search");
            p.step(f);
            turnTo(p, f, "start", 0, 11, 0);
            update(p, f, "update", 100L, 0, null);

            f = fit(i);
            p.line("scene name back, same turn " + i);
            turnTo(p, f, "right", 0, 2, 90);
            update(p, f, "update A", 100L, 0, "A");
            update(p, f, "update B", 1000L, 0, "B");
            turnTo(p, f, "right under B", 0, 2, 90);
            update(p, f, "update B again", 100L, 0, "B");
            update(p, f, "update A (back)", 1000L, 0, "A");
            tick(p, f, 2000L);
            turnTo(p, f, "right again", 0, 2, 90);
            update(p, f, "update A again", 100L, 0, "A");
            tick(p, f, 2000L);

            f = fit(i);
            p.line("scene name back, start " + i);
            f.lanes(twoLanes(), new LaneSession(i, out::add));
            p.line("lanes");
            p.step(f);
            turnTo(p, f, "right", 0, 2, 90);
            update(p, f, "update A", 100L, 0, "A");
            update(p, f, "update B", 1000L, 0, "B");
            turnTo(p, f, "right under B", 0, 2, 90);
            update(p, f, "update B again", 100L, 0, "B");
            update(p, f, "update A (back)", 1000L, 0, "A");
            turnTo(p, f, "start", 1, 11, 0);
            update(p, f, "update start", 100L, 1, "A");

            f = fit(i);
            p.line("scene name back, no turn again " + i);
            turnTo(p, f, "right", 0, 2, 90);
            update(p, f, "update A", 100L, 0, "A");
            update(p, f, "update B", 1000L, 0, "B");
            turnTo(p, f, "right under B", 0, 2, 90);
            update(p, f, "update B again", 100L, 0, "B");
            update(p, f, "update A (back)", 1000L, 0, "A");
            update(p, f, "update A, 5 s", 5000L, 0, "A");
            update(p, f, "update A, 11 s", 6000L, 0, "A");
            tick(p, f, 2000L);
        }
        return p;
    }

    // ---- lane messages

    static Iap2NotiMsg.Iap2ObjGroup laneGroup(Random r) {
        Iap2NotiMsg.Iap2ObjGroup g = new Iap2NotiMsg().getItemGroup();
        if (r.nextInt(10) > 0) g.add(1, 8, new int[] { r.nextInt(5) - 1 });
        int[] arrows = new int[r.nextInt(5)];
        for (int i = 0; i < arrows.length; i++) arrows[i] = angle(r);
        g.add(2, r.nextInt(8) == 0 ? 1 : 5, arrows);
        if (r.nextInt(4) > 0) {
            int[] routes = new int[r.nextInt(3)];
            for (int i = 0; i < routes.length; i++) routes[i] = arrows.length > 0 && r.nextBoolean() ? arrows[r.nextInt(arrows.length)] : angle(r);
            g.add(3, 5, routes);
        }
        return g;
    }

    static void sub(ByteArrayOutputStream b, int id, int size, int value) {
        b.write(0);
        b.write(4 + size);
        b.write(id >> 8);
        b.write(id);
        if (size == 2) b.write(value >> 8);
        b.write(value);
    }

    static byte[] laneBytes(Random r) {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        if (r.nextInt(3) == 0) sub(b, 0, 1, r.nextInt(8));
        if (r.nextInt(10) > 0) sub(b, 1, r.nextInt(4) == 0 ? 2 : 1, r.nextInt(4));
        int arrows = r.nextInt(5);
        for (int i = 0; i < arrows; i++) sub(b, 2, 2, angle(r) & 0xffff);
        int routes = r.nextInt(3);
        for (int i = 0; i < routes; i++) sub(b, 3, 2, angle(r) & 0xffff);
        byte[] lane = b.toByteArray();
        if (lane.length > 0 && r.nextInt(50) == 0) lane = java.util.Arrays.copyOf(lane, lane.length - 1);
        if (r.nextInt(10) == 0) {
            ByteArrayOutputStream w = new ByteArrayOutputStream();
            w.write((lane.length + 4) >> 8);
            w.write(lane.length + 4);
            w.write(0);
            w.write(2);
            w.write(lane, 0, lane.length);
            lane = w.toByteArray();
        }
        return lane;
    }

    static Iap2NotiMsg laneMsg(Random r) {
        Iap2NotiMsg m = new Iap2NotiMsg();
        Iap2NotiMsg.Iap2ObjGroup g = m.getItemGroup();
        if (r.nextInt(10) > 0) g.add(1, 5, new int[] { r.nextInt(6) });
        int n = r.nextInt(10);
        if (r.nextInt(3) > 0) {
            Iap2NotiMsg.Iap2ObjGroup[] lanes = new Iap2NotiMsg.Iap2ObjGroup[n];
            for (int i = 0; i < n; i++) lanes[i] = r.nextInt(30) == 0 ? null : laneGroup(r);
            g.add(2, 13, lanes);
        } else {
            for (int i = 0; i < n; i++) g.add(2, LaneBytes.ITEM_TYPE, laneBytes(r));
        }
        return m;
    }

    static Part laneMsgs() throws Exception {
        Part p = new Part("laneMsgs");
        Random r = new Random(1461L);
        CpTurnsFit f = fit(0);
        LaneSession session = new LaneSession(1, out::add);
        for (int k = 0; k < 3000; k++) {
            if (k == 1500) {
                f = fit(1);
                session = new LaneSession(2, out::add);
            }
            p.line("lanes " + k);
            f.lanes(laneMsg(r), session);
            p.step(f);
        }
        return p;
    }
}
