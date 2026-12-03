package io.github.jayparklab.nx4kor.hook;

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
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * #126 (2026-12-03, owner's request): logs each query of a rear seat belt buckle or rear SBR mat through the stock
 * ITM_HSCANService, to see on the car whether anything on NX4 asks for them, who and when (to line up with when the rear
 * belt warning sounded). Read only: the hooks never change an argument or a result (tests/mod-test.sh checks the source for that).
 *   - service side: ITM_HSCANService$Stub.onTransact, only for those methods' transaction codes, in whichever process
 *     serves HSCAN. The caller is Binder's calling pid and uid (native callers too); the value is read back from the
 *     reply and the reply's position put back.
 *   - caller side: ITM_HSCANService$Stub$Proxy.<method> in every process the zygote forks (Java callers).
 * Hooked once in the zygote (Nx4KorHooks.zygoteInit). Which methods: BeltLog.rear (the NX4 map has none of them, so by
 * name). When a line: BeltLog.note (first query, each change, otherwise one a minute; 200 lines a process). A firmware
 * without them leaves one line with the belt-like names it has. Lines go to the HMG-API log (hmgapi-log.log in diag).
 */
final class RearBelt {
    static final String LOG = "rear belt (NX4 KOR, #126): ";

    private static ModContext mod;
    /** the hooked methods, by name; codes[i] is names[i]'s transaction code (-1: not found) */
    private static String[] names;
    private static Class<?>[] rets;
    private static int[] codes;
    /** set in the zygote while empty: each forked process gets its own (RearBelt never logs a query in the zygote) */
    private static final BeltLog belt = new BeltLog();
    /** onTransact before → after on one thread: {method index or -1, reply position} */
    private static final ThreadLocal<int[]> pending = new ThreadLocal<int[]>();
    private static String self;

    private RearBelt() {
    }

    static void install(ModContext m) {
        mod = m;
        Class<?> itf;
        try {
            itf = Points.cls(null, "framework.hscan_service");
        } catch (Throwable t) {
            m.log(LOG + "no ITM_HSCANService (" + t.getClass().getSimpleName() + ")");
            return;
        }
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
            m.log(LOG + "no rear belt or SBR query in ITM_HSCANService (" + all.length + " methods; other belt-like: " + others + ")");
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
                    a[p.length] = clientHook(i);
                    Hooks.findAndHookMethod(proxy, nm[i], a);
                    client++;
                } catch (Throwable t) {
                    clientWhy = " (" + t.getClass().getSimpleName() + ")";
                }
            }
        } catch (Throwable t) {
            clientWhy = " (" + t.getClass().getSimpleName() + ")";
        }
        m.log(LOG + "logging queries of " + join(listed) + " (service side " + server + ", caller side " + client + "/" + n
                + clientWhy + "; other belt-like: " + others + ")");
    }

    private static MethodHook serverHook() {
        return new MethodHook() {
            @Override
            protected void beforeHookedMethod(Param p) {
                int i = index(((Integer) p.args[0]).intValue());
                if (i < 0) return;   // any other HSCAN query: nothing more
                int[] s = pending.get();
                if (s == null) {
                    s = new int[2];
                    pending.set(s);
                }
                Parcel reply = (Parcel) p.args[2];
                s[0] = i;
                s[1] = reply == null ? -1 : reply.dataPosition();
            }

            @Override
            protected void afterHookedMethod(Param p) {
                int[] s = pending.get();
                if (s == null || s[0] < 0) return;
                int i = s[0];
                s[0] = -1;
                if (!mod.enabled() || p.hasThrowable()) return;
                try {
                    Object v = s[1] < 0 ? null : readBack((Parcel) p.args[2], s[1], rets[i]);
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

    private static MethodHook clientHook(final int i) {
        return new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                if (!mod.enabled() || p.hasThrowable()) return;
                try {
                    Object v = p.getResult();
                    if (v instanceof Byte) v = Integer.valueOf(((Byte) v).intValue());
                    String what = belt.note(i * 2 + 1, Process.myPid(), v, SystemClock.elapsedRealtime());
                    if (what == null) return;
                    mod.log(LOG + names[i] + " = " + v + " (asked in " + self() + "; " + what + ")");
                } catch (Throwable t) {
                    // the stock call already went through
                }
            }
        };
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

    private static String join(List<String> l) {
        StringBuilder b = new StringBuilder();
        for (String s : l) {
            if (b.length() > 0) b.append(", ");
            b.append(s);
        }
        return b.toString();
    }
}
