package io.github.jayparklab.nx4kor.hook.dipo;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146).

/**
 * When CpTurnsFit sends the turn-by-turn again. The phone sends only what changes, and the cluster ages out a turn that
 * doesn't come again, so while guidance is on CpTurnsFit.refresh (about every second, on the guidance thread) sends the
 * last turn once TURN_MS have passed without one. This notes whose turn that is, when it last went out and when the
 * phone last said anything: after PHONE_MAX_MS of silence it gives up (what is shown is then left to age out).
 */
final class TbtResend {
    static final long TURN_MS = 900L;
    static final long PHONE_MAX_MS = 300000L;

    /** the display component whose turn goes out again (null: none) */
    private Integer id;
    private long turnAt, phoneAt;

    /** the phone sent route guidance (120 or 121) */
    void heard(long now) {
        phoneAt = now;
    }

    /** ms since the phone last sent route guidance */
    long quiet(long now) {
        return now - phoneAt;
    }

    /** component id's turn (or route search) went out at now: true when that starts the resending */
    boolean sent(Integer id, long now) {
        boolean starts = this.id == null;
        this.id = id;
        turnAt = now;
        return starts;
    }

    /** nothing to send again (guidance over) */
    void stop() {
        id = null;
    }

    /** the component whose turn goes out again, null when none */
    Integer id() {
        return id;
    }

    /** the phone has been quiet PHONE_MAX_MS: the resending stops, true (once) */
    boolean givesUp(long now) {
        if (now - phoneAt < PHONE_MAX_MS) return false;
        id = null;
        return true;
    }

    /** TURN_MS have passed since the turn last went out */
    boolean turnDue(long now) {
        return now - turnAt >= TURN_MS;
    }
}
