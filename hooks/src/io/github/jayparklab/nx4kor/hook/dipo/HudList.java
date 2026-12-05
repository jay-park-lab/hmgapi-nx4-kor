package io.github.jayparklab.nx4kor.hook.dipo;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#146).

/**
 * The HUD's turn list (cluster frame 0xF2) of CpTurnsFit: what the list shows, so the same list isn't sent twice, and the
 * frame sent last, which goes out again every RESEND_MS while guidance is on (CpTurnsFit.refresh) so the HUD doesn't age
 * it out. The caller sends what this gives it.
 *
 * A list: 0xF2, the number of icons, this turn's icon, the next two turns' (0: none), then the road after this turn in
 * UTF-16LE (CpTurnsFit.hudName). The empty list {0xF2, 0} takes the turn off the HUD; a turn with no icon gets it too,
 * so the turn before doesn't stay up. That the empty list clears the arrow and that the resend doesn't flicker are
 * 다른 차에서 본 값(이 차 확인 전, docs/design.md "차에서 확인할 것").
 */
final class HudList {
    static final long RESEND_MS = 2000L;
    static final byte FRAME = (byte) 0xF2;

    /** the frame sent last (null: nothing to send again), when, and whether it is the empty list */
    private byte[] last;
    private long sentAt;
    private boolean lastEmpty;
    /** a list with an arrow is up: its icons and road */
    private boolean shown;
    private int icon, next, third;
    private String road;
    /** nothing sent or cleared yet: an arrow of the app before may still be up */
    private boolean unknown = true;

    /** the empty list */
    static byte[] empty() {
        return new byte[] { FRAME, 0 };
    }

    private void sent(byte[] f, boolean isEmpty, long now) {
        last = f;
        lastEmpty = isEmpty;
        sentAt = now;
        unknown = false;
    }

    /** the frame for this list, noted as sent at now; null when the HUD shows it already */
    byte[] list(int icon, int next, int third, String road, long now) {
        if (shown && icon == this.icon && next == this.next && third == this.third && road.equals(this.road)) return null;
        byte[] name;
        try {
            name = CpTurnsFit.hudName(road, CpTurnsFit.HUD_NAME_MAX).getBytes("UTF-16LE");
        } catch (java.io.UnsupportedEncodingException e) {
            return null;
        }
        byte[] f = new byte[5 + name.length];
        f[0] = FRAME;
        f[1] = (byte) (1 + (next != 0 ? 1 : 0) + (third != 0 ? 1 : 0));
        f[2] = (byte) icon;
        f[3] = (byte) next;
        f[4] = (byte) third;
        System.arraycopy(name, 0, f, 5, name.length);
        sent(f, false, now);
        shown = true;
        this.icon = icon;
        this.next = next;
        this.third = third;
        this.road = road;
        return f;
    }

    /** the empty list for a turn with no icon, noted as sent at now; null when it is the frame sent last already */
    byte[] blank(long now) {
        if (last != null && lastEmpty) return null;
        byte[] f = empty();
        sent(f, true, now);
        shown = false;
        return f;
    }

    /** the frame sent last, again, when RESEND_MS have passed since it went out (noted as sent at now); else null */
    byte[] due(long now) {
        if (last == null || now - sentAt < RESEND_MS) return null;
        sentAt = now;
        return last;
    }

    /** the list is off the HUD (cleared, or a route search's own empty list): nothing to send again, any list goes out next */
    void forget() {
        last = null;
        shown = false;
        unknown = false;
    }

    /** nothing to send again, while what the HUD shows stays as it is (a source name back to one just seen) */
    void stopResend() {
        last = null;
    }

    /** an arrow may be up: this run's list, or, before anything was sent or cleared, the app before's */
    boolean arrowMayBeUp() {
        return unknown || shown;
    }
}
