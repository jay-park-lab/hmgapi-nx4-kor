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
