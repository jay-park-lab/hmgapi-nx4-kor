package android.os;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146): FitSameTest's stand-in, ahead of android.jar on the class path.

/** CpTurnsFit keeps its own clock in the test (CpTurnsFit.clock); ClusterOut asks this one, which stays at 0 */
public final class SystemClock {
    public static long elapsedRealtime() {
        return 0L;
    }
}
