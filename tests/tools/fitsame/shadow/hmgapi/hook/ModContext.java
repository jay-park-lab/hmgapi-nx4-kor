package hmgapi.hook;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146): FitSameTest's stand-in, ahead of the HMG-API runtime on the class path.

import java.util.List;

/** notes every log line (KorTbt.log) in out, the list FitSameTest reads */
public final class ModContext {
    public static List<String> out;

    public void log(String message) {
        out.add("log " + message);
    }

    public void error(String message, Throwable t) {
        out.add("error " + message + " " + t);
    }
}
