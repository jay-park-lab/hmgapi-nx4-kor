package io.github.jayparklab.nx4kor.hook.dipo;

/**
 * #90 (2026-12-04): one lane of the lane guidance message (iAP2 0x5204, DiPO's notification 122) as it reaches DiPO
 * once Iap2Lanes has changed the stock libiap2session: the library then hands every param of the message over as its
 * bytes (item type 11) instead of decoding it. What a lane holds is in the library's own lane table
 * (iAP2LaneInformationGroupList in the 260902 library): sub-params 0 to 3. On the wire they follow one another to the
 * last byte, each a 4-byte head (the sub-param's whole size, head included, then its id, both big-endian) and its value.
 *
 * Kept: 1, the lane's state (one byte; two are taken too), as LaneArrows.lane reads it; 2, an angle of one of the lane's
 * arrows; 3, the route's angle through the lane. Angles are signed 16-bit degrees and may repeat. Passed over: 0 (the
 * lane's own number) and any other id. A lane may also still carry the lane param's own head (one sub-param of id 2
 * around all of it); then the lane is read inside that head.
 */
final class LaneBytes {
    /** the item type of a param handed over as its bytes */
    static final int ITEM_TYPE = 11;
    private static final int SUB_STATE = 1, SUB_ARROW = 2, SUB_ROUTE = 3;
    private static final String DIGITS = "0123456789abcdef";

    /** -1 when the lane has no state */
    final int state;
    /** null when the lane has none */
    final int[] arrows, routes;

    private LaneBytes(int state, int[] arrows, int[] routes) {
        this.state = state;
        this.arrows = arrows;
        this.routes = routes;
    }

    /** one lane's bytes, or null when they aren't a lane */
    static LaneBytes of(byte[] b) {
        int[] at = b == null ? null : starts(b, 0);
        if (at == null || at.length == 0) return null;
        LaneBytes lane = collect(b, at);
        if (lane == null && at.length == 1 && idAt(b, 0) == SUB_ARROW) {
            // the lane param's own head around the lane: read what it holds
            int[] inner = starts(b, 4);
            if (inner != null && inner.length > 0) lane = collect(b, inner);
        }
        return lane;
    }

    /** where each sub-param from `from` on starts, or null when their sizes don't end exactly at the last byte */
    private static int[] starts(byte[] b, int from) {
        int count = 0, p = from;
        while (p != b.length) {
            if (b.length - p < 4) return null;
            int size = be16(b, p);
            if (size < 4 || size > b.length - p) return null;
            p += size;
            count++;
        }
        int[] at = new int[count];
        p = from;
        for (int k = 0; k < count; k++) {
            at[k] = p;
            p += be16(b, p);
        }
        return at;
    }

    /** the lane in the sub-params at, or null when one of the kept ones has a value of the wrong size */
    private static LaneBytes collect(byte[] b, int[] at) {
        int state = -1, arrows = 0, routes = 0;
        for (int p : at) {
            int id = idAt(b, p), size = be16(b, p) - 4;
            if (id == SUB_STATE) {
                if (size == 1) state = b[p + 4] & 0xff;
                else if (size == 2) state = be16(b, p + 4);
                else return null;
            } else if (id == SUB_ARROW || id == SUB_ROUTE) {
                if (size != 2) return null;
                if (id == SUB_ARROW) arrows++;
                else routes++;
            }
        }
        return new LaneBytes(state, values(b, at, SUB_ARROW, arrows), values(b, at, SUB_ROUTE, routes));
    }

    /** the count signed values of the sub-params with this id, in the phone's order; null for none */
    private static int[] values(byte[] b, int[] at, int id, int count) {
        if (count == 0) return null;
        int[] v = new int[count];
        int k = 0;
        for (int p : at) if (idAt(b, p) == id) v[k++] = (short) be16(b, p + 4);
        return v;
    }

    private static int idAt(byte[] b, int p) {
        return be16(b, p + 2);
    }

    /** the LaneGuidanceIndex as its 2 bytes, -1 when it isn't 2 bytes */
    static int guidanceIndex(byte[] b) {
        return b != null && b.length == 2 ? be16(b, 0) : -1;
    }

    static int be16(byte[] b, int p) {
        return (b[p] & 0xff) << 8 | (b[p + 1] & 0xff);
    }

    /** at most max bytes as hex for a log line, ".." after when cut, "-" for none */
    static String toHex(byte[] b, int max) {
        if (b == null) return "-";
        int n = Math.min(b.length, max);
        char[] c = new char[2 * n];
        for (int i = 0; i < n; i++) {
            c[2 * i] = DIGITS.charAt(b[i] >> 4 & 15);
            c[2 * i + 1] = DIGITS.charAt(b[i] & 15);
        }
        return n < b.length ? new String(c) + ".." : new String(c);
    }
}
