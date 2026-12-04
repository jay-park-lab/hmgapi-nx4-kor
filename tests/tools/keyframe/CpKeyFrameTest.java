package io.github.jayparklab.nx4kor.hook;

import android.os.Handler;
import android.os.HandlerThread;
import android.os.SystemClock;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * CpKeyFrame and KeyFrameGate (#122) on the TrapBar test stubs (one handler queue, a test clock, a ModContext that keeps
 * the hooks). A fake CarPlayService runs onNotifyDecodeFailure / onScreenTimeout as a hooked method does (before hooks,
 * the original, after hooks); CpKeyFrame's forceKeyFrame() goes through Points.call (the stub sends it to the test).
 */
public final class CpKeyFrameTest {
    private static int fails;

    private static void is(boolean ok, String what) {
        System.out.println((ok ? "ok " : "FAIL ") + what);
        if (!ok) fails++;
    }

    /** DiPO's CarPlayService as far as the hooks see it */
    static final class FakeCp {
        final ModContext mod;
        /** a hook changed the args, set a result or returned early */
        int touched;

        FakeCp(ModContext mod) {
            this.mod = mod;
        }

        void decodeFailure(int type) {
            run(CpKeyFrame.DECODE_FAILURE, new Object[] { Integer.valueOf(type) });
        }

        void screenTimeout() {
            run(CpKeyFrame.SCREEN_TIMEOUT, new Object[0]);
        }

        private void run(String point, Object[] args) {
            MethodHook h = mod.points.get(point);
            Object[] before = args.clone();
            MethodHook.Param p = new MethodHook.Param(null, this, args);
            try {
                if (h != null) h.before(p);
                // the stock method: logs only
                if (h != null) h.after(p);
            } catch (Throwable x) {
                throw new AssertionError(x);
            }
            if (!Arrays.equals(before, p.args) || p.returnEarly() || p.getResult() != null) touched++;
        }
    }

    /** forceKeyFrame() calls that reached the service: which point, on what, with how many args */
    static final List<String> calls = new ArrayList<String>();
    static RuntimeException throwNext;

    private static int ours(ModContext m) {
        return m.count(CpKeyFrame.LOG);
    }

    private static String last(ModContext m) {
        for (int i = m.logs.size() - 1; i >= 0; i--) if (m.logs.get(i).startsWith(CpKeyFrame.LOG)) return m.logs.get(i).substring(CpKeyFrame.LOG.length());
        return "";
    }

    private static boolean ourPoints(ModContext m) {
        return m.points.containsKey(CpKeyFrame.DECODE_FAILURE) || m.points.containsKey(CpKeyFrame.SCREEN_TIMEOUT);
    }

    public static void main(String[] args) {
        gate();
        Handler.clearAll();
        ClassLoader cl = CpKeyFrameTest.class.getClassLoader();
        String dipo = "com.daudio.app.dipo";

        // other apps: nothing of ours
        ModContext other = new ModContext();
        other.settings.put("kor_tbt", Boolean.FALSE);
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.mnsoft.navi", cl, null));
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.android.settings", cl, null));
        is(!ourPoints(other) && ours(other) == 0 && !CpKeyFrame.installed, "the car navigation and other apps: neither DiPO point hooked, no line");

        // setting cp_key_frame off: one line, nothing hooked, and the DiPO part still tried (kor_tbt is its own)
        ModContext off = new ModContext();
        off.settings.put(CpKeyFrame.SETTING, Boolean.FALSE);
        new Nx4KorHooks().appLoaded(off, new LoadedApp(dipo, cl, null));
        is(!ourPoints(off) && ours(off) == 1 && last(off).equals("off (setting cp_key_frame): no key frame asked for by this mod")
                && off.count("Korean turn-by-turn didn't start") == 1, "cp_key_frame off: one line, nothing hooked, Korean turn-by-turn tried as before (" + last(off) + ")");
        CpKeyFrame.installed = false;

        // forceKeyFrame() not there: nothing hooked (the two would only log), an error line
        ModContext missing = new ModContext();
        Points.MISSING.add(CpKeyFrame.FORCE_KEY_FRAME);
        new Nx4KorHooks().appLoaded(missing, new LoadedApp(dipo, cl, null));
        Points.MISSING.clear();
        is(!ourPoints(missing) && missing.count("ERROR " + CpKeyFrame.LOG + "asking for a key frame didn't start") == 1
                && missing.count("Korean turn-by-turn didn't start") == 1, "forceKeyFrame() not in the map: neither hooked, one error line, Korean turn-by-turn tried as before");
        CpKeyFrame.installed = false;

        // one of the two points not there: the other isn't hooked either (no half-hooked part under a "didn't start" line,
        // PR #144 review 2)
        String[] each = { CpKeyFrame.SCREEN_TIMEOUT, CpKeyFrame.DECODE_FAILURE };
        for (String gone : each) {
            ModContext half = new ModContext();
            Points.MISSING.add(gone);
            new Nx4KorHooks().appLoaded(half, new LoadedApp(dipo, cl, null));
            Points.MISSING.clear();
            is(!ourPoints(half) && half.count("ERROR " + CpKeyFrame.LOG + "asking for a key frame didn't start") == 1,
                    gone + " not in the map: the other point isn't hooked either, one error line");
            CpKeyFrame.installed = false;
        }

        // DiPO, kor_tbt off: hooked all the same, once, before the DiPO part; no thread yet
        final ModContext m = new ModContext();
        m.settings.put("kor_tbt", Boolean.FALSE);
        int threads = HandlerThread.started;
        new Nx4KorHooks().appLoaded(m, new LoadedApp(dipo, cl, null));
        new Nx4KorHooks().appLoaded(m, new LoadedApp(dipo, cl, null));
        is(new ArrayList<String>(m.points.keySet()).equals(Arrays.asList(CpKeyFrame.DECODE_FAILURE, CpKeyFrame.SCREEN_TIMEOUT)) && ours(m) == 1
                && last(m).equals("asks the iPhone for a key frame after a decoder failure or a screen timeout (2 s apart at most, none on a timer); a line for each call of the two, 100 lines a process"),
                "DiPO with kor_tbt off: decode_failure and screen_timeout hooked once, one start line (" + last(m) + ")");
        is(HandlerThread.started == threads && Handler.pending() == 0, "no thread and nothing queued before the first call (most drives have none)");

        final FakeCp cp = new FakeCp(m);
        Points.CALLEE = new Points.Callee() {
            @Override
            public Object call(String id, Object target, Object[] a) {
                calls.add(id + (target == cp ? " on the service" : " on something else") + " " + a.length);
                RuntimeException t = throwNext;
                throwNext = null;
                if (t != null) throw t;
                return Integer.valueOf(0);
            }
        };

        // a decoder failure: the call on this part's thread, not on the callback's
        long t0 = SystemClock.now;
        cp.decodeFailure(KeyFrameGate.SEQUENCE_HEADER);
        is(calls.isEmpty() && Handler.pending() == 1 && HandlerThread.started == threads + 1, "decode_failure(2): one thing queued on a thread started now, nothing called on the callback's thread");
        Handler.runUntil(t0);
        is(calls.equals(Arrays.asList(CpKeyFrame.FORCE_KEY_FRAME + " on the service 0")), "then forceKeyFrame() on the callback's service, no args (" + calls + ")");
        is(last(m).equals("decode_failure(2, sequence header) called: key frame asked (the first in this process), forceKeyFrame() returned 0 [this process: 1 failures, 0 timeouts, 1 asked, 0 inside the gap, 0 resets]"),
                "its line: the type, asked, what forceKeyFrame() returned, the counts (" + last(m) + ")");

        // a screen timeout inside the gap: a line, no call
        Handler.runUntil(t0 + 500);
        cp.screenTimeout();
        Handler.runUntil(t0 + 500);
        is(calls.size() == 1 && last(m).equals("screen_timeout called: inside the 2 s gap (asked 500 ms ago), not asked again [this process: 1 failures, 1 timeouts, 1 asked, 1 inside the gap, 0 resets]"),
                "screen_timeout 500 ms later: not asked, a line that says so (" + last(m) + ")");
        Handler.runUntil(t0 + 1999);
        cp.decodeFailure(KeyFrameGate.BLACK_SCREEN);
        Handler.runUntil(t0 + 1999);
        is(calls.size() == 1 && last(m).startsWith("decode_failure(3, black screen) called: inside the 2 s gap (asked 1999 ms ago)"), "a failure at 1999 ms: still inside the gap (" + last(m) + ")");
        // 2 s after the last ask: asked again
        Handler.runUntil(t0 + 2000);
        cp.screenTimeout();
        Handler.runUntil(t0 + 2000);
        is(calls.size() == 2 && last(m).equals("screen_timeout called: key frame asked (the last 2000 ms ago), forceKeyFrame() returned 0 [this process: 2 failures, 2 timeouts, 2 asked, 2 inside the gap, 0 resets]"),
                "screen_timeout at 2000 ms: asked (" + last(m) + ")");

        // never on a timer
        Handler.runUntil(t0 + 600000);
        is(calls.size() == 2 && Handler.pending() == 0, "nothing more without a failure or a timeout (10 minutes)");

        // type 0 (the library's reset) and an unknown type: a line, no call; up to 10 such lines, then nothing queued
        int lines = ours(m);
        cp.decodeFailure(KeyFrameGate.RESET);
        Handler.runUntil(SystemClock.now);
        is(calls.size() == 2 && last(m).startsWith("decode_failure(0, reset) called: not a failure, nothing asked [") && last(m).endsWith(", 1 resets]"), "decode_failure(0): not a failure, not asked (" + last(m) + ")");
        cp.decodeFailure(7);
        Handler.runUntil(SystemClock.now);
        is(calls.size() == 2 && last(m).startsWith("decode_failure(7, unknown type) called: not a failure, nothing asked [") && last(m).endsWith(", 1 of unknown type]"), "decode_failure(7): unknown, not asked (" + last(m) + ")");
        for (int k = 0; k < 1000; k++) cp.decodeFailure(KeyFrameGate.RESET);
        is(Handler.pending() == 8, "1000 more resets: only the lines left of the 10 are queued, nothing else");
        Handler.runUntil(SystemClock.now);
        is(ours(m) == lines + KeyFrameGate.QUIET_LINES_MAX && calls.size() == 2, "10 lines in all for calls that aren't failures, none called");
        Handler.runUntil(SystemClock.now + 2000);
        cp.decodeFailure(KeyFrameGate.NO_OUTPUT);
        Handler.runUntil(SystemClock.now);
        is(calls.size() == 3 && last(m).contains("called: key frame asked") && last(m).contains(" 1001 resets, 1 of unknown type]"), "a failure after them still gets its line and its call, the resets counted (" + last(m) + ")");

        // forceKeyFrame() throws: the stock exception in the line
        Handler.runUntil(SystemClock.now + 2000);
        throwNext = new RuntimeException("no stream");
        cp.screenTimeout();
        Handler.runUntil(SystemClock.now);
        is(calls.size() == 4 && last(m).startsWith("screen_timeout called: key frame asked (the last 2000 ms ago), forceKeyFrame() threw RuntimeException: no stream ["),
                "forceKeyFrame() throws: the stock exception (Points.call's wrapping taken off) (" + last(m) + ")");

        // turned off in the HMG-API app with a call queued: not made
        Handler.runUntil(SystemClock.now + 2000);
        cp.decodeFailure(KeyFrameGate.NO_OUTPUT);
        m.on = false;
        Handler.runUntil(SystemClock.now);
        m.on = true;
        is(calls.size() == 4 && last(m).contains("key frame asked (the last 2000 ms ago), not called (turned off in the HMG-API app) ["), "the mod turned off in the HMG-API app meanwhile: not called (" + last(m) + ")");

        is(cp.touched == 0, "the hooks change no arg, set no result, never return early (observe)");

        // 100 lines a process, the last says so; key frames are still asked for after that, without lines
        while (ours(m) < 1 + KeyFrameGate.LINES_MAX) {
            Handler.runUntil(SystemClock.now + 2000);
            cp.screenTimeout();
            Handler.runUntil(SystemClock.now);
        }
        is(ours(m) == 1 + KeyFrameGate.LINES_MAX && last(m).endsWith("(100 lines: no more in this process)"), "100 lines a process (besides the start line), the last says so (" + last(m) + ")");
        int c = calls.size();
        Handler.runUntil(SystemClock.now + 2000);
        cp.screenTimeout();
        Handler.runUntil(SystemClock.now);
        cp.screenTimeout();
        cp.decodeFailure(KeyFrameGate.RESET);
        is(Handler.pending() == 0, "past the lines: a timeout inside the gap and a reset queue nothing");
        Handler.runUntil(SystemClock.now);
        is(calls.size() == c + 1 && ours(m) == 1 + KeyFrameGate.LINES_MAX, "past the lines: a timeout outside the gap is still asked for, without a line");
        is(HandlerThread.started == threads + 1, "one thread in all");

        Handler.clearAll();
        Points.CALLEE = null;
        System.out.println(fails == 0 ? "ok" : "FAIL " + fails);
    }

    /** KeyFrameGate alone */
    private static void gate() {
        KeyFrameGate g = new KeyFrameGate();
        KeyFrameGate.Step s = g.screenTimeout(0L);
        is(s.ask && s.line() && s.head.equals("screen_timeout called: key frame asked (the first in this process)"), "gate: the first timeout asks, at any clock value (" + s.head + ")");
        is(!g.decodeFailure(1, 1999L).ask && g.decodeFailure(2, 2000L).ask && !g.screenTimeout(3999L).ask && g.screenTimeout(4000L).ask,
                "gate: the gap is from the last ask (1999 ms no, 2000 ms yes), and a call inside it doesn't move it");
        is(!g.decodeFailure(0, 10000L).ask && !g.decodeFailure(4, 20000L).ask && !g.decodeFailure(-1, 30000L).ask && g.decodeFailure(3, 40000L).ask,
                "gate: types 0, 4 and -1 never ask; 1-3 do");
        is(g.failures == 3 && g.timeouts == 3 && g.asked == 4 && g.inGap == 2 && g.resets == 1 && g.unknown == 2, "gate: counts by kind");
        KeyFrameGate q = new KeyFrameGate();
        for (int k = 0; k < KeyFrameGate.QUIET_LINES_MAX; k++) q.decodeFailure(0, k);
        is(q.decodeFailure(0, 100L) == KeyFrameGate.NONE && q.decodeFailure(9, 100L) == KeyFrameGate.NONE, "gate: past 10 quiet lines, a reset or an unknown type is NONE (the same object, nothing queued)");
        KeyFrameGate f = new KeyFrameGate();
        for (int k = 0; k < KeyFrameGate.LINES_MAX; k++) f.decodeFailure(1, k * 10L);
        KeyFrameGate.Step a = f.screenTimeout(100000L), b = f.screenTimeout(100001L);
        is(a.ask && !a.line() && b == KeyFrameGate.NONE, "gate: past the lines, an ask comes without a line, the rest is NONE");
    }
}
