package io.github.jayparklab.nx4kor.hook;

import java.io.File;
import java.io.FileOutputStream;
import java.io.FileWriter;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;

/**
 * Iap2Lanes (#90) on the TrapBar test stubs. The patch itself runs on a fake memory laid out as the car's library is (a code
 * segment at file offset 0, the data segment mapped 0x1000 past its file offset), with the stock bytes at the six places
 * (the bytes only, written here: no part of the car's library). Installing goes through the entry class and the settings;
 * the mappings come from a file of the test's (Iap2Lanes.mapsFile), the library's md5 from the stub ModContext, and for the
 * whole way the library's ELF header from a file of the test's (Iap2Lanes.libFile) and the memory is the fake one
 * (Iap2Lanes.memory).
 */
public final class Iap2LanesTest {
    private static int fails;

    private static void is(boolean ok, String what) {
        System.out.println((ok ? "ok " : "FAIL ") + what);
        if (!ok) fails++;
    }

    static final long BASE = 0x40100000L;
    static final String LIB = Iap2Lanes.LIB;

    /** the car's two PT_LOAD segments */
    static List<Iap2Lanes.Load> carLoads() {
        return Arrays.asList(new Iap2Lanes.Load(0, 0x2e334, 0, false), new Iap2Lanes.Load(0x2ecb8, 0x534c, 0x2fcb8, true));
    }

    static List<String> carMaps(String codePerms, String dataPerms) {
        return Arrays.asList(
                "40000000-40010000 r-xp 00000000 b3:02 7          /system/lib/libother.so",
                "40100000-4012f000 " + codePerms + " 00000000 b3:02 1234       " + LIB,
                "4012f000-40135000 " + dataPerms + " 0002e000 b3:02 1234       " + LIB,
                "40135000-40136000 rw-p 00000000 00:00 0",
                "junk line");
    }

    /** memory from BASE: the library's stock bytes at the six places (addresses: data 0x1000 past the file offset) */
    static final class FakeAccess implements Iap2Lanes.Access {
        final byte[] mem = new byte[0x36000];
        final List<String> writes = new ArrayList<String>();
        /** the write (counted from 1) that fails, 0 none */
        int failAt;
        /** writes report success but change nothing */
        boolean deaf;

        FakeAccess() {
            put(0x23690, 0x78, 0x44, 0x02, 0x90);   // add r0, pc; str r0, [sp, #8]
            put(0x31c80, 0x02, 0x52, 0x00, 0x00);   // the lane row: 0x5202
            put(0x34b7c, 0x05, 0, 0, 0);
            put(0x34b94, 0x05, 0, 0, 0);
            put(0x34bac, 0x0d, 0, 0, 0);
            put(0x34bc4, 0x0a, 0, 0, 0);
        }

        void put(int at, int... b) {
            for (int i = 0; i < b.length; i++) mem[at + i] = (byte) b[i];
        }

        String hex(int at, int n) {
            StringBuilder s = new StringBuilder();
            for (int i = 0; i < n; i++) s.append(String.format("%02x", mem[at + i] & 0xff));
            return s.toString();
        }

        @Override
        public byte[] peek(long addr, int len) {
            return Arrays.copyOfRange(mem, (int) (addr - BASE), (int) (addr - BASE) + len);
        }

        private boolean poke(String kind, long addr, byte[] data) {
            if (failAt > 0 && writes.size() + 1 == failAt) return false;
            writes.add(kind + " 0x" + Long.toHexString(addr - BASE));
            if (!deaf) System.arraycopy(data, 0, mem, (int) (addr - BASE), data.length);
            return true;
        }

        @Override
        public boolean pokeCode(long addr, byte[] data) {
            return poke("code", addr, data);
        }

        @Override
        public boolean pokeData(long addr, byte[] data) {
            return poke("data", addr, data);
        }
    }

    static String patch(FakeAccess access, String codePerms, String dataPerms) {
        List<Iap2Lanes.Mapping> maps = Iap2Lanes.maps(carMaps(codePerms, dataPerms), LIB);
        return Iap2Lanes.patch(new Iap2Lanes.Mem(Iap2Lanes.base(maps), carLoads(), maps, access));
    }

    /** a 32-bit little-endian ELF header with these program headers ({type, offset, vaddr, filesz, flags}) */
    static byte[] elf(int machine, long[]... ph) {
        byte[] b = new byte[52 + 32 * ph.length];
        b[0] = 0x7f;
        b[1] = 'E';
        b[2] = 'L';
        b[3] = 'F';
        b[4] = 1;
        b[5] = 1;
        b[6] = 1;
        le(b, 18, machine, 2);
        le(b, 28, 52, 4);
        le(b, 42, 32, 2);
        le(b, 44, ph.length, 2);
        for (int i = 0; i < ph.length; i++) {
            int p = 52 + 32 * i;
            le(b, p, ph[i][0], 4);
            le(b, p + 4, ph[i][1], 4);
            le(b, p + 8, ph[i][2], 4);
            le(b, p + 12, ph[i][2], 4);
            le(b, p + 16, ph[i][3], 4);
            le(b, p + 20, ph[i][3], 4);
            le(b, p + 24, ph[i][4], 4);
        }
        return b;
    }

    static void le(byte[] b, int p, long v, int n) {
        for (int i = 0; i < n; i++) b[p + i] = (byte) (v >> (8 * i));
    }

    static void reset() {
        Iap2Lanes.installed = false;
        Iap2Lanes.done = false;
    }

    static int ours(ModContext m) {
        return m.count(Iap2Lanes.LOG);
    }

    static String last(ModContext m) {
        for (int i = m.logs.size() - 1; i >= 0; i--) {
            String l = m.logs.get(i);
            int k = l.indexOf(Iap2Lanes.LOG);
            if (k >= 0) return l.substring(k + Iap2Lanes.LOG.length());
        }
        return "";
    }

    static void maps(File f, List<String> lines) throws Exception {
        FileWriter w = new FileWriter(f);
        for (String l : lines) w.write(l + "\n");
        w.close();
    }

    public static void main(String[] args) throws Throwable {
        ClassLoader cl = Iap2LanesTest.class.getClassLoader();
        File mf = File.createTempFile("nx4kor-maps", ".txt");
        mf.deleteOnExit();
        Iap2Lanes.mapsFile = mf.getPath();
        maps(mf, Arrays.asList("40000000-40010000 r-xp 00000000 b3:02 7 /system/lib/libother.so"));

        // other apps: nothing of this
        ModContext other = new ModContext();
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.daudio.app.dipo", cl, null));
        new Nx4KorHooks().appLoaded(other, new LoadedApp("com.mnsoft.navi", cl, null));
        is(!Iap2Lanes.installed && !other.points.containsKey(Iap2Lanes.LOAD) && ours(other) == 0, "DiPO and the car navigation: no load hooks, no line");

        // the iAP2 server through the entry class, both settings on (default): the two load hooks (observe), once; not loaded yet: no line
        ModContext m = new ModContext();
        new Nx4KorHooks().appLoaded(m, new LoadedApp("com.tcc.iap2server", cl, null));
        new Nx4KorHooks().appLoaded(m, new LoadedApp("com.tcc.iap2server", cl, null));
        is(m.points.containsKey(Iap2Lanes.LOAD) && m.points.containsKey(Iap2Lanes.LOAD_LIBRARY) && m.points.containsKey(Iap2Handover.CONNECT)
                && ours(m) == 0 && !Iap2Lanes.done, "com.tcc.iap2server: runtime load and load_library hooked beside Iap2Handover; the library not loaded yet: nothing");

        // a load that throws: not tried; a load that brings another library: nothing
        MethodHook.Param thrown = new MethodHook.Param(null, null, new Object[] { "x" });
        thrown.setThrowable(new UnsatisfiedLinkError("x"));
        m.points.get(Iap2Lanes.LOAD_LIBRARY).after(thrown);
        m.points.get(Iap2Lanes.LOAD).after(new MethodHook.Param(null, null, new Object[] { "y" }));
        is(ours(m) == 0 && !Iap2Lanes.done, "a load that threw, a load of another library: nothing");

        // the library comes in, not this car's file: one line, nothing more after later loads
        maps(mf, carMaps("r-xp", "rw-p"));
        ModContext.md5Value = "0123456789abcdef0123456789abcdef";
        m.points.get(Iap2Lanes.LOAD).after(new MethodHook.Param(null, null, new Object[] { LIB }));
        m.points.get(Iap2Lanes.LOAD_LIBRARY).after(new MethodHook.Param(null, null, new Object[] { "z" }));
        is(ours(m) == 1 && Iap2Lanes.done && last(m).equals("not this car's library (md5 0123456789abcdef0123456789abcdef): this mod writes nothing"),
                "the library loaded, another md5: one line, nothing written, not tried again");

        // already loaded when the hooks go on: tried at once. The mod off in the HMG-API app: one line, nothing written
        reset();
        ModContext off = new ModContext();
        off.on = false;
        ModContext.md5Value = Iap2Lanes.LIB_MD5;
        Iap2Lanes.install(off, new LoadedApp("com.tcc.iap2server", cl, null));
        is(ours(off) == 1 && last(off).startsWith("turned off in the HMG-API app") && Iap2Lanes.done, "loaded already, the mod off in the HMG-API app: one line, nothing written");

        // this car's md5, but the library file can't be read here (the PC): one error line, never thrown
        reset();
        ModContext pc = new ModContext();
        Iap2Lanes.install(pc, new LoadedApp("com.tcc.iap2server", cl, null));
        is(pc.count("ERROR " + Iap2Lanes.LOG + "the lane message (0x5204) isn't let through") == 1 && Iap2Lanes.done,
                "a failure on the way (no library file): one error line, not thrown, not tried again");
        reset();
        ModContext nomaps = new ModContext();
        Iap2Lanes.mapsFile = mf.getPath() + ".none";
        Iap2Lanes.install(nomaps, new LoadedApp("com.tcc.iap2server", cl, null));
        Iap2Lanes.tryNow();
        is(nomaps.count("ERROR " + Iap2Lanes.LOG) == 1, "no mappings file: one error line, not thrown");
        Iap2Lanes.mapsFile = mf.getPath();

        // the whole way, from the entry class to the line (PR #143 review 4): this car's md5 (the stub), a library file of
        // the test's (an ELF header with the car's two PT_LOAD segments, no other byte), the fake memory
        reset();
        File lib = File.createTempFile("nx4kor-lib", ".so");
        lib.deleteOnExit();
        FileOutputStream lo = new FileOutputStream(lib);
        lo.write(elf(40, new long[] { 1, 0, 0, 0x2e334, 5 }, new long[] { 1, 0x2ecb8, 0x2fcb8, 0x534c, 6 }));
        lo.close();
        maps(mf, carMaps("r-xp", "rw-p"));
        ModContext.md5Value = Iap2Lanes.LIB_MD5;
        Iap2Lanes.libFile = lib.getPath();
        FakeAccess whole = new FakeAccess();
        Iap2Lanes.memory = whole;
        ModContext e2e = new ModContext();
        new Nx4KorHooks().appLoaded(e2e, new LoadedApp("com.tcc.iap2server", cl, null));
        is(ours(e2e) == 1 && last(e2e).equals("the lane message (0x5204) is let through to DiPO (6 places written in memory)")
                && whole.writes.size() == 6 && whole.hex(0x31c80, 4).equals("04520000") && Iap2Lanes.done,
                "the whole way (entry class, settings, md5, ELF header, mappings, memory): let through, 6 places written (" + last(e2e) + ")");
        Iap2Lanes.libFile = Iap2Lanes.LIB;
        Iap2Lanes.memory = null;

        // settings: kor_tbt off, or kor_tbt_lanes off: no hooks, one line naming it
        reset();
        ModContext tbtOff = new ModContext();
        tbtOff.settings.put("kor_tbt", Boolean.FALSE);
        Iap2Lanes.install(tbtOff, new LoadedApp("com.tcc.iap2server", cl, null));
        is(tbtOff.points.isEmpty() && ours(tbtOff) == 1 && last(tbtOff).startsWith("off (setting kor_tbt)"), "kor_tbt off: no hooks, one line");
        reset();
        ModContext lanesOff = new ModContext();
        lanesOff.settings.put(Iap2Lanes.SETTING, Boolean.FALSE);
        Iap2Lanes.install(lanesOff, new LoadedApp("com.tcc.iap2server", cl, null));
        is(lanesOff.points.isEmpty() && ours(lanesOff) == 1 && last(lanesOff).startsWith("off (setting kor_tbt_lanes)"), "kor_tbt_lanes off: no hooks, one line");

        // the mappings and the ELF segments
        List<Iap2Lanes.Mapping> ms = Iap2Lanes.maps(carMaps("r-xp", "rw-p"), LIB);
        is(ms.size() == 2 && Iap2Lanes.base(ms) == BASE && ms.get(1).off == 0x2e000 && "rw-p".equals(ms.get(1).perms),
                "maps: only the library's lines (others, anonymous and junk skipped), base = its code mapping at offset 0");
        is(Iap2Lanes.base(Iap2Lanes.maps(Arrays.asList("4012f000-40135000 rw-p 0002e000 b3:02 1 " + LIB), LIB)) == -1, "maps: no code mapping, no base");
        long[] code = { 1, 0, 0, 0x2e334, 5 }, data = { 1, 0x2ecb8, 0x2fcb8, 0x534c, 6 }, dyn = { 2, 0x2ecc0, 0x2fcc0, 0x118, 6 };
        List<Iap2Lanes.Load> ls = Iap2Lanes.loads(elf(40, code, data, dyn));
        is(ls != null && ls.size() == 2 && ls.get(0).off == 0 && ls.get(0).size == 0x2e334 && !ls.get(0).write
                && ls.get(1).off == 0x2ecb8 && ls.get(1).vaddr == 0x2fcb8 && ls.get(1).size == 0x534c && ls.get(1).write,
                "ELF: the two PT_LOAD segments (offset, address, size, writable), PT_DYNAMIC skipped");
        byte[] cut = Arrays.copyOf(elf(40, code, data), 70);
        is(Iap2Lanes.loads(elf(3, code, data)) == null && Iap2Lanes.loads(cut) == null && Iap2Lanes.loads(new byte[64]) == null && Iap2Lanes.loads(null) == null,
                "ELF: not ARM, cut short, not ELF: null");

        // the patch: in order (the code, the four list entries, the lane row last), data 0x1000 past the file offset
        FakeAccess access = new FakeAccess();
        String line = patch(access, "r-xp", "rw-p");
        is(line.equals("the lane message (0x5204) is let through to DiPO (6 places written in memory)"), "patch: one line (" + line + ")");
        is(access.writes.equals(Arrays.asList("code 0x23690", "data 0x34b7c", "data 0x34b94", "data 0x34bac", "data 0x34bc4", "data 0x31c80")),
                "patch: code through the code writer, data as plain stores, the lane row last " + access.writes);
        is(access.hex(0x23690, 4).equals("00200290") && access.hex(0x31c80, 4).equals("04520000") && access.hex(0x34b7c, 4).equals("0b000000")
                && access.hex(0x34b94, 4).equals("0b000000") && access.hex(0x34bac, 4).equals("0b000000") && access.hex(0x34bc4, 4).equals("0b000000"),
                "patch: movs r0, #0; lane row 0x5204; the four list entries of type bytes (0x0b)");
        is(access.hex(0x30c80, 4).equals("00000000") && access.hex(0x33b7c, 4).equals("00000000"), "patch: nothing at the file offsets themselves (the data maps 0x1000 past them)");
        int n = access.writes.size();
        is(patch(access, "r-xp", "rw-p").equals("the lane message (0x5204) was already let through") && access.writes.size() == n, "again: already, nothing written");

        // anything else: nothing written
        FakeAccess other1 = new FakeAccess();
        other1.put(0x34bac, 0x0c);
        line = patch(other1, "r-xp", "rw-p");
        is(other1.writes.isEmpty() && line.equals("not the stock bytes (other at 0x33bac): this mod writes nothing"), "one place not stock: nothing written (" + line + ")");
        FakeAccess half = new FakeAccess();
        half.put(0x23690, 0x00, 0x20);
        line = patch(half, "r-xp", "rw-p");
        is(half.writes.isEmpty() && line.startsWith("not the stock bytes (partly changed already)"), "some places changed already: nothing written (" + line + ")");
        FakeAccess ro = new FakeAccess();
        line = patch(ro, "r-xp", "r--p");
        is(ro.writes.isEmpty() && line.startsWith("0x33b7c isn't mapped read+write at 0x40134b7c"), "data mapped read-only: nothing written (" + line + ")");
        FakeAccess nx = new FakeAccess();
        line = Iap2Lanes.patch(new Iap2Lanes.Mem(BASE, carLoads(), Iap2Lanes.maps(carMaps("r--p", "rw-p"), LIB), nx));
        is(nx.writes.isEmpty() && line.equals("0x23690 isn't mapped read+exec at 0x40123690: nothing written, lanes stay off"),
                "code not executable: nothing written (" + line + ")");
        FakeAccess small = new FakeAccess();
        List<Iap2Lanes.Mapping> shortMaps = Iap2Lanes.maps(Arrays.asList("40100000-4012f000 r-xp 00000000 b3:02 1 " + LIB, "4012f000-40134000 rw-p 0002e000 b3:02 1 " + LIB), LIB);
        line = Iap2Lanes.patch(new Iap2Lanes.Mem(BASE, carLoads(), shortMaps, small));
        is(small.writes.isEmpty() && line.startsWith("0x33b7c isn't mapped"), "data past the mapping's end: nothing written");
        FakeAccess noSeg = new FakeAccess();
        line = Iap2Lanes.patch(new Iap2Lanes.Mem(BASE, Arrays.asList(carLoads().get(0)), Iap2Lanes.maps(carMaps("r-xp", "rw-p"), LIB), noSeg));
        is(noSeg.writes.isEmpty() && line.startsWith("0x33b7c isn't in the library's segments"), "a place outside the segments: nothing written");

        // a write that fails: stops there, the lane row (last) not written
        FakeAccess fail = new FakeAccess();
        fail.failAt = 3;
        line = patch(fail, "r-xp", "rw-p");
        is(fail.writes.size() == 2 && fail.hex(0x31c80, 4).equals("02520000") && line.startsWith("couldn't write at 0x33b94 (2 of 6 written"),
                "the third write fails: stops, the lane row stays 0x5202 (" + line + ")");
        FakeAccess deaf = new FakeAccess();
        deaf.deaf = true;
        line = patch(deaf, "r-xp", "rw-p");
        is(line.equals("0x23690 didn't come out as written: lanes may not show"), "read back after writing: a place that didn't change is named");

        is(Iap2Lanes.md5(null).isEmpty() && Iap2Lanes.md5(new byte[] { 0x0b, 0, 0, 0 }).equals("c31b034959815c44d4dafd6f30846159"), "md5 of the list entry after (0b000000)");

        System.out.println(fails == 0 ? "ok" : "FAIL " + fails);
        System.exit(fails == 0 ? 0 : 1);
    }
}
