package io.github.jayparklab.nx4kor.hook.dipo;

/**
 * #90 (2026-12-04): one lane of LaneGuidanceInformation (0x5204, notification 122) as the stock libiap2session gives it
 * once Iap2Lanes has let the message through: its params arrive raw (item type 11, the bytes). Item 1 is the
 * LaneGuidanceIndex (2 bytes, big-endian); item 2, repeated, is one lane each: sub-params "length BE16 (these 4 bytes
 * included) | id BE16 | value" that tile the bytes exactly. Id 0 the lane's index (u16, not used), 1 its status (u8, or u16:
 * 0 not good, 1 good, 2 preferred), 2 an arrow angle (i16, repeated: 0 straight, negative left, positive right), 3 the
 * angle along the route (i16, repeated; 1000 is none). Other ids are skipped. Real messages (2026-11-30, other cars on
 * 260902, Naver, TMAP, Kakao) are the value alone; a lane that starts with its own param header (length = all of it, id 2)
 * is read past that header too.
 */
final class LaneRaw {
    /** the item type of a raw param */
    static final int TYPE = 11;

    final int status;
    final int[] angles, highlights;

    private LaneRaw(int status, int[] angles, int[] highlights) {
        this.status = status;
        this.angles = angles;
        this.highlights = highlights;
    }

    /** one lane's bytes, or null when they don't parse */
    static LaneRaw parse(byte[] b) {
        if (b == null || b.length < 4) return null;
        LaneRaw r = parse(b, 0);
        if (r == null && b.length >= 8 && u16(b, 0) == b.length && u16(b, 2) == 2) r = parse(b, 4);
        return r;
    }

    private static LaneRaw parse(byte[] b, int p) {
        int status = -1, na = 0, nh = 0;
        int[] a = new int[16], h = new int[16];
        while (p < b.length) {
            if (p + 4 > b.length) return null;
            int len = u16(b, p), id = u16(b, p + 2), v = len - 4;
            if (len < 4 || p + len > b.length) return null;
            if (id == 1) {
                if (v == 1) status = b[p + 4] & 0xff;
                else if (v == 2) status = u16(b, p + 4);
                else return null;
            } else if (id == 2 || id == 3) {
                if (v != 2) return null;
                int x = (short) u16(b, p + 4);
                if (id == 2 && na < a.length) a[na++] = x;
                else if (id == 3 && nh < h.length) h[nh++] = x;
            }
            p += len;
        }
        return new LaneRaw(status, na == 0 ? null : java.util.Arrays.copyOf(a, na), nh == 0 ? null : java.util.Arrays.copyOf(h, nh));
    }

    /** a raw 2-byte number (the LaneGuidanceIndex), -1 when it isn't one */
    static int number(byte[] b) {
        return b != null && b.length == 2 ? u16(b, 0) : -1;
    }

    static int u16(byte[] b, int p) {
        return (b[p] & 0xff) << 8 | (b[p + 1] & 0xff);
    }

    /** the first bytes as hex, for a log line (n at most) */
    static String hex(byte[] b, int n) {
        if (b == null) return "-";
        StringBuilder s = new StringBuilder();
        for (int i = 0; i < b.length && i < n; i++) s.append(Character.forDigit((b[i] >> 4) & 15, 16)).append(Character.forDigit(b[i] & 15, 16));
        if (b.length > n) s.append("..");
        return s.toString();
    }
}
