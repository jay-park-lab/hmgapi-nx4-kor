package io.github.jayparklab.nx4kor.hook;

import android.os.Binder;
import android.os.Parcel;
import android.os.Process;
import android.os.SystemClock;

import java.lang.reflect.Method;

import fakehscan.FrontOnly;
import fakehscan.ITM_HSCANService;
import hmgapi.hook.Hooks;
import hmgapi.hook.ModContext;
import hmgapi.hook.Points;

/**
 * tests/mod-test.sh (#126): RearBelt on the PC, with the TrapBar test's HMG-API and Android stubs and a fake AIDL HSCAN
 * service (tests/tools/rearbelt/fakehscan). Boots through Nx4KorHooks.zygoteInit as the zygote would, then calls the
 * service side (Stub.onTransact) and the caller side (Stub$Proxy) the way the hooked stock calls would run.
 */
public final class RearBeltTest {
    static int fail;
    static ModContext mod;

    static void check(String what, boolean ok) {
        System.out.println((ok ? "ok " : "FAIL ") + what + (ok ? "" : "\n  logs " + mod.logs));
        if (!ok) fail = 1;
    }

    /** the HSCAN service's values */
    static final class Service extends ITM_HSCANService.Stub {
        byte lfg = 1, ctr, rt, lmat = 1, rmat, drv = 1;

        public float getCarSpeed(byte unit) { return 42.5f; }

        public byte getRrLfgStBltSwSta() { return lfg; }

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

    static void boot(Class<?> hscan) {
        Hooks.HOOKED.clear();
        Points.CLASSES.clear();
        if (hscan != null) Points.CLASSES.put("framework.hscan_service", hscan);
        mod = new ModContext();
        new Nx4KorHooks().zygoteInit(mod);
    }

    public static void main(String[] args) throws Throwable {
        onTransact = ITM_HSCANService.Stub.class.getDeclaredMethod("onTransact", int.class, Parcel.class, Parcel.class, int.class);

        boot(null);
        check("no HSCAN in the map: one line, no hook",
                mod.logs.size() == 1 && last().equals(RearBelt.LOG + "no ITM_HSCANService (IllegalArgumentException)") && Hooks.HOOKED.isEmpty());

        boot(FrontOnly.class);
        check("a firmware without rear buckle or mat queries: one line with the belt-like names it has, no hook",
                mod.logs.size() == 1 && last().equals(RearBelt.LOG + "no rear belt or SBR query in ITM_HSCANService (2 methods; other belt-like: getDrvStBltSwSta)")
                        && Hooks.HOOKED.isEmpty());

        boot(ITM_HSCANService.class);
        check("the zygote: hooks onTransact and the 5 rear queries of the proxy (not speed, not the front buckle), one line saying so",
                mod.logs.size() == 1 && last().equals(RearBelt.LOG + "logging queries of getRrCtrStBltSwSta:byte, getRrLfgStBltSwSta:byte, getRrLftSBRMATSwSta:byte, "
                        + "getRrRhtSBRMATSwSta:byte, getRrRtStBltSwSta:byte (service side 5/5, caller side 5/5; other belt-like: getDrvStBltSwSta)")
                        && Hooks.HOOKED.size() == 6 && Hooks.hooked("onTransact") != null && Hooks.hooked("getCarSpeed") == null
                        && Hooks.hooked("getDrvStBltSwSta") == null && Hooks.hooked("getRrRhtSBRMATSwSta") != null);

        Service s = new Service();
        Binder.callingPid = 1234;
        Binder.callingUid = 1000;
        Process.pid = 700;
        int n = mod.logs.size();
        Parcel r = serve(s, 2);
        String l = last();
        check("service side, left buckle asked by pid 1234: a line with the value, the caller's pid and uid (" + l + ")",
                mod.logs.size() == n + 1 && l.startsWith(RearBelt.LOG + "getRrLfgStBltSwSta = 1 (served in ") && l.contains(" to pid 1234 ")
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
