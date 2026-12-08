package io.github.jayparklab.nx4kor.hook;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * #126 (2026-12-03, owner's request): which ITM_HSCANService methods are the rear seat belt buckles and SBR mats, and
 * when a query of one is worth a log line (RearBelt hooks them). No Android here: tests/tools/BeltLogTest runs it on the PC.
 *
 * A line for: the first query of a method from a caller, every change of the value it got, otherwise one line a minute
 * with the number of queries in between (a caller polling every 100 ms leaves one line a minute, not 600). At most
 * LINES_MAX lines and KEYS_MAX method-caller pairs a process (the last line says the cap was reached).
 *
 * #127 test (2026-12-08): which queries the manager app's rear buckle test value replaces, how it is read from its file
 * and carried as the query's type (RearBelt does the replacing).
 */
final class BeltLog {
    static final long QUIET_MS = 60000;
    static final int LINES_MAX = 200;
    static final int KEYS_MAX = 64;

    /** A belt- or SBR-like name, front or rear: RearBelt lists them when it starts, so NX4's own names show up */
    static boolean beltLike(String n) {
        return n.contains("Blt") || n.contains("SBR") || n.toLowerCase(Locale.ROOT).contains("belt");
    }

    /**
     * A rear seat's buckle or mat query (a getter). Tilepad's reports from other Gen5W cars have getRrLfgStBltSwSta,
     * getRrCtrStBltSwSta, getRrRtStBltSwSta (left, centre, right buckle) and getRrLftSBRMATSwSta, getRrRhtSBRMATSwSta (mats).
     */
    static boolean rear(String n) {
        if (!beltLike(n)) return false;
        String l = n.toLowerCase(Locale.ROOT);
        return n.startsWith("getRr") || ((l.startsWith("get") || l.startsWith("is")) && l.contains("rear"));
    }

    /**
     * #127 test (2026-12-08, owner's request): the three rear buckle queries whose result the manager app's test value
     * replaces on the caller side. Not the mats, not a front seat. 1 is latched, 0 unlatched (seen on the car 2026-12-08:
     * getRrRtStBltSwSta 0 → 1 and the cluster's latched chime).
     */
    static boolean buckle(String n) {
        return "getRrLfgStBltSwSta".equals(n) || "getRrCtrStBltSwSta".equals(n) || "getRrRtStBltSwSta".equals(n);
    }

    /** no test value: the stock results */
    static final int TEST_OFF = -1;

    /**
     * The test value in the file the manager app's request leaves (mod/bin/status.sh --take): its "belt=" line, 1 or 0;
     * anything else (off, no file, no line, a broken value) is TEST_OFF.
     */
    static int testValue(String text) {
        if (text == null) return TEST_OFF;
        for (String l : text.split("\n")) {
            l = l.trim();
            if (!l.startsWith("belt=")) continue;
            String v = l.substring(5).trim();
            if ("1".equals(v)) return 1;
            if ("0".equals(v)) return 0;
            return TEST_OFF;
        }
        return TEST_OFF;
    }

    /** v as the query's return type would carry it (null: a type the test doesn't give, the stock result stays) */
    static Object boxed(Class<?> ret, int v) {
        if (ret == byte.class) return Byte.valueOf((byte) v);
        if (ret == int.class) return Integer.valueOf(v);
        if (ret == short.class) return Short.valueOf((short) v);
        if (ret == long.class) return Long.valueOf(v);
        if (ret == boolean.class) return Boolean.valueOf(v != 0);
        return null;
    }

    /** a test value as the log lines name it */
    static String testName(int v) {
        if (v == 1) return "1 (latched)";
        if (v == 0) return "0 (unlatched)";
        return "off (stock values)";
    }

    private static final class Track {
        Object value;
        long at;
        int calls;
    }

    private final Map<Long, Track> tracks = new HashMap<Long, Track>();
    private int lines;
    private boolean keysFull;

    /**
     * One query of method slot from caller (a pid) that got value: what to add to its log line, or null for no line.
     * The caller builds the line text only when this isn't null.
     */
    synchronized String note(int slot, int caller, Object value, long now) {
        if (lines >= LINES_MAX) return null;
        Long key = ((long) slot << 32) | (caller & 0xffffffffL);
        Track t = tracks.get(key);
        String s;
        if (t == null) {
            if (tracks.size() >= KEYS_MAX) {
                if (keysFull) return null;
                keysFull = true;
                s = "first query, and " + KEYS_MAX + " method-caller pairs: no more new pairs logged in this process";
            } else {
                t = new Track();
                tracks.put(key, t);
                s = "first query";
            }
        } else {
            t.calls++;
            boolean same = value == null ? t.value == null : value.equals(t.value);
            if (!same) s = "changed from " + t.value + ", " + t.calls + " queries since the last line";
            else if (now - t.at >= QUIET_MS) s = "same, " + t.calls + " queries in " + (now - t.at) / 1000 + " s";
            else return null;
        }
        if (t != null) {
            t.value = value;
            t.at = now;
            t.calls = 0;
        }
        if (++lines == LINES_MAX) s += "; " + LINES_MAX + " lines: no more in this process";
        return s;
    }
}
