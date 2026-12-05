package hmgapi.hook;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146): FitSameTest's stand-in, ahead of the HMG-API runtime on the class path.

import java.util.List;

/**
 * The cluster calls CpTurnsFit makes (through ClusterOut), with the HMG-API Cluster's signatures, noted one line each in
 * out, the list FitSameTest reads. A float is noted as its bits (the same on every JDK).
 */
public final class Cluster {
    public static final int UNIT_M = 0, UNIT_KM = 1, UNIT_MI = 2, UNIT_FT = 3, UNIT_YD = 4;

    public static List<String> out;

    static String f(float x) {
        return "f" + Integer.toHexString(Float.floatToIntBits(x));
    }

    static String hex(byte[] b) {
        if (b == null) return "null";
        StringBuilder s = new StringBuilder(b.length * 2 + 8).append(b.length).append(':');
        for (byte x : b) s.append(Character.forDigit((x >> 4) & 15, 16)).append(Character.forDigit(x & 15, 16));
        return s.toString();
    }

    public void tbtInfo(int type, int sideStreet, float direction, float distance, int distanceErr, int combiSideStreet,
            int unit, int barGraph, int barGraphErr) {
        out.add("tbtInfo " + type + " " + sideStreet + " " + f(direction) + " " + f(distance) + " " + distanceErr + " "
                + combiSideStreet + " " + unit + " " + barGraph + " " + barGraphErr);
    }

    public void tbtSubInfo(float distance, int distanceErr, int unit, int hour, int minute, int timeType, int timeFormat,
            float direction, int directionErr, int estPoint) {
        out.add("tbtSubInfo " + f(distance) + " " + distanceErr + " " + unit + " " + hour + " " + minute + " " + timeType + " "
                + timeFormat + " " + f(direction) + " " + directionErr + " " + estPoint);
    }

    public void tbtSubInfo2C(int a, int b, int c, int d, int e, int f, int g, int h, int i) {
        out.add("tbtSubInfo2C " + a + " " + b + " " + c + " " + d + " " + e + " " + f + " " + g + " " + h + " " + i);
    }

    public void turnListNew(byte[] frame) {
        out.add("turnListNew " + hex(frame));
    }

    public void laneInfo(byte[] frame) {
        out.add("laneInfo " + hex(frame));
    }

    public void destinationName(int type, String name) {
        out.add("destinationName " + type + " " + name);
    }

    public void crossroadName(String name) {
        out.add("crossroadName " + name);
    }

    public void turnList(Turn[] turns) {
        StringBuilder s = new StringBuilder("turnList ").append(turns.length);
        for (Turn t : turns) {
            s.append(" [").append(t.type).append(' ').append(t.direction).append(' ').append(t.traffic).append(' ').append(t.no)
                    .append(' ').append(t.unit).append(' ').append(t.name).append(' ').append(t.exitNumber).append(' ')
                    .append(f(t.distance)).append(']');
        }
        out.add(s.toString());
    }

    public static final class Turn {
        public int type, direction, traffic, no, unit;
        public String name = "", exitNumber = "";
        public float distance;
    }
}
