package io.github.jayparklab.nx4kor.hook;

import android.os.Handler;
import android.os.SystemClock;

import java.util.ArrayList;
import java.util.List;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * Iap2Handover (#131) on the TrapBar test stubs (one handler queue, a test clock, a ModContext that keeps the hooks).
 * A fake stock iAP2 service runs its receive_connect / receive_disconnect as a hooked method does: before hooks, the
 * original (which can throw as the stock InitSupportLanguage race does), after hooks with the exception. The official
 * mod's handover calls it directly; Iap2Handover's call goes through Points.call (the stub sends it to the fake).
 */
public final class Iap2HandoverTest {
    private static int fails;

    private static void is(boolean ok, String what) {
        System.out.println((ok ? "ok " : "FAIL ") + what);
        if (!ok) fails++;
    }

    /** The stock Iap2Service as far as the hook sees it */
    static final class FakeIap2 {
        final ModContext mod;
        /** the next this many receive_connect calls throw (the race) */
        int throwsLeft;
        /** connects that reached the queue (stock: Message what=1) */
        final List<Integer> queued = new ArrayList<Integer>();
        int connects;

        FakeIap2(ModContext mod) {
            this.mod = mod;
        }

        void connect(int comp) {
            connects++;
            run(Iap2Handover.CONNECT, comp, throwsLeft > 0);
        }

        void disconnect(int comp) {
            run(Iap2Handover.DISCONNECT, comp, false);
        }

        private void run(String point, int comp, boolean fail) {
            MethodHook h = mod.points.get(point);
            MethodHook.Param p = new MethodHook.Param(null, this, new Object[] { Integer.valueOf(comp) });
            RuntimeException t = null;
            try {
                if (h != null) h.before(p);
                if (fail) {
                    throwsLeft--;
                    t = new ArrayIndexOutOfBoundsException("length=0; index=1");
                } else if (point.equals(Iap2Handover.CONNECT)) {
                    queued.add(Integer.valueOf(comp));
                }
                p.setThrowable(t);
                if (h != null) h.after(p);
            } catch (Throwable x) {
                throw new AssertionError(x);
            }
            if (t != null) throw t;
        }

        /** the official mod's handover (Wireless.btAttach, any of its three ways): stopBt (disconnect 4), then connect 5; a throw is logged there */
        boolean handover() {
            return attach(4);
        }

        /** the official re-attach (DiPO's BT_ATTACHED again): stopBt disconnects 5, then connect 5 */
        boolean reattach() {
            return attach(5);
        }

        private boolean attach(int stop) {
            disconnect(stop);
            try {
                connect(5);
                return true;
            } catch (ArrayIndexOutOfBoundsException e) {
                return false;
            }
        }
    }

    private static int ours(ModContext m) {
        return m.count(Iap2Handover.LOG);
    }

    private static String last(ModContext m) {
        for (int i = m.logs.size() - 1; i >= 0; i--) if (m.logs.get(i).startsWith(Iap2Handover.LOG)) return m.logs.get(i).substring(Iap2Handover.LOG.length());
        return "";
    }

    private static int badCalls;

    public static void main(String[] args) {
        Handler.clearAll();
        ClassLoader cl = Iap2HandoverTest.class.getClassLoader();

        // other apps: nothing of ours
        ModContext other = new ModContext();
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.daudio.app.dipo", cl, null));
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.mnsoft.navi", cl, null));
        is(!other.points.containsKey(Iap2Handover.CONNECT) && !other.points.containsKey(Iap2Handover.DISCONNECT) && ours(other) == 0 && !Iap2Handover.installed,
                "DiPO and the car navigation: neither iAP2 point hooked");

        // the iAP2 server, kor_tbt off: hooked all the same, once
        final ModContext m = new ModContext();
        m.settings.put("kor_tbt", Boolean.FALSE);
        new Nx4KorHooks().appLoaded(m, new LoadedApp(Iap2Handover.IAP2, cl, null));
        new Nx4KorHooks().appLoaded(m, new LoadedApp(Iap2Handover.IAP2, cl, null));
        is(new ArrayList<String>(m.points.keySet()).equals(java.util.Arrays.asList(Iap2Handover.DISCONNECT, Iap2Handover.CONNECT)) && ours(m) == 1
                && m.count("calls receive_connect(5) again if it throws") == 1,
                "com.tcc.iap2server: receive_disconnect then receive_connect hooked once (the stop first: never a call again without it), one line, kor_tbt off too");

        final FakeIap2 svc = new FakeIap2(m);
        Points.CALLEE = new Points.Callee() {
            @Override
            public Object call(String id, Object target, Object[] a) {
                if (!(id.equals(Iap2Handover.CONNECT) && target == svc && a.length == 1 && Integer.valueOf(5).equals(a[0]))) badCalls++;
                ((FakeIap2) target).connect(((Integer) a[0]).intValue());
                return null;
            }
        };

        // a handover that goes through: nothing from us
        is(svc.handover() && svc.queued.size() == 1 && ours(m) == 1 && Handler.pending() == 0, "a handover that goes through: no line, nothing waiting");

        // the race: called again 300 ms later, and that call isn't taken for someone else's
        svc.throwsLeft = 1;
        long t0 = SystemClock.now;
        is(!svc.handover() && Handler.pending() == 1, "the handover's receive_connect(5) throws: a call again waits");
        is("receive_connect(5) threw ArrayIndexOutOfBoundsException: length=0; index=1: calling it again in 300 ms (#1 of 3)".equals(last(m)), "its line: the stock exception, 300 ms, #1 of 3 (" + last(m) + ")");
        Handler.runUntil(t0 + 299);
        is(svc.connects == 2, "not before 300 ms");
        Handler.runUntil(t0 + 300);
        is(svc.connects == 3 && svc.queued.size() == 2 && svc.queued.get(1).intValue() == 5, "at 300 ms receive_connect(5) again reaches the queue");
        is("receive_connect(5) again #1 went through, 300 ms after the first failure".equals(last(m)) && m.count("dropped") == 0 && Handler.pending() == 0,
                "a line that it went through; our own call doesn't drop or restart it (" + last(m) + ")");

        // the call again throws too: 1 s, then it goes through
        svc.throwsLeft = 2;
        t0 = SystemClock.now;
        svc.handover();
        Handler.runUntil(t0 + 300);
        is("receive_connect(5) again #1 threw ArrayIndexOutOfBoundsException: length=0; index=1: calling it again in 1000 ms (#2 of 3)".equals(last(m)),
                "our call throws: the stock exception (Points.call's wrapping taken off), 1000 ms, #2 (" + last(m) + ")");
        Handler.runUntil(t0 + 1299);
        is(svc.connects == 5, "not before 1.3 s");
        Handler.runUntil(t0 + 1300);
        is("receive_connect(5) again #2 went through, 1300 ms after the first failure".equals(last(m)) && svc.queued.size() == 3, "#2 at 1.3 s goes through (" + last(m) + ")");

        // all three throw: 3 s for the last, then it gives up
        svc.throwsLeft = 4;
        t0 = SystemClock.now;
        svc.handover();
        Handler.runUntil(t0 + 1300);
        is(last(m).endsWith("calling it again in 3000 ms (#3 of 3)"), "#2 throws: 3000 ms for #3 (" + last(m) + ")");
        Handler.runUntil(t0 + 4300);
        is(last(m).startsWith("receive_connect(5) again #3 threw ArrayIndexOutOfBoundsException") && last(m).endsWith("giving up (component 5 stays down until CarPlay reconnects)")
                && svc.connects == 10 && svc.queued.size() == 3 && Handler.pending() == 0, "#3 throws at 4.3 s: gives up, nothing waiting (" + last(m) + ")");
        Handler.runUntil(t0 + 60000);
        is(svc.connects == 10, "no 4th call");

        // the official mod's detach or re-attach: receive_disconnect(5) drops it
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        Handler.runUntil(t0 + 100);
        svc.disconnect(5);
        is("receive_disconnect(5) was called: call again #1 dropped".equals(last(m)) && Handler.pending() == 0, "receive_disconnect(5) meanwhile: dropped (" + last(m) + ")");
        Handler.runUntil(t0 + 60000);
        is(svc.connects == 11, "and not called again");

        // the official re-attach (disconnect 5, connect 5 that goes through) while ours waits: only theirs
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        Handler.runUntil(t0 + 200);
        int q = svc.queued.size();
        is(svc.reattach(), "the official re-attach meanwhile goes through");
        Handler.runUntil(t0 + 60000);
        is(svc.connects == 13 && svc.queued.size() == q + 1 && m.count("receive_disconnect(5) was called: call again #1 dropped") == 2,
                "one component 5 connect queued (theirs), ours dropped by their disconnect");

        int c0;
        // a USB phone (another component) while ours waits: dropped
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        svc.connect(2);
        is("receive_connect(2) was called: call again #1 dropped".equals(last(m)) && Handler.pending() == 0, "someone else's receive_connect(2): dropped (" + last(m) + ")");

        // someone else's receive_connect(5) that throws while ours waits: the old call dropped, a run of its own from #1
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        Handler.runUntil(t0 + 100);
        svc.throwsLeft = 1;
        try {
            svc.connect(5);
        } catch (ArrayIndexOutOfBoundsException e) {
            // logged by the caller
        }
        is(m.count("receive_connect(5) was called: call again #1 dropped") == 1 && last(m).endsWith("calling it again in 300 ms (#1 of 3)") && Handler.pending() == 1,
                "a throwing receive_connect(5) meanwhile: the old call dropped, a new run from #1 (" + last(m) + ")");
        c0 = svc.connects;
        Handler.runUntil(t0 + 399);
        is(svc.connects == c0, "the old 300 ms is gone: nothing at 300 ms, the new one at 400 ms");
        Handler.runUntil(t0 + 400);
        is("receive_connect(5) again #1 went through, 300 ms after the first failure".equals(last(m)) && Handler.pending() == 0, "the new run's #1 goes through, timed from the new failure (" + last(m) + ")");

        // component 4 (the Bluetooth session) throwing, or receive_disconnect(4): not ours to call again
        int before = ours(m);
        svc.throwsLeft = 1;
        try {
            svc.connect(4);
        } catch (ArrayIndexOutOfBoundsException e) {
            // logged by the caller
        }
        is(ours(m) == before && Handler.pending() == 0, "receive_connect(4) throwing: no call again");
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        svc.disconnect(4);
        is(Handler.pending() == 1, "receive_disconnect(4) meanwhile: still waiting");
        Handler.runUntil(t0 + 300);
        is(last(m).startsWith("receive_connect(5) again #1 went through"), "and #1 goes through");

        // turned off in the HMG-API app while it waits: no call
        svc.throwsLeft = 1;
        t0 = SystemClock.now;
        svc.handover();
        m.on = false;
        int c = svc.connects;
        Handler.runUntil(t0 + 60000);
        is("turned off in the HMG-API app: receive_connect(5) not called again".equals(last(m)) && svc.connects == c && Handler.pending() == 0,
                "the mod turned off in the HMG-API app: not called (" + last(m) + ")");
        m.on = true;

        // a stuck server can't fill the log: 60 lines a process, the last says so
        for (int k = 0; k < 40; k++) {
            svc.throwsLeft = 1;
            svc.handover();
            svc.disconnect(5);
        }
        is(ours(m) == 1 + Iap2Handover.LINES_MAX && last(m).endsWith("(60 lines: no more in this process)"),
                "60 lines a process (besides the start line), the last says so (" + ours(m) + ")");
        is(badCalls == 0, "each call of ours: receive_connect on the service whose call threw, with 5");
        Handler.clearAll();
        Points.CALLEE = null;

        System.out.println(fails == 0 ? "ok" : "FAIL " + fails);
    }
}
