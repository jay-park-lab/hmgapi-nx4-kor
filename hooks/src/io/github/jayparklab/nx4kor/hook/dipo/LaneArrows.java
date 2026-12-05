package io.github.jayparklab.nx4kor.hook.dipo;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146).

/**
 * One CarPlay lane as the cluster's lane frame (0xF1, CpTurnsFit.laneFrame) takes it: a status byte and up to 3 arrow
 * glyph ids.
 *
 * Directions: an arrow angle (degrees, right positive) is one of 8 directions, numbered as the cluster's single-arrow
 * glyphs 1..8 (dir): straight on up to 22 degrees either way, slight up to 67, plain up to 112, sharp up to 157, back
 * past that. The cluster draws a lane's arrows on top of one another, so a lane with several directions takes the
 * combined glyphs of COMBOS, one per slot; a set of directions COMBOS doesn't have counts slight and sharp turns as plain
 * ones, and failing that the lane shows the one direction on the route.
 *
 * The status byte has 2 bits per slot, slot 0 lowest: 00 not drawn, 01 white, 10 blue, 11 grey. The slots of the
 * directions on the route take the lane's colour: blue when the phone says the lane is preferred (status 2), grey when it
 * isn't good (0), white otherwise (1, or a status the phone doesn't define); the other slots are grey. A direction is on
 * the route when a route angle is exactly one of its arrows' angles; a route angle whose direction none of the arrows has
 * adds that direction, on the route, in front (#90, so it isn't pushed out of the 3 slots). No route angle at all on an
 * arrow or of its own: every direction is on the route.
 *
 * The glyph ids of COMBOS, the single ids 1..8 and the colour bits are 다른 차에서 본 값(이 차 확인 전, docs/design.md
 * "차에서 확인할 것", #146).
 */
final class LaneArrows {
    static final int STRAIGHT = 1, SLIGHT_RIGHT = 2, RIGHT = 3, SHARP_RIGHT = 4, BACK = 5, SHARP_LEFT = 6, LEFT = 7,
            SLIGHT_LEFT = 8;
    static final int WHITE = 1, BLUE = 2, GREY = 3;

    /** by how far from straight on (up to 22, 67, 112, 157 degrees, then more): the direction to the right and to the left */
    private static final int[] TO_RIGHT = { STRAIGHT, SLIGHT_RIGHT, RIGHT, SHARP_RIGHT, BACK },
            TO_LEFT = { STRAIGHT, SLIGHT_LEFT, LEFT, SHARP_LEFT, BACK };

    /**
     * The combined glyphs, "<directions in slot order> = <glyph ids in slot order>". Directions: S straight, R / L right /
     * left, SR / SL slight right / left, HR / HL sharp (hard) right / left, U back. A lane takes the row of its set of
     * directions, whatever order its arrows came in.
     */
    private static final String[] COMBOS = {
        "S SR = 16 19", "S R = 16 18", "S HR = 16 17", "S SL = 9 13", "S L = 9 12", "S HL = 9 11", "S U = 9 10",
        "R SR = 18 21", "L SL = 12 13", "L R = 31 32", "SL SR = 30 33",
        "U R = 26 32", "U SR = 26 33", "U L = 10 14", "U SL = 10 15",
        "L S R = 28 22 24", "SL S R = 30 22 24", "HL S R = 27 22 24", "L S SR = 28 22 33", "L S HR = 28 22 25",
        "SL S SR = 30 22 33", "S SR R = 16 19 18", "L SL S = 12 13 9",
        "U L S = 26 31 22", "U S R = 26 22 24", "U L R = 26 31 32",
    };

    /** by a set of directions (bit d for direction d): its directions in slot order and its glyph ids, null when none */
    private static final int[][] SLOTS = new int[1 << 9][], GLYPHS = new int[1 << 9][];

    static {
        for (int d = STRAIGHT; d <= SLIGHT_LEFT; d++) put(new int[] { d }, new int[] { d });
        for (String row : COMBOS) {
            String[] half = row.split(" = ");
            String[] names = half[0].split(" "), ids = half[1].split(" ");
            int[] dirs = new int[names.length], glyphs = new int[ids.length];
            for (int k = 0; k < names.length; k++) dirs[k] = named(names[k]);
            for (int k = 0; k < ids.length; k++) glyphs[k] = Integer.parseInt(ids[k]);
            put(dirs, glyphs);
        }
    }

    private LaneArrows() {
    }

    private static void put(int[] dirs, int[] glyphs) {
        int set = 0;
        for (int d : dirs) set |= 1 << d;
        if (dirs.length != glyphs.length || SLOTS[set] != null) throw new IllegalStateException("lane glyphs " + set);
        SLOTS[set] = dirs;
        GLYPHS[set] = glyphs;
    }

    private static int named(String n) {
        switch (n) {
            case "S": return STRAIGHT;
            case "SR": return SLIGHT_RIGHT;
            case "R": return RIGHT;
            case "HR": return SHARP_RIGHT;
            case "U": return BACK;
            case "HL": return SHARP_LEFT;
            case "L": return LEFT;
            case "SL": return SLIGHT_LEFT;
            default: throw new IllegalStateException("lane direction " + n);
        }
    }

    /** an arrow angle's direction (degrees, right positive; one turn off either way is taken back first) */
    static int dir(int angle) {
        int a = angle > 180 ? angle - 360 : angle < -180 ? angle + 360 : angle;
        int m = Math.abs(a);
        int step = m <= 22 ? 0 : m <= 67 ? 1 : m <= 112 ? 2 : m <= 157 ? 3 : 4;
        return a < 0 ? TO_LEFT[step] : TO_RIGHT[step];
    }

    /** the set with slight and sharp turns as the plain ones */
    private static int plain(int set) {
        int right = 1 << SLIGHT_RIGHT | 1 << SHARP_RIGHT, left = 1 << SLIGHT_LEFT | 1 << SHARP_LEFT;
        int p = set & ~(right | left);
        if ((set & right) != 0) p |= 1 << RIGHT;
        if ((set & left) != 0) p |= 1 << LEFT;
        return p;
    }

    private static boolean has(int[] values, int x) {
        if (values != null) {
            for (int v : values) if (v == x) return true;
        }
        return false;
    }

    /**
     * One lane: {status byte, glyph ids of slots 0..2}. status: the phone's (0 not good, 1 good, 2 preferred); arrows:
     * the angles of its arrows; route: the route's angles through it (either may be null). Angles past 180 either way
     * are left out.
     */
    static int[] lane(int status, int[] arrows, int[] route) {
        int[] r = new int[4];
        int colour = status == 2 ? BLUE : status == 0 ? GREY : WHITE;
        // the arrows' directions in their order, the set of all the lane's directions and of those on the route
        int[] arrowDirs = new int[8];
        int na = 0, all = 0, onRoute = 0;
        if (arrows != null) {
            for (int a : arrows) {
                if (a < -180 || a > 180) continue;
                int d = dir(a);
                if ((all & 1 << d) == 0) {
                    all |= 1 << d;
                    arrowDirs[na++] = d;
                }
                if (has(route, a)) onRoute |= 1 << d;
            }
        }
        // the route's own directions go in front, then the arrows'
        int[] order = new int[8];
        int n = 0;
        if (route != null) {
            for (int h : route) {
                if (h < -180 || h > 180) continue;
                int d = dir(h);
                if ((all & 1 << d) != 0) continue;
                all |= 1 << d;
                onRoute |= 1 << d;
                order[n++] = d;
            }
        }
        System.arraycopy(arrowDirs, 0, order, n, na);
        n += na;
        if (n == 0) {
            r[0] = colour;
            return r;
        }
        if (onRoute == 0) onRoute = all;
        int[] slots = SLOTS[all], glyphs = GLYPHS[all];
        int lit = onRoute;
        if (slots == null) {
            int p = plain(all);
            slots = SLOTS[p];
            glyphs = GLYPHS[p];
            lit = plain(onRoute);
        }
        if (slots == null) {
            // no glyphs for these directions: the first direction on the route alone
            int d = order[0];
            for (int k = 0; k < n; k++) {
                if ((onRoute & 1 << order[k]) != 0) {
                    d = order[k];
                    break;
                }
            }
            slots = glyphs = new int[] { d };
            lit = onRoute;
        }
        for (int k = 0; k < slots.length; k++) {
            r[0] |= ((lit & 1 << slots[k]) != 0 ? colour : GREY) << (2 * k);
            r[1 + k] = glyphs[k];
        }
        return r;
    }
}
