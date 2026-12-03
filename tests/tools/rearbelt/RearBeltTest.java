package io.github.jayparklab.nx4kor.hook;

import android.os.Binder;
import android.os.Parcel;
import android.os.Process;
import android.os.SystemClock;

import java.lang.reflect.Method;

import fakehscan.FrontOnly;
import fakehscan.ITM_HSCANService;
import hmgapi.hook.Hooks;
import hmgapi.hook.LoadedApp;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * tests/mod-test.sh (#126): RearBelt on the PC, with the TrapBar test's HMG-API and Android stubs and a fake AIDL HSCAN
 * service (tests/tools/rearbelt/fakehscan). Boots through Nx4KorHooks.zygoteInit as the zygote would and starts apps
 * through Nx4KorHooks.appLoaded, then calls the service side (Stub.onTransact) and the caller side (Stub$Proxy) the way
 * the hooked stock calls would run. On NX4 HSCAN is a shared library outside the boot class path (PR #129 review 1): the
 * fake Points gives its class only to the class loader that has it (Points.ONLY).
 */
public final class RearBeltTest {
    static int fail;
    static ModContext mod;
    /** the class loader of an app that uses the HSCAN library, and of one that doesn't */
    static final ClassLoader HCAN = new ClassLoader(RearBeltTest.class.getClassLoader()) {
    };
    static final ClassLoader OTHER = new ClassLoader(RearBeltTest.class.getClassLoader()) {
    };
    /** RearBelt.tried in the zygote: what each forked app process starts with */
    static boolean zygoteTried;

    static void check(String what, boolean ok) {
        System.out.println((ok ? "ok " : "FAIL ") + what + (ok ? "" : "\n  logs " + mod.logs));
        if (!ok) fail = 1;
    }

    /** the HSCAN service's values */
    static final class Service extends ITM_HSCANService.Stub {
        byte lfg = 1, ctr, rt, lmat = 1, rmat, drv = 1;
        /** test: the left buckle query calls the service's speed query on the same binder thread first */
        boolean nest;

        public float getCarSpeed(byte unit) { return 42.5f; }

        public byte getRrLfgStBltSwSta() {
            if (nest) {
                try {
                    serve(this, 1);
                } catch (Throwable t) {
                    throw new RuntimeException(t);
                }
            }
            return lfg;
        }

        public byte getRrCtrStBltSwSta() { return ctr; }

        public byte getRrRtStBltSwSta() { return rt; }

        public byte getRrLftSBRMATSwSta() { return lmat; }

        public byte getRrRhtSBRMATSwSta() { return rmat; }

        public byte getDrvStBltSwSta() { return drv; }
    }

    static Method onTransact;

    /** a binder call reaching the service: the hooked onTransact */
    static Parcel serve(Service s, int code) throws Throwable {
        Parcel reply = new Parcel();
        Hooks.call(s, onTransact, Integer.valueOf(code), null, reply, Integer.valueOf(0));
        return reply;
    }

    static String last() {
        return mod.logs.isEmpty() ? "" : mod.logs.get(mod.logs.size() - 1);
    }

    /** a new zygote: HSCAN's class (null: not in the map) seen only by the class loader `loader` (null: the boot class path) */
    static void boot(Class<?> hscan, ClassLoader loader) {
        Hooks.HOOKED.clear();
        Points.CLASSES.clear();
        Points.ONLY.clear();
        if (hscan != null) {
            Points.CLASSES.put(RearBelt.POINT, hscan);
            Points.ONLY.put(RearBelt.POINT, loader);
        }
        RearBelt.tried = false;
        RearBelt.self = null;
        mod = new ModContext();
        new Nx4KorHooks().zygoteInit(mod);
        zygoteTried = RearBelt.tried;
    }

    /** an app process forked from that zygote starts */
    static void app(String pkg, ClassLoader cl) {
        RearBelt.tried = zygoteTried;
        RearBelt.self = null;
        new Nx4KorHooks().appLoaded(mod, new LoadedApp(pkg, cl, null));
    }

    static final String RANGE = "getRrCtrStBltSwSta:byte, getRrLfgStBltSwSta:byte, getRrLftSBRMATSwSta:byte, getRrRhtSBRMATSwSta:byte, getRrRtStBltSwSta:byte";

    public static void main(String[] args) throws Throwable {
        onTransact = ITM_HSCANService.Stub.class.getDeclaredMethod("onTransact", int.class, Parcel.class, Parcel.class, int.class);

        boot(null, null);
        app("com.example.telematics", HCAN);
        check("no HSCAN point in the map: the zygote's one line says so, no app looks it up with success, no hook (" + last() + ")",
                mod.logs.size() == 1 && last().equals(RearBelt.LOG + "ITM_HSCANService not found with the boot class loader (IllegalArgumentException: no hook point "
                        + "framework.hscan_service in this car's map): looking it up in each app's class loader") && Hooks.HOOKED.isEmpty());

        boot(ITM_HSCANService.class, HCAN);
        check("NX4: HSCAN only in the apps that use its library, not on the boot class path: the zygote leaves one line with the reason, no hook",
                mod.logs.size() == 1 && last().equals(RearBelt.LOG + "ITM_HSCANService not found with the boot class loader (IllegalArgumentException: class not found: "
                        + "fakehscan.ITM_HSCANService): looking it up in each app's class loader") && Hooks.HOOKED.isEmpty());
        app("com.example.music", OTHER);
        check("an app without the HSCAN library: no line, no hook", mod.logs.size() == 1 && Hooks.HOOKED.isEmpty());
        app("com.example.telematics", HCAN);
        check("an app with it: hooks onTransact and the 5 rear queries of its proxy (not speed, not the front buckle), one line naming the process",
                mod.logs.size() == 2 && last().equals(RearBelt.LOG + "logging queries of " + RANGE
                        + " (in com.example.telematics; service side 5/5, caller side 5/5; other belt-like: getDrvStBltSwSta)")
                        && Hooks.HOOKED.size() == 6 && Hooks.hooked("onTransact") != null && Hooks.hooked("getCarSpeed") == null
                        && Hooks.hooked("getDrvStBltSwSta") == null && Hooks.hooked("getRrRhtSBRMATSwSta") != null);
        new Nx4KorHooks().appLoaded(mod, new LoadedApp("com.example.telematics", HCAN, null));
        check("appLoaded again in the same process (a live start): no second hook, no line", mod.logs.size() == 2 && Hooks.HOOKED.size() == 6);

        boot(FrontOnly.class, HCAN);
        app("com.example.telematics", HCAN);
        check("a firmware without rear buckle or mat queries: one line in the app with the belt-like names it has, no hook",
                mod.logs.size() == 2 && last().equals(RearBelt.LOG + "no rear belt or SBR query in ITM_HSCANService (in com.example.telematics; 2 methods; "
                        + "other belt-like: getDrvStBltSwSta)") && Hooks.HOOKED.isEmpty());

        boot(ITM_HSCANService.class, null);
        check("a firmware with HSCAN on the boot class path: the zygote hooks it once for every app",
                mod.logs.size() == 1 && last().startsWith(RearBelt.LOG + "logging queries of " + RANGE + " (in zygote; service side 5/5, caller side 5/5;")
                        && Hooks.HOOKED.size() == 6);
        app("com.example.telematics", HCAN);
        check("  and an app forked from it doesn't look again: no second line", mod.logs.size() == 1 && Hooks.HOOKED.size() == 6);

        boot(ITM_HSCANService.class, HCAN);
        app("com.example.telematics", HCAN);
        Service s = new Service();
        Binder.callingPid = 1234;
        Binder.callingUid = 1000;
        Process.pid = 700;
        int n = mod.logs.size();
        Parcel r = serve(s, 2);
        String l = last();
        check("service side, left buckle asked by pid 1234: a line with the value, the serving process, the caller's pid and uid (" + l + ")",
                mod.logs.size() == n + 1 && l.startsWith(RearBelt.LOG + "getRrLfgStBltSwSta = 1 (served in com.example.telematics to pid 1234 ")
                        && l.endsWith(" uid 1000; first query)"));
        boolean same = r.dataPosition() == 8 && r.dataSize() == 8;
        r.setDataPosition(0);
        check("the reply is as the service wrote it: position at its end, 0 then the value (read only)",
                same && r.readInt() == 0 && r.readInt() == 1);

        n = mod.logs.size();
        Parcel sp = serve(s, 1);
        serve(s, 7);
        check("speed and the front buckle on the service side: no line, the reply untouched", mod.logs.size() == n && sp.dataPosition() == 8);

        SystemClock.now += 1000;
        serve(s, 2);
        check("the same value again within a minute: no line", mod.logs.size() == n);
        s.lfg = 0;
        SystemClock.now += 1000;
        serve(s, 2);
        check("the buckle changes: a line with the old value (" + last() + ")",
                mod.logs.size() == n + 1 && last().startsWith(RearBelt.LOG + "getRrLfgStBltSwSta = 0 (") && last().endsWith("; changed from 1, 2 queries since the last line)"));

        Binder.callingPid = 2222;
        serve(s, 2);
        check("another caller: its own first line", last().contains(" to pid 2222 ") && last().endsWith("; first query)"));

        s.nest = true;
        s.lfg = 1;
        n = mod.logs.size();
        Parcel nr = serve(s, 2);
        s.nest = false;
        check("a speed query nested on the same binder thread inside a rear query: the rear query's own line and value, the reply as written ("
                        + last() + ", PR #129 review 5)",
                mod.logs.size() == n + 1 && last().startsWith(RearBelt.LOG + "getRrLfgStBltSwSta = 1 (") && last().endsWith("; changed from 0, 1 queries since the last line)")
                        && nr.dataPosition() == 8);

        s.throwing = true;
        Parcel ex = serve(s, 4);
        s.throwing = false;
        check("the service answered with an exception header: the value is null (not read), the reply's position put back",
                last().startsWith(RearBelt.LOG + "getRrRtStBltSwSta = null (") && ex.dataPosition() == 8);

        ITM_HSCANService proxy = s.proxy();
        Method pm = proxy.getClass().getDeclaredMethod("getRrRtStBltSwSta");
        pm.setAccessible(true);
        n = mod.logs.size();
        Object v = Hooks.call(proxy, pm);
        check("caller side, right buckle: the stock result as it is, a line with the value as a number (" + last() + ")",
                Byte.valueOf((byte) 0).equals(v) && mod.logs.size() == n + 1 && last().startsWith(RearBelt.LOG + "getRrRtStBltSwSta = 0 (asked in ")
                        && last().endsWith("; first query)"));

        n = mod.logs.size();
        for (int k = 0; k < 600; k++) {
            SystemClock.now += 100;
            Hooks.call(proxy, pm);
        }
        check("polled every 100 ms with the same value: one line a minute with the count (" + last() + ")",
                mod.logs.size() == n + 1 && last().endsWith("; same, 600 queries in 60 s)"));

        mod.on = false;
        n = mod.logs.size();
        s.rt = 1;
        serve(s, 4);
        Object off = Hooks.call(proxy, pm);
        check("the mod turned off in the HMG-API app: no line, the stock result as it is", mod.logs.size() == n && Byte.valueOf((byte) 1).equals(off));

        System.out.println(fail == 0 ? "ok" : "FAIL");
        System.exit(fail);
    }
}
