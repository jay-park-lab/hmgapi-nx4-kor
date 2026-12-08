package io.github.jayparklab.nx4kor.hook;

import android.os.Binder;
import android.os.Parcel;
import android.os.Process;
import android.os.SystemClock;

import java.io.File;
import java.io.FileOutputStream;
import java.lang.reflect.Method;

import android.content.Context;
import android.content.Intent;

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
        RearBelt.test = BeltLog.TEST_OFF;
        RearBelt.testStarted = false;
        RearBelt.ctx = null;
        mod = new ModContext();
        new Nx4KorHooks().zygoteInit(mod);
        zygoteTried = RearBelt.tried;
    }

    /** an app process forked from that zygote starts */
    static void app(String pkg, ClassLoader cl) {
        app(pkg, cl, null);
    }

    static void app(String pkg, ClassLoader cl, Context c) {
        RearBelt.tried = zygoteTried;
        RearBelt.self = null;
        new Nx4KorHooks().appLoaded(mod, new LoadedApp(pkg, cl, c));
    }

    /** #127: the test value file root writes (null: none) */
    static File testFile;

    static void testFile(String text) throws Exception {
        if (text == null) {
            testFile.delete();
            return;
        }
        FileOutputStream o = new FileOutputStream(testFile);
        o.write(text.getBytes("UTF-8"));
        o.close();
    }

    /** a caller side query, as the stock caller makes it */
    static Object ask(ITM_HSCANService proxy, String name) throws Throwable {
        Method m = proxy.getClass().getDeclaredMethod(name);
        m.setAccessible(true);
        return Hooks.call(proxy, m);
    }

    static boolean logged(String s) {
        for (String l : mod.logs) if (l.contains(s)) return true;
        return false;
    }

    static final String RANGE = "getRrCtrStBltSwSta:byte, getRrLfgStBltSwSta:byte, getRrLftSBRMATSwSta:byte, getRrRhtSBRMATSwSta:byte, getRrRtStBltSwSta:byte";

    public static void main(String[] args) throws Throwable {
        onTransact = ITM_HSCANService.Stub.class.getDeclaredMethod("onTransact", int.class, Parcel.class, Parcel.class, int.class);
        testFile = File.createTempFile("nx4kor-belt", ".txt");
        testFile.delete();
        testFile.deleteOnExit();
        RearBelt.testFile = testFile.getPath();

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
        // this app has no context, so the first buckle query also logs that a #127 test value set later can't reach it
        check("caller side, right buckle: the stock result as it is, a line with the value as a number, after the start line of "
                        + "the test value with no app context (" + mod.logs.subList(n, mod.logs.size()) + ")",
                Byte.valueOf((byte) 0).equals(v) && mod.logs.size() == n + 2
                        && mod.logs.get(n).equals(RearBelt.LOG + "test value for the rear buckles at the start: off (stock values) "
                                + "(in com.example.telematics; no app context: a change is read when the process starts again)")
                        && last().startsWith(RearBelt.LOG + "getRrRtStBltSwSta = 0 (asked in ") && last().endsWith("; first query)"));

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
        mod.on = true;

        // #127 test (2026-12-08): the manager app's test value for the three rear buckles, on the caller side
        boot(ITM_HSCANService.class, HCAN);
        Context c = new Context();
        Process.pid = 801;
        app("com.example.telematics", HCAN, c);
        Service t = new Service();
        t.lfg = 0;
        t.ctr = 0;
        t.rt = 0;
        t.lmat = 0;
        ITM_HSCANService tp = t.proxy();
        n = mod.logs.size();
        Object none = ask(tp, "getRrRtStBltSwSta");
        check("no test file: the stock result, no test line, listening for a change (" + last() + ")",
                Byte.valueOf((byte) 0).equals(none) && mod.logs.size() == n + 1 && !logged("test value") && c.receivers.size() == 1
                        && c.filters.get(0).actions.contains(RearBelt.TEST_ACTION));

        boot(ITM_HSCANService.class, HCAN);
        c = new Context();
        Process.pid = 802;
        app("com.example.telematics", HCAN, c);
        testFile("belt=1\nid=77\n");
        n = mod.logs.size();
        Object rt = ask(tp, "getRrRtStBltSwSta");
        check("test value latched (1) left from before (a reboot): the right buckle gives 1 as a byte, a start line and the query line with both values ("
                        + mod.logs.subList(n, mod.logs.size()) + ")",
                Byte.valueOf((byte) 1).equals(rt) && mod.logs.size() == n + 2
                        && mod.logs.get(n).equals(RearBelt.LOG + "test value for the rear buckles at the start: 1 (latched) (in com.example.telematics; the caller side gives it "
                                + "for getRrLfgStBltSwSta, getRrCtrStBltSwSta, getRrRtStBltSwSta until turned off)")
                        && last().startsWith(RearBelt.LOG + "getRrRtStBltSwSta = 0, test value 1 given (asked in ") && last().endsWith("; first query)"));
        check("  the left and centre buckles too",
                Byte.valueOf((byte) 1).equals(ask(tp, "getRrLfgStBltSwSta")) && Byte.valueOf((byte) 1).equals(ask(tp, "getRrCtrStBltSwSta")));
        check("  not the mats (the stock value)", Byte.valueOf((byte) 0).equals(ask(tp, "getRrLftSBRMATSwSta")));
        Parcel sr = serve(t, 4);
        sr.setDataPosition(4);
        check("  not the service side: the reply as the service wrote it", sr.readInt() == 0);

        testFile("belt=0\nid=78\n");
        check("the file changed without the broadcast: not read again on a query (still 1)", Byte.valueOf((byte) 1).equals(ask(tp, "getRrRtStBltSwSta")));
        n = mod.logs.size();
        int got = c.deliver(new Intent(RearBelt.TEST_ACTION));
        check("the broadcast: read again, a line with the old and new value (" + last() + ")",
                got == 1 && mod.logs.size() == n + 1 && last().equals(RearBelt.LOG + "test value for the rear buckles from the manager app: 0 (unlatched) (was 1 (latched)) "
                        + "(in com.example.telematics; the caller side gives it for getRrLfgStBltSwSta, getRrCtrStBltSwSta, getRrRtStBltSwSta until turned off)"));
        t.rt = 1;
        SystemClock.now += 1000;
        n = mod.logs.size();
        Object un = ask(tp, "getRrRtStBltSwSta");
        check("  unlatched (0) given while the stock says 1, and the query line shows both (" + last() + ")",
                Byte.valueOf((byte) 0).equals(un) && mod.logs.size() == n + 1 && last().startsWith(RearBelt.LOG + "getRrRtStBltSwSta = 1, test value 0 given ("));
        n = mod.logs.size();
        c.deliver(new Intent(RearBelt.TEST_ACTION));
        check("  the broadcast again with the same file (anyone may send it): no line", mod.logs.size() == n);

        mod.on = false;
        check("the mod turned off in the HMG-API app: the stock result even with a test value", Byte.valueOf((byte) 1).equals(ask(tp, "getRrRtStBltSwSta")));
        mod.on = true;

        testFile("belt=off\nid=79\n");
        n = mod.logs.size();
        c.deliver(new Intent(RearBelt.TEST_ACTION));
        Object back = ask(tp, "getRrRtStBltSwSta");
        check("turned off in the manager app: a line, then the stock result (" + mod.logs.subList(n, mod.logs.size()) + ")",
                Byte.valueOf((byte) 1).equals(back) && mod.logs.get(n).equals(RearBelt.LOG + "test value for the rear buckles from the manager app: off (stock values) "
                        + "(was 0 (unlatched)) (in com.example.telematics)"));

        boot(ITM_HSCANService.class, HCAN);
        c = new Context();
        c.failRegister = true;
        Process.pid = 803;
        app("com.example.telematics", HCAN, c);
        testFile("belt=1\nid=80\n");
        n = mod.logs.size();
        Object nr2 = ask(tp, "getRrRtStBltSwSta");
        check("the receiver can't be registered: the value read at the start still given, the start line says a change needs a restart ("
                        + mod.logs.get(n) + ")",
                Byte.valueOf((byte) 1).equals(nr2) && mod.logs.get(n).endsWith("; receiver not registered (SecurityException): a change is read when the process starts again)"));

        // off at the start and the receiver can't be registered: a value set later never reaches this process, so the start
        // line says so even though the value is off (PR #157 review 1)
        boot(ITM_HSCANService.class, HCAN);
        c = new Context();
        c.failRegister = true;
        Process.pid = 804;
        app("com.example.telematics", HCAN, c);
        testFile(null);
        n = mod.logs.size();
        Object nr3 = ask(tp, "getRrRtStBltSwSta");
        check("off at the start and the receiver can't be registered: the stock value, and a start line says a change needs a restart ("
                        + mod.logs.subList(n, mod.logs.size()) + ")",
                Byte.valueOf((byte) 1).equals(nr3) && mod.logs.size() > n && mod.logs.get(n).equals(RearBelt.LOG
                        + "test value for the rear buckles at the start: off (stock values) (in com.example.telematics; receiver not registered "
                        + "(SecurityException): a change is read when the process starts again)"));
        testFile(null);

        System.out.println(fail == 0 ? "ok" : "FAIL");
        System.exit(fail);
    }
}
