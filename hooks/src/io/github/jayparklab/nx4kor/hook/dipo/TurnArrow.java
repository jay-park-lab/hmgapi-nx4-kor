package io.github.jayparklab.nx4kor.hook.dipo;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146).

/**
 * The cluster's turn icon for a maneuver neither the stock table (CpIcons.exactIcon) nor CpTurnsFit.legacyIcon lists,
 * so the distance, HUD and trip of that turn still go out, and the small icon of an upcoming turn (HUD list, turn list).
 *
 * A turn is a side (left or right) and how sharp it is: slight, plain or sharp, the cluster's 66 / 67 / 68 to the right
 * and 71 / 70 / 69 to the left. 65 is straight on, 72 / 73 the U-turn in right- / left-hand traffic. An exit angle is in
 * degrees, right positive; how sharp it turns is how far it is from straight on, up to 180. A misleading arrow is worse
 * than none: a maneuver with no clear direction gets NONE, never "straight" for a turn.
 */
final class TurnArrow {
    /**
     * No arrow: display 8, the stock value for no guidance (CpTurnsFit.CLEAR_ICON), below the HUD list's icons (64 on),
     * so CpTurnsFit sends the empty HUD list for it. That the cluster then shows no arrow is 다른 차에서 본 값(이 차 확인 전,
     * docs/design.md "차에서 확인할 것")
     */
    static final int NONE = 8;
    static final int STRAIGHT = 65;
    private static final int SLIGHT = 0, PLAIN = 1, SHARP = 2;
    /** by SLIGHT, PLAIN, SHARP */
    private static final int[] RIGHT = { 66, 67, 68 }, LEFT = { 71, 70, 69 };
    private static final int U_TURN = 72, U_TURN_LEFT_HAND = 73;
    /** the destination ahead, a ferry, follow the road: the stock engine's own icons */
    private static final int DESTINATION = 112, FERRY = 176, FOLLOW = 172;

    private TurnArrow() {
    }

    private static int turn(boolean left, int sharpness) {
        return left ? LEFT[sharpness] : RIGHT[sharpness];
    }

    private static int uTurn(boolean leftHand) {
        return leftHand ? U_TURN_LEFT_HAND : U_TURN;
    }

    /** how far an exit angle is from straight on, 0..180 (as before #146, an angle past 360 either way gives less than 0) */
    private static int degrees(int exit) {
        int a = Math.abs(exit);
        return a > 180 ? 360 - a : a;
    }

    private static int sharpness(int degrees) {
        return degrees <= 67 ? SLIGHT : degrees <= 112 ? PLAIN : SHARP;
    }

    /** a turn type to the left (1 turn, 47 sharp, 49 slight) */
    private static boolean leftTurn(int type) {
        return type == 1 || type == 47 || type == 49;
    }

    /** a turn type to the right (2 turn, 48 sharp, 50 slight) */
    private static boolean rightTurn(int type) {
        return type == 2 || type == 48 || type == 50;
    }

    /** how sharp the turn type itself says (47 / 48 sharp, 49 / 50 slight), -1 when it doesn't (1 / 2) */
    private static int typeSharpness(int type) {
        return type == 47 || type == 48 ? SHARP : type == 49 || type == 50 ? SLIGHT : -1;
    }

    /**
     * A turn at an intersection (junction 0) with an exit angle: the arrow of its side, as sharp as the type says, else
     * as the angle says (slight up to 67 degrees, plain up to 112, sharp past that). 0 for any other maneuver.
     */
    static int angled(int type, int junction, int exit) {
        if (junction != 0 || exit == 0) return 0;
        boolean left = leftTurn(type);
        if (!left && !rightTurn(type)) return 0;
        int said = typeSharpness(type);
        return turn(left, said >= 0 ? said : sharpness(degrees(exit)));
    }

    /**
     * The icon of a maneuver the tables don't list: the start of the route none; types with one icon whatever the angle;
     * a turn by its angle (angled); with an exit angle, the roundabout exit or the angle's own arrow (a U-turn from 157
     * degrees, straight on up to 22); without one, the type's own icon (Korean map apps often send no angle).
     */
    static int pick(int type, int side, int junction, int exit) {
        if (type == 11) return NONE;
        int fixed = anyAngle(type, side);
        if (fixed != 0) return fixed;
        int a = angled(type, junction, exit);
        if (a != 0) return a;
        if (exit == 0) return noAngle(type, side);
        if (junction != 0) return roundabout(side, exit);
        int deg = degrees(exit);
        if (deg >= 157) return uTurn(side != 0);
        if (deg <= 22) return STRAIGHT;
        // the turn types took angled() above: keep left (13) and keep right (14) say the side, any other kind the angle
        return turn(type == 13 || (type != 14 && exit < 0), sharpness(deg));
    }

    /** the types the stock table leaves out, with the numbers the stock engine uses for them, whatever the angle; else 0 */
    private static int anyAngle(int type, int side) {
        switch (type) {
            case 8: case 51: return 163;           // off-ramp, change highway: the highway exit straight on
            case 9: return 160;                    // on-ramp
            case 22: return 165;                   // highway off-ramp to the left
            case 23: return 164;                   // highway off-ramp to the right
            case 16: case 17: return FERRY;        // exit or change ferry
            case 20: return turn(true, PLAIN);     // turn left at the end of the road
            case 21: return turn(false, PLAIN);    // turn right at the end of the road
            case 26: return uTurn(side == 1);      // U-turn when possible
            case 27: return DESTINATION;           // end of directions
            default: return 0;
        }
    }

    /** a type's own icon when no exit angle came */
    private static int noAngle(int type, int side) {
        if (leftTurn(type) || rightTurn(type)) {
            int said = typeSharpness(type);
            return turn(leftTurn(type), said >= 0 ? said : PLAIN);
        }
        switch (type) {
            case 13: return turn(true, SLIGHT);    // keep left
            case 14: return turn(false, SLIGHT);   // keep right
            case 3: return STRAIGHT;
            case 4: case 18: return uTurn(side != 0);
            case 5: return FOLLOW;
            case 6: return side == 0 ? 96 : 97;    // enter a roundabout
            case 10: case 12: return DESTINATION;  // arrive
            case 15: return FERRY;                 // take a ferry
            default: return NONE;                  // 0 no turn, 7 leave the roundabout ...
        }
    }

    /** the stock table's roundabout exits {angle, icon, ...}: right-hand traffic, then left-hand (side 1) */
    private static final int[][] STOCK_EXITS = {
        { 0, 96, 90, 99, 135, 100, 180, 102, -180, 102, -45, 104, -90, 105, -135, 104 },
        { 0, 97, 90, 99, 120, 100, 180, 102, -180, 102, -120, 104, -90, 105, -30, 107 },
    };
    /**
     * the stock engine's roundabout icons (one family for both sides: the left-hand ones can't be seen in Korea) by
     * direction: ahead, 45 / 90 / 135 degrees right, back, 135 / 90 / 45 degrees left
     */
    private static final int[] ROUNDABOUT = { 96, 97, 99, 100, 102, 104, 105, 107 };

    /** a roundabout exit: the stock table's own angles exactly, else the nearest of 8 directions (45-degree steps) */
    static int roundabout(int side, int exit) {
        int e = exit > 180 ? exit - 360 : exit < -180 ? exit + 360 : exit;
        int[] stock = STOCK_EXITS[side == 1 ? 1 : 0];
        for (int k = 0; k < stock.length; k += 2) {
            if (stock[k] == e) return stock[k + 1];
        }
        int a = Math.abs(e);
        int step = a <= 22 ? 0 : a <= 67 ? 1 : a <= 112 ? 2 : a <= 157 ? 3 : 4;
        return ROUNDABOUT[e < 0 ? (8 - step) % 8 : step];
    }

    /**
     * An upcoming turn's small icon: the turn types' arrows (a plain turn is slight or sharp only at the stock table's
     * intersection angles, 60 and 120 degrees), straight on, the U-turn; NONE for any other kind
     */
    static int small(int type, int side, int junction, int exit) {
        if (type == 1 || type == 2) {
            boolean left = type == 1;
            if (junction == 0 && exit == (left ? -60 : 60)) return turn(left, SLIGHT);
            if (junction == 0 && exit == (left ? -120 : 120)) return turn(left, SHARP);
            return turn(left, PLAIN);
        }
        int said = typeSharpness(type);
        if (said >= 0) return turn(leftTurn(type), said);
        if (type == 3) return STRAIGHT;
        if (type == 4) return uTurn(side != 0);
        return NONE;
    }
}
