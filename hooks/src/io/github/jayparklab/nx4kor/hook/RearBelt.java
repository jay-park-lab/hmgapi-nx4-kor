package io.github.jayparklab.nx4kor.hook;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Binder;
import android.os.Parcel;
import android.os.Process;
import android.os.SystemClock;

import java.io.FileInputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

import hmgapi.hook.Hooks;
import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * #126 (2026-12-03, owner's request): logs each query of a rear seat belt buckle or rear SBR mat through the stock
 * ITM_HSCANService, to see on the car whether anything on NX4 asks for them, who and when (to line up with when the rear
 * belt warning sounded). The log reads only: it never changes an argument, a reply or a result; the one change is the #127 test
 * below, only while the owner has set a test value (tests/mod-test.sh checks the source for that).
 *   - service side: ITM_HSCANService$Stub.onTransact, only for those methods' transaction codes, in whichever process
 *     serves HSCAN. The caller is Binder's calling pid and uid (native callers too); the value is read back from the
 *     reply and the reply's position put back.
 *   - caller side: ITM_HSCANService$Stub$Proxy.<method> in each process that has HSCAN (Java callers).
 * Where: ITM_HSCANService is in /system/framework/com.hkmc.ext.hcan.jar, a shared library (uses-library) that each app
 * using it loads in its own class loader, not on the boot class path (HMG-API MapCheck, Hub; PR #129 review 1). So the
 * zygote (Nx4KorHooks.zygoteInit) hooks it only where the boot class path has it, and otherwise each app process
 * (Nx4KorHooks.appLoaded) looks it up once in its own class loader and hooks it there; most apps don't have it and leave
 * no line. Which methods: BeltLog.rear (the NX4 map has none of them, so by name). When a line: BeltLog.note (first
 * query, each change, otherwise one a minute; 200 lines a process). A firmware without them leaves one line with the
 * belt-like names it has. Lines go to the HMG-API log (hmgapi-log.log in diag).
 *
 * #127 test (2026-12-08, owner's request): the one change. With a test value set in the manager app (latched 1 or
 * unlatched 0), the caller side gives it as the result of the three rear buckle queries (BeltLog.buckle) instead of the
 * stock value, to see on the car whether the cluster's latched chime follows what the telematics service reads (the
 * service that answers runs in no hooked process, so only the caller side can). Mats, front seats and the service side
 * stay as they are. The value is in TEST_FILE (root writes it, mod/bin/status.sh --take; it stays over a reboot until the
 * owner turns it off, owner's decision 2026-12-08): read once at the first buckle query in the process and again only
 * when TEST_ACTION comes (the broadcast carries nothing, so anyone sending it only makes us read the file root writes).
 * A query reads a volatile int. A line for each value read that differs, and one at the start when it is on.
 */
final class RearBelt {
    static final String LOG = "rear belt (NX4 KOR, #126): ";
    static final String POINT = "framework.hscan_service";

    private static ModContext mod;
    /** this process looked for HSCAN already (an app forked after the zygote hooked the boot class path's: true) */
    static boolean tried;
    /** the hooked methods, by name; codes[i] is names[i]'s transaction code (-1: not found) */
    private static String[] names;
    private static Class<?>[] rets;
    private static int[] codes;
    /** set in the zygote while empty: each forked process gets its own (RearBelt never logs a query in the zygote) */
    private static final BeltLog belt = new BeltLog();
    /** onTransact before → after on one thread (one holder a binder thread) */
    private static final ThreadLocal<Pending> pending = new ThreadLocal<Pending>();
    static String self;

    /** #127 test: the file root writes for the manager app (644), and the broadcast that says it changed */
    static String testFile = "/data/hmgapi/public/nx4-kor-belt.txt";
    static final String TEST_ACTION = "io.github.jayparklab.nx4kor.BELT_TEST";
    /** the test value now (BeltLog.TEST_OFF: the stock results) */
    static volatile int test = BeltLog.TEST_OFF;
    /** this process read the file and listens for TEST_ACTION (at its first buckle query) */
    static volatile boolean testStarted;
    /** the app's context, for the receiver (every app process sets it; only one with HSCAN's buckle queries uses it) */
    static volatile Context ctx;

    /** A rear query being served: which method, its reply and where the reply stood before the service wrote it */
    private static final class Pending {
        int index = -1;
        int from;
        Parcel reply;
    }

    private RearBelt() {
    }

    /** The zygote: hooks once for every app when the boot class path has ITM_HSCANService, else leaves it to each app */
    static void zygote(ModContext m) {
        mod = m;
        Class<?> itf;
        try {
            itf = Points.cls(null, POINT);
        } catch (Throwable t) {
            m.log(LOG + "ITM_HSCANService not found with the boot class loader (" + why(t) + "): looking it up in each app's class loader");
            return;
        }
        tried = true;
        hook(m, itf, "zygote");
    }

    /** Each app process, once: with the app's class loader, which has the com.hkmc.ext.hcan library if the app uses it */
    static void app(ModContext m, LoadedApp app) {
        if (app.context != null) ctx = app.context;   // the receiver for the test value, where the zygote hooked too
        if (tried) return;
        tried = true;
        mod = m;
        Class<?> itf;
        try {
            itf = Points.cls(app.classLoader, POINT);
        } catch (Throwable t) {
            return;   // an app without HSCAN (most of them): nothing to log
        }
        if (app.processName != null) self = app.processName;
        hook(m, itf, self());
    }

    private static void hook(ModContext m, Class<?> itf, String where) {
        Method[] all = itf.getDeclaredMethods();
        List<String> like = new ArrayList<String>();
        List<Method> rear = new ArrayList<Method>();
        for (Method x : all) {
            if (!BeltLog.beltLike(x.getName())) continue;
            if (BeltLog.rear(x.getName())) rear.add(x);
            else like.add(x.getName());
        }
        Collections.sort(like);
        Collections.sort(rear, new Comparator<Method>() {
            @Override
            public int compare(Method a, Method b) {
                return a.getName().compareTo(b.getName());
            }
        });
        String others = like.isEmpty() ? "none" : join(like);
        if (rear.isEmpty()) {
            m.log(LOG + "no rear belt or SBR query in ITM_HSCANService (in " + where + "; " + all.length + " methods; other belt-like: " + others + ")");
            return;
        }
        int n = rear.size();
        String[] nm = new String[n];
        Class<?>[] rt = new Class<?>[n];
        int[] cd = new int[n];
        List<String> listed = new ArrayList<String>();
        for (int i = 0; i < n; i++) {
            nm[i] = rear.get(i).getName();
            rt[i] = rear.get(i).getReturnType();
            cd[i] = -1;
            listed.add(nm[i] + ":" + rt[i].getSimpleName());
        }
        names = nm;
        rets = rt;
        codes = cd;
        ClassLoader cl = itf.getClassLoader();
        String server;
        try {
            Class<?> stub = Class.forName(itf.getName() + "$Stub", false, cl);
            int found = 0;
            for (int i = 0; i < n; i++) {
                try {
                    Field f = stub.getDeclaredField("TRANSACTION_" + nm[i]);
                    f.setAccessible(true);
                    cd[i] = f.getInt(null);
                    found++;
                } catch (Throwable t) {
                    // that one isn't logged on the service side
                }
            }
            if (found == 0) throw new NoSuchFieldException("TRANSACTION_*");
            Hooks.findAndHookMethod(stub, "onTransact", int.class, Parcel.class, Parcel.class, int.class, serverHook());
            server = found + "/" + n;
        } catch (Throwable t) {
            server = "no (" + t.getClass().getSimpleName() + ")";
        }
        int client = 0;
        String clientWhy = "";
        try {
            Class<?> proxy = Class.forName(itf.getName() + "$Stub$Proxy", false, cl);
            for (int i = 0; i < n; i++) {
                try {
                    Class<?>[] p = rear.get(i).getParameterTypes();
                    Object[] a = new Object[p.length + 1];
                    System.arraycopy(p, 0, a, 0, p.length);
                    a[p.length] = clientHook(i, BeltLog.buckle(nm[i]));
                    Hooks.findAndHookMethod(proxy, nm[i], a);
                    client++;
                } catch (Throwable t) {
                    clientWhy = " (" + t.getClass().getSimpleName() + ")";
                }
            }
        } catch (Throwable t) {
            clientWhy = " (" + t.getClass().getSimpleName() + ")";
        }
        m.log(LOG + "logging queries of " + join(listed) + " (in " + where + "; service side " + server + ", caller side " + client + "/" + n
                + clientWhy + "; other belt-like: " + others + ")");
    }

    private static MethodHook serverHook() {
        return new MethodHook() {
            @Override
            protected void beforeHookedMethod(Param p) {
                int i = index(((Integer) p.args[0]).intValue());
                if (i < 0) return;   // any other HSCAN query: nothing more
                Parcel reply = (Parcel) p.args[2];
                if (reply == null) return;   // nothing to read back
                Pending s = pending.get();
                if (s == null) {
                    s = new Pending();
                    pending.set(s);
                }
                s.index = i;
                s.reply = reply;
                s.from = reply.dataPosition();
            }

            @Override
            protected void afterHookedMethod(Param p) {
                Pending s = pending.get();
                // only the call whose before was ours: a call nested on this binder thread (the service calling out and
                // being called back) has another reply and leaves the outer call's state alone (PR #129 review 5)
                if (s == null || s.index < 0 || s.reply != p.args[2]) return;
                int i = s.index;
                Parcel reply = s.reply;
                s.index = -1;
                s.reply = null;   // Parcels are pooled: don't hold one
                if (!mod.enabled() || p.hasThrowable()) return;
                try {
                    Object v = readBack(reply, s.from, rets[i]);
                    int pid = Binder.getCallingPid();
                    String what = belt.note(i * 2, pid, v, SystemClock.elapsedRealtime());
                    if (what == null) return;
                    mod.log(LOG + names[i] + " = " + v + " (served in " + self() + " to pid " + pid + " " + name(pid)
                            + " uid " + Binder.getCallingUid() + "; " + what + ")");
                } catch (Throwable t) {
                    // the stock call already went through
                }
            }
        };
    }

    /** buckle: one of the three rear buckle queries, whose result the test value replaces (#127) */
    private static MethodHook clientHook(final int i, final boolean buckle) {
        return new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                if (!mod.enabled() || p.hasThrowable()) return;
                Object v = p.getResult();
                int t = buckle ? testValue() : BeltLog.TEST_OFF;
                if (t != BeltLog.TEST_OFF) {
                    Object put = BeltLog.boxed(rets[i], t);
                    if (put != null) p.setResult(put);
                    else t = BeltLog.TEST_OFF;   // a return type the test doesn't give: the stock result
                }
                try {
                    if (v instanceof Byte) v = Integer.valueOf(((Byte) v).intValue());
                    // the stock value and the given one together: a change of either is a line
                    Object seen = t == BeltLog.TEST_OFF ? v : v + ", test value " + t + " given";
                    String what = belt.note(i * 2 + 1, Process.myPid(), seen, SystemClock.elapsedRealtime());
                    if (what == null) return;
                    mod.log(LOG + names[i] + " = " + seen + " (asked in " + self() + "; " + what + ")");
                } catch (Throwable x) {
                    // the stock call already went through
                }
            }
        };
    }

    /** #127 test: the value for a buckle query now. The first one in the process reads the file and starts listening */
    static int testValue() {
        if (!testStarted) testStart();
        return test;
    }

    private static synchronized void testStart() {
        if (testStarted) return;
        testStarted = true;
        Context c = ctx;
        String recv = null;
        if (c == null) {
            recv = "no app context: a change is read when the process starts again";
        } else {
            try {
                c.registerReceiver(new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context x, Intent in) {
                        testRead(false, null);
                    }
                }, new IntentFilter(TEST_ACTION));
            } catch (Throwable t) {
                recv = "receiver not registered (" + t.getClass().getSimpleName() + "): a change is read when the process starts again";
            }
        }
        testRead(true, recv);
    }

    /** Reads the test value (a tiny file: at the first buckle query and on TEST_ACTION only), a line if it changed */
    static synchronized void testRead(boolean start, String note) {
        int was = test;
        int v = BeltLog.testValue(readText(testFile));
        test = v;
        // at the start only when on (the reminder that a value left on stays over a reboot) or when a change can't reach this
        // process (no context, receiver not registered: else a value set later is silently not given, PR #157 review 1);
        // after the start, each change
        if (start ? v == BeltLog.TEST_OFF && note == null : v == was) return;
        try {
            mod.log(LOG + "test value for the rear buckles " + (start ? "at the start: " : "from the manager app: ") + BeltLog.testName(v)
                    + (start ? "" : " (was " + BeltLog.testName(was) + ")") + " (in " + self()
                    + (v == BeltLog.TEST_OFF ? "" : "; the caller side gives it for getRrLfgStBltSwSta, getRrCtrStBltSwSta, getRrRtStBltSwSta until turned off")
                    + (note == null ? "" : "; " + note) + ")");
        } catch (Throwable t) {
            // nothing more
        }
    }

    /** a small file's text, or null */
    private static String readText(String path) {
        FileInputStream in = null;
        try {
            in = new FileInputStream(path);
            byte[] b = new byte[256];
            int n = 0, k;
            while (n < b.length && (k = in.read(b, n, b.length - n)) > 0) n += k;
            return new String(b, 0, n, "UTF-8");
        } catch (Throwable t) {
            return null;
        } finally {
            if (in != null) {
                try {
                    in.close();
                } catch (Throwable t) {
                    // nothing more
                }
            }
        }
    }

    private static int index(int code) {
        int[] c = codes;
        for (int i = 0; i < c.length; i++) if (c[i] == code) return i;
        return -1;
    }

    /** The value the service wrote, without moving the reply: AIDL writes 0 (no exception), then the value */
    static Object readBack(Parcel r, int from, Class<?> ret) {
        int end = r.dataPosition();
        try {
            r.setDataPosition(from);
            if (r.readInt() != 0) return null;   // an exception or a StrictMode header: not read
            if (ret == float.class) return Float.valueOf(r.readFloat());
            if (ret == long.class) return Long.valueOf(r.readLong());
            if (ret == boolean.class) return Boolean.valueOf(r.readInt() != 0);
            if (ret == int.class || ret == byte.class || ret == short.class || ret == char.class) return Integer.valueOf(r.readInt());
            return null;
        } catch (Throwable t) {
            return null;
        } finally {
            r.setDataPosition(end);
        }
    }

    private static String self() {
        String s = self;
        if (s == null) self = s = name(Process.myPid());
        return s;
    }

    /** A process's name from /proc (read only when a line is written) */
    private static String name(int pid) {
        FileInputStream in = null;
        try {
            in = new FileInputStream("/proc/" + pid + "/cmdline");
            byte[] b = new byte[128];
            int k = in.read(b);
            int e = 0;
            while (e < k && b[e] != 0) e++;
            return e > 0 ? new String(b, 0, e, "UTF-8") : "?";
        } catch (Throwable t) {
            return "?";
        } finally {
            if (in != null) {
                try {
                    in.close();
                } catch (Throwable t) {
                    // nothing more
                }
            }
        }
    }

    /** an exception as the start line shows it: class and message (a missing map point and a missing class differ only there) */
    private static String why(Throwable t) {
        String s = t.getMessage();
        return s == null ? t.getClass().getSimpleName() : t.getClass().getSimpleName() + ": " + s;
    }

    private static String join(List<String> l) {
        StringBuilder b = new StringBuilder();
        for (String s : l) {
            if (b.length() > 0) b.append(", ");
            b.append(s);
        }
        return b.toString();
    }
}
