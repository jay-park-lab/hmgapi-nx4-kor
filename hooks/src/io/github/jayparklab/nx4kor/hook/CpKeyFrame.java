package io.github.jayparklab.nx4kor.hook;
// NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#122). The wiring (observe DiPO's decoder failure and screen timeout,
// call CarPlayService.forceKeyFrame() on the callback's service through Points.call, on a thread of its own, never on the
// callback's) follows Dipo.picture() of Open-HMG/hmgapi-wireless-cp-aa PR #16 (nlwstein, open draft, head 034821b,
// AGPL-3.0), whose decisions come from lemoyneiv/gen5w-suite d7fb3da patches/wireless-picture/Keyframes.java (AGPL-3.0).
// NX4 KOR's: no session hooks and no periodic key frame, the thread started at the first call, the setting cp_key_frame, a
// line for each call (KeyFrameGate), and the mod turned off in the HMG-API app checked before the call.

import android.os.Handler;
import android.os.HandlerThread;
import android.os.SystemClock;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * #122 (2026-12-04): the CarPlay picture freezing or going black while the sound goes on. In DiPO
 * (com.daudio.app.dipo) the stock CarPlay library reports a decoder failure (CarPlayService.onNotifyDecodeFailure) or a
 * screen timeout (onScreenTimeout), and DiPO only logs both. Here both are observed only (args, result and exceptions as
 * they are), and after a failure of type 1-3 or a timeout this mod asks the phone for a key frame
 * (CarPlayService.forceKeyFrame() through Points.call, on the service the callback came on), at most once every
 * KeyFrameGate.MIN_GAP_MS, never on a timer (KeyFrameGate has the why and the when).
 *
 * The three points are in the NX4 map but have never been hooked or called on this car (docs/hook-map.md), so every call
 * of the two gets a line (up to KeyFrameGate.LINES_MAX a process): the car's log tells whether they come and what
 * forceKeyFrame() answers. forceKeyFrame() is looked up first: without it nothing is hooked.
 *
 * Not tied to kor_tbt (the picture, not turn-by-turn), and not in DiPO's app part (it needs no DiPO class: the service
 * comes with the callback). Setting cp_key_frame off: nothing (for when the official wireless mod asks for key frames
 * itself). Off in the HMG-API app: HMG-API passes the hooks, and a call already queued isn't made.
 */
final class CpKeyFrame {
    static final String LOG = "CarPlay picture (NX4 KOR, #122): ";
    static final String SETTING = "cp_key_frame";
    static final String DECODE_FAILURE = "dipo.carplay.decode_failure";
    static final String SCREEN_TIMEOUT = "dipo.carplay.screen_timeout";
    static final String FORCE_KEY_FRAME = "dipo.carplay.force_key_frame";

    static boolean installed;
    private static ModContext mod;
    private static ClassLoader cl;
    static final KeyFrameGate gate = new KeyFrameGate();
    /** the thread the call and the line run on: started at the first call of the two (most drives have none) */
    private static Handler handler;

    private CpKeyFrame() {
    }

    /** DiPO's process, once (Nx4KorHooks.appLoaded, before kor_tbt is looked at) */
    static void install(ModContext m, LoadedApp app) {
        if (installed) return;
        installed = true;
        if (!m.settingBoolean(SETTING, true)) {
            m.log(LOG + "off (setting " + SETTING + "): no key frame asked for by this mod");
            return;
        }
        mod = m;
        cl = app.classLoader;
        // the call first (throws if it isn't there): without it the two hooks would only log
        Points.method(cl, FORCE_KEY_FRAME);
        m.hook(cl, DECODE_FAILURE, new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                Object[] a = p.args;
                int type = a != null && a.length > 0 && a[0] instanceof Integer ? ((Integer) a[0]).intValue() : -1;
                queue(p.thisObject, gate.decodeFailure(type, SystemClock.elapsedRealtime()));
            }
        });
        m.hook(cl, SCREEN_TIMEOUT, new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                queue(p.thisObject, gate.screenTimeout(SystemClock.elapsedRealtime()));
            }
        });
        m.log(LOG + "asks the iPhone for a key frame after a decoder failure or a screen timeout (" + KeyFrameGate.MIN_GAP_MS / 1000
                + " s apart at most, none on a timer); a line for each call of the two, " + KeyFrameGate.LINES_MAX + " lines a process");
    }

    /** on the callback's thread: nothing but the gate's decision unless there is a call or a line */
    static void queue(final Object service, final KeyFrameGate.Step s) {
        if (s == KeyFrameGate.NONE) return;
        handler().post(new Runnable() {
            @Override
            public void run() {
                ask(service, s);
            }
        });
    }

    private static synchronized Handler handler() {
        if (handler == null) {
            HandlerThread t = new HandlerThread("nx4kor-cp-keyframe");
            t.start();
            handler = new Handler(t.getLooper());
        }
        return handler;
    }

    /** on this part's thread: the call (outside any lock), then the line */
    static void ask(Object service, KeyFrameGate.Step s) {
        String result = "";
        if (s.ask) {
            if (!mod.enabled()) {
                result = ", not called (turned off in the HMG-API app)";
            } else if (service == null) {
                result = ", not called (no service)";
            } else {
                try {
                    result = ", forceKeyFrame() returned " + Points.call(cl, FORCE_KEY_FRAME, service);
                } catch (Throwable t) {
                    result = ", forceKeyFrame() threw " + why(t);
                }
            }
        }
        if (s.line()) mod.log(LOG + s.head + result + s.tail);
    }

    /** the stock exception: Points.call wraps it ("<point> threw") */
    static String why(Throwable t) {
        if (t instanceof IllegalStateException && t.getCause() != null && String.valueOf(t.getMessage()).endsWith(" threw")) t = t.getCause();
        String s = t.getMessage();
        return s == null ? t.getClass().getSimpleName() : t.getClass().getSimpleName() + ": " + s;
    }
}
