package io.github.jayparklab.nx4kor.hook;

/** BeltLog (#126): which HSCAN methods are rear belt or SBR queries, and when a query gets a log line. */
public final class BeltLogTest {
    private static int fails;

    private static void is(boolean ok, String what) {
        System.out.println((ok ? "ok " : "FAIL ") + what);
        if (!ok) fails++;
    }

    public static void main(String[] args) {
        String[] tilepad = { "getRrLfgStBltSwSta", "getRrCtrStBltSwSta", "getRrRtStBltSwSta", "getRrLftSBRMATSwSta", "getRrRhtSBRMATSwSta" };
        boolean all = true;
        for (String n : tilepad) all &= BeltLog.beltLike(n) && BeltLog.rear(n);
        is(all, "Tilepad's rear buckle (left, centre, right) and SBR mat (left, right) getters are rear belt queries");
        is(BeltLog.rear("getRearSeatBeltStatus") && BeltLog.rear("isRearBeltFastened"), "a get/is name with rear and belt is one too");
        is(BeltLog.beltLike("getDrvStBltSwSta") && !BeltLog.rear("getDrvStBltSwSta") && BeltLog.beltLike("getAstSBRMATSwSta") && !BeltLog.rear("getAstSBRMATSwSta"),
                "front buckle and mat: belt-like (listed), not hooked");
        is(!BeltLog.beltLike("getCarSpeed") && !BeltLog.rear("getRrDrOpnSta") && !BeltLog.rear("getXEV_Bms_GDS_SOH"),
                "speed, a rear door, the HV health: not belt queries");
        is(!BeltLog.rear("setRrLfgStBltSwSta") && !BeltLog.rear("onRearBeltChanged"), "not a getter (set, on): not hooked");

        BeltLog b = new BeltLog();
        long t = 1000;
        String first = b.note(0, 900, 1, t);
        is(first != null && first.equals("first query"), "the first query of a method from a caller: a line (" + first + ")");
        is(b.note(0, 900, 1, t + 100) == null && b.note(0, 900, 1, t + 59999) == null, "the same value within a minute: no line");
        String ch = b.note(0, 900, 0, t + 60000);
        is("changed from 1, 3 queries since the last line".equals(ch), "a change: a line with the old value and the queries since (" + ch + ")");
        String same = null;
        for (int k = 1; k <= 600; k++) {
            String s = b.note(0, 900, 0, t + 60000 + k * 100L);
            if (s != null) {
                if (same != null) same = "two lines";
                else same = s;
            }
        }
        is("same, 600 queries in 60 s".equals(same), "polled every 100 ms with the same value: one line a minute with the count (" + same + ")");
        is("first query".equals(b.note(0, 901, 0, t)) && "first query".equals(b.note(1, 900, 0, t)) && "first query".equals(b.note(2, 900, 0, t)),
                "another caller, the caller side (slot + 1), another method: each its own first line");
        is(b.note(3, 900, null, t) != null && b.note(3, 900, null, t + 1) == null && "changed from null, 2 queries since the last line".equals(b.note(3, 900, 5, t + 2)),
                "a value not read (null) compares too");

        BeltLog cap = new BeltLog();
        int lines = 0;
        String last = null;
        for (int k = 0; k < 1000; k++) {
            String s = cap.note(k % 2 * 2, 900 + k % 2, k, k);
            if (s != null) {
                lines++;
                last = s;
            }
        }
        is(lines == BeltLog.LINES_MAX && last != null && last.endsWith("200 lines: no more in this process"),
                "a value changing on every query: 200 lines a process, the last says so (" + lines + ")");

        BeltLog keys = new BeltLog();
        int firsts = 0;
        String full = null;
        for (int pid = 0; pid < 100; pid++) {
            String s = keys.note(0, pid, 1, 0);
            if (s == null) continue;
            if (s.startsWith("first query, and")) full = s;
            else firsts++;
        }
        is(firsts == BeltLog.KEYS_MAX && full != null && keys.note(0, 99, 1, 0) == null && "changed from 1, 1 queries since the last line".equals(keys.note(0, 5, 2, 0)),
                "64 method-caller pairs: one more line says so, then new pairs quiet, the known ones still logged");

        System.out.println(fails == 0 ? "ok" : "FAIL " + fails);
    }
}
