package io.github.jayparklab.nx4kor.hook;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * #131 (2026-12-03): once a wireless CarPlay session, the official wireless mod hands iAP2 over to the CarPlay channel
 * (component 5) in the stock iAP2 server (com.tcc.iap2server): by default when iAP2 data first comes in on the CarPlay
 * channel, earlier if Bluetooth drops (persist.ev6.cpwl.handover=created: when the session is created). Each way it
 * calls, on the main thread, receive_disconnect(4), which only queues the disconnect for the server's worker thread, then
 * receive_connect(5), which rebuilds the connection info (Iap2InitInformationMsg.init) before it queues the connect. The
 * worker thread rebuilds the same info for the disconnect at the same time, and the stock InitSupportLanguage can then
 * read the other thread's new language array before it is filled (ArrayIndexOutOfBoundsException length=0; index=1).
 * receive_connect(5) throws before it queues anything, so component 5 never starts and the phone sends no guidance until
 * CarPlay reconnects; DiPO gets no signal, so the official mod's re-attach doesn't run.
 *
 * Here, in the iAP2 server process, receive_connect and receive_disconnect are observed only (the official mod calls them
 * through Points.call and declares neither). When a receive_connect(5) that isn't ours throws, it is called again with the
 * same service, on the main thread, WAITS later (3 calls at most, 4.3 s in all: within the official re-attach's 8 s wait
 * for ready). The failed call changed nothing (the stock method throws before it queues), and no disconnect races with a
 * call made later, so a call again starts component 5 as the handover meant to. It stops as soon as anyone else calls
 * receive_connect (any component: the official mod's re-attach, a USB phone) or receive_disconnect(5) (the official
 * mod's detach or re-attach), so it never attaches beside them. Not tied to kor_tbt (it isn't turn-by-turn only: Now
 * Playing comes over the same session); off in the HMG-API app: nothing.
 */
final class Iap2Handover {
    static final String LOG = "iAP2 server (NX4 KOR, #131): ";
    static final String IAP2 = "com.tcc.iap2server";
    static final String CONNECT = "iap2.service.receive_connect";
    static final String DISCONNECT = "iap2.service.receive_disconnect";
    /** the CarPlay channel: the official mod's handover target */
    static final int CARPLAY = 5;
    /** the wait before each call again (ms) */
    static final long[] WAITS = { 300L, 1000L, 3000L };
    /** lines a process (failures are rare; a stuck server can't fill the log) */
    static final int LINES_MAX = 60;

    private static final Object LOCK = new Object();
    private static ModContext mod;
    private static ClassLoader cl;
    private static Handler main;
    static boolean installed;
    /** a call again is waiting on main */
    private static boolean waiting;
    /** calls again done in this run */
    private static int tries;
    private static long failedAt;
    private static Object svc;
    /** the thread running our own call (its hook call is ours: again() sees how it went) */
    private static volatile Thread ours;
    private static int lines;

    private static final Runnable AGAIN = new Runnable() {
        @Override
        public void run() {
            again();
        }
    };

    private Iap2Handover() {
    }

    /** The iAP2 server process, once */
    static void install(ModContext m, LoadedApp app) {
        if (installed) return;
        installed = true;
        mod = m;
        cl = app.classLoader;
        main = new Handler(Looper.getMainLooper());
        // the stop first: if hooking either throws, a call again never runs without the way to drop it
        m.hook(cl, DISCONNECT, new MethodHook() {
            @Override
            protected void beforeHookedMethod(Param p) {
                if (comp(p) == CARPLAY) disconnectCalled();
            }
        });
        m.hook(cl, CONNECT, new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                if (Thread.currentThread() == ours) return;
                connectCalled(p.thisObject, comp(p), p.getThrowable());
            }
        });
        m.log(LOG + "calls receive_connect(5) again if it throws (the official mod's CarPlay channel handover)");
    }

    private static int comp(MethodHook.Param p) {
        Object[] a = p.args;
        return a != null && a.length > 0 && a[0] instanceof Integer ? ((Integer) a[0]).intValue() : -1;
    }

    /** Someone else's receive_connect(comp) has returned or thrown */
    static void connectCalled(Object service, int comp, Throwable thrown) {
        synchronized (LOCK) {
            if (waiting) drop("receive_connect(" + comp + ") was called");
            if (comp != CARPLAY || thrown == null || service == null) return;
            svc = service;
            tries = 0;
            failedAt = SystemClock.elapsedRealtime();
            later("receive_connect(5) threw " + why(thrown));
        }
    }

    static void disconnectCalled() {
        synchronized (LOCK) {
            if (waiting) drop("receive_disconnect(5) was called");
        }
    }

    /** a call again, on main; the call itself is outside the lock */
    static void again() {
        Object s;
        int k;
        synchronized (LOCK) {
            if (!waiting) return;
            waiting = false;
            if (!mod.enabled()) {
                line("turned off in the HMG-API app: receive_connect(5) not called again");
                end();
                return;
            }
            k = ++tries;
            s = svc;
        }
        Throwable t = null;
        ours = Thread.currentThread();
        try {
            Points.call(cl, CONNECT, s, Integer.valueOf(CARPLAY));
        } catch (Throwable e) {
            t = e;
        } finally {
            ours = null;
        }
        synchronized (LOCK) {
            if (waiting || tries != k) return;   // someone else's call meanwhile (on another thread) started a run of its own
            if (t == null) {
                line("receive_connect(5) again #" + k + " went through, " + (SystemClock.elapsedRealtime() - failedAt) + " ms after the first failure");
                end();
            } else if (k >= WAITS.length) {
                line("receive_connect(5) again #" + k + " threw " + why(t) + ": giving up (component 5 stays down until CarPlay reconnects)");
                end();
            } else {
                later("receive_connect(5) again #" + k + " threw " + why(t));
            }
        }
    }

    private static void later(String head) {
        long w = WAITS[tries];
        waiting = true;
        main.postDelayed(AGAIN, w);
        line(head + ": calling it again in " + w + " ms (#" + (tries + 1) + " of " + WAITS.length + ")");
    }

    private static void drop(String what) {
        waiting = false;
        main.removeCallbacks(AGAIN);
        line(what + ": call again #" + (tries + 1) + " dropped");
        end();
    }

    private static void end() {
        tries = 0;
        svc = null;
    }

    private static void line(String s) {
        if (lines >= LINES_MAX) return;
        lines++;
        mod.log(LOG + s + (lines == LINES_MAX ? " (" + LINES_MAX + " lines: no more in this process)" : ""));
    }

    /** the stock exception: Points.call wraps it ("<point> threw"), the hook gets it as it is */
    static String why(Throwable t) {
        if (t instanceof IllegalStateException && t.getCause() != null && String.valueOf(t.getMessage()).endsWith(" threw")) t = t.getCause();
        String s = t.getMessage();
        return s == null ? t.getClass().getSimpleName() : t.getClass().getSimpleName() + ": " + s;
    }
}
