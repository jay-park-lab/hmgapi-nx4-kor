package io.github.jayparklab.nx4kor.hook;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#122). When to ask for a key frame follows lemoyneiv/gen5w-suite
// d7fb3dacf98e1e416a249899afd3142d12421eaa patches/wireless-picture/Keyframes.java (AGPL-3.0), which
// Open-HMG/hmgapi-wireless-cp-aa PR #16 (nlwstein, open draft, head 034821b) carries as dipo/Keyframes.java: a decoder
// failure of type 1-3 (type 0 is the library's reset of its black-screen count) or a screen timeout, never two key frames
// within MIN_GAP_MS. Not taken: the periodic key frame (off there by default) and the per-minute summary. The log lines (one
// for each call of the two, LINES_MAX a process, QUIET_LINES_MAX of them for calls that aren't failures) are NX4 KOR's.

/**
 * The decisions of CpKeyFrame (#122), no Android here so the PC tests run them: whether a call of DiPO's decoder failure or
 * screen timeout callback asks the phone for a key frame now, and the log line it gets.
 *
 * Why (stock DiPO): the CarPlay library tells DiPO when the screen decoder fails (onNotifyDecodeFailure) or the screen
 * stream times out (onScreenTimeout), and DiPO only logs both; nothing ever calls forceKeyFrame(). So once the decoder
 * stops putting out frames, the picture stays frozen or black (sound goes on: its own stream) until CarPlay is left and
 * opened again. A key frame (a whole picture) lets the decoder start again.
 *
 * Thread safety: the callbacks come on DiPO's threads, so every method that touches the counts is synchronized. The lock
 * is held for a few comparisons (and the text of a line when one is due), never for the call itself.
 */
final class KeyFrameGate {
    /** never two key frames this close: they are large, and asking faster over a slow Wi-Fi link would make a stall worse */
    static final long MIN_GAP_MS = 2000L;
    /** decoder failure types (the stock CarPlay library): 0 resets its black-screen count, 1-3 are failures */
    static final int RESET = 0, NO_OUTPUT = 1, SEQUENCE_HEADER = 2, BLACK_SCREEN = 3;
    /** log lines a process (each call of the two gets one until then) */
    static final int LINES_MAX = 100;
    /** of those, calls that aren't failures (type 0 resets, an unknown type): a library that sends them often can't use up the lines */
    static final int QUIET_LINES_MAX = 10;

    /** what one call leads to: ask the phone now, and the line (null: none) */
    static final class Step {
        final boolean ask;
        /** the line around the call's result: head, then what forceKeyFrame() did (ask only), then tail */
        final String head, tail;

        Step(boolean ask, String head, String tail) {
            this.ask = ask;
            this.head = head;
            this.tail = tail;
        }

        boolean line() {
            return head != null;
        }
    }

    /** nothing to do (no key frame, no line): the same object every time, nothing allocated */
    static final Step NONE = new Step(false, null, null);

    /** when the last key frame was asked for (the clock the caller gives), -1: none yet */
    private long last = -1L;
    /** in this process: calls by kind, key frames asked, failures and timeouts inside the gap */
    int failures, resets, unknown, timeouts, asked, inGap;
    private int lines, quietLines;

    /** a call of decode_failure(type) at now */
    synchronized Step decodeFailure(int type, long now) {
        boolean failure = type >= NO_OUTPUT && type <= BLACK_SCREEN;
        if (failure) failures++;
        else if (type == RESET) resets++;
        else unknown++;
        if (!failure) {
            if (!line(true)) return NONE;
            return new Step(false, "decode_failure(" + type + (type == RESET ? ", reset" : ", unknown type") + ") called: not a failure, nothing asked", counts());
        }
        long ago = sinceLast(now);
        boolean ask = ask(now);
        if (!line(false)) return ask ? new Step(true, null, null) : NONE;
        return new Step(ask, "decode_failure(" + type + ", " + name(type) + ") called: " + outcome(ask, ago), counts());
    }

    /** a call of screen_timeout at now */
    synchronized Step screenTimeout(long now) {
        timeouts++;
        long ago = sinceLast(now);
        boolean ask = ask(now);
        if (!line(false)) return ask ? new Step(true, null, null) : NONE;
        return new Step(ask, "screen_timeout called: " + outcome(ask, ago), counts());
    }

    /** ms since the last key frame was asked for, -1: none yet */
    private long sinceLast(long now) {
        return last < 0L ? -1L : now - last;
    }

    /** a failure or a timeout means a stream is up: ask now unless one was asked for within MIN_GAP_MS */
    private boolean ask(long now) {
        if (last >= 0L && now - last < MIN_GAP_MS) {
            inGap++;
            return false;
        }
        last = now;
        asked++;
        return true;
    }

    private boolean line(boolean quiet) {
        if (lines >= LINES_MAX) return false;
        if (quiet) {
            if (quietLines >= QUIET_LINES_MAX) return false;
            quietLines++;
        }
        lines++;
        return true;
    }

    private static String outcome(boolean ask, long ago) {
        if (ask) return "key frame asked" + (ago < 0L ? " (the first in this process)" : " (the last " + ago + " ms ago)");
        return "inside the " + MIN_GAP_MS / 1000 + " s gap (asked " + ago + " ms ago), not asked again";
    }

    private static String name(int type) {
        return type == NO_OUTPUT ? "no output" : type == SEQUENCE_HEADER ? "sequence header" : "black screen";
    }

    /** the process's counts after this call, and whether this was the last line */
    private String counts() {
        return " [this process: " + failures + " failures, " + timeouts + " timeouts, " + asked + " asked, " + inGap + " inside the gap, "
                + resets + " resets" + (unknown > 0 ? ", " + unknown + " of unknown type" : "") + "]"
                + (lines == LINES_MAX ? " (" + LINES_MAX + " lines: no more in this process)" : "");
    }
}
