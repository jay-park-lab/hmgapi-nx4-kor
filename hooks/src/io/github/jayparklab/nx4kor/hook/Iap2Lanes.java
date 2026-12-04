package io.github.jayparklab.nx4kor.hook;

import java.io.BufferedReader;
import java.io.FileInputStream;
import java.io.FileReader;
import java.io.InputStream;
import java.lang.reflect.Method;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.List;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.MethodHook;
import hmgapi.hook.ModContext;

/**
 * #90 (2026-12-04): CarPlay lane guidance (iAP2 LaneGuidanceInformation 0x5204, DiPO's notification 122) never reaches Java
 * on this car. The stock libiap2session.so finds a message's handler by its id in iAP2CtlHandleMsgFuncList, the first entry
 * that has the id (iAP2ControlSessionHandleMsg); the LaneGuidanceInformation entry carries 0x5202, the id of
 * RouteGuidanceManeuverUpdate just before it, so no entry has 0x5204 and the library drops the message. Here, in the stock
 * iAP2 server (com.tcc.iap2server), six places of the library are changed in this process's memory (never the file), once
 * it is loaded and before any CarPlay session. They come from disassembling this car's library (docs/design.md "카플레이
 * 차선"); offsets are file offsets:
 *   - 0x23690 (code, 2 bytes): iAP2ControlLaneGuidanceInformation hands iAP2SessionPacketParseParamListNew no group callback (movs r0, #0 in
 *     place of add r0, pc, which took iAP2ControlLaneGuidanceInformationGetPointer: its answer for a lane is an empty
 *     stub), so the library copies a param's bytes as they are
 *   - 0x33b7c, 0x33b94, 0x33bac, 0x33bc4 (data): the type word of each of the four entries of
 *     iAP2LaneGuidanceInformationList becomes 0x0b, bytes (stock 5, 5, 0x0d, 0x0a)
 *   - 0x30c80 (data): the id of the LaneGuidanceInformation entry becomes 0x5204. Written last: until then no message gets to
 *     the code changed above
 * DiPO then gets the lane message with its items as bytes (item type 11), which the DiPO part reads (dipo.LaneBytes,
 * CpTurnsFit.lanes).
 *
 * Only for this car's library (whole-file md5 LIB_MD5), and only when every place maps to the library as it should (code
 * r-x, data rw- in /proc/self/maps) and holds the stock bytes (each place's md5, checked before anything is written);
 * anything else: nothing is written, one line says why. Offsets are file offsets; the data segment maps 0x1000 past its
 * file offset, so each one goes through the library's PT_LOAD segments (loads). HMG-API's own native patches (mod.json
 * hooks.native) can't do this: they take the code segment only, and HMG-API's writer leaves a page read+exec (a data page
 * must stay writable). So the code bytes go through HMG-API's writer (Bridge.pokeNative: the page writable for the copy,
 * the instruction cache flushed) and the data bytes are a plain store (libcore.io.Memory.pokeByteArray), both by
 * reflection. These places aren't in HMG-API's native patch plan: another mod's recipe on the same bytes finds them
 * changed and isn't applied, and the other way round. The official mod's libiap2session recipe (0x129c6, 0x1aa04) is
 * elsewhere.
 *
 * kor_tbt or kor_tbt_lanes off (both on by default), or the mod off in the HMG-API app when the library loads: nothing.
 * Turning them off later takes the next start of the iAP2 server (a reboot): the memory stays as it is. Cost: one md5 of
 * the library file (about 210 KB) and six small writes, once per iAP2 server start; after that the load hooks return at once.
 */
final class Iap2Lanes {
    static final String LOG = "iAP2 server (NX4 KOR, #90): ";
    static final String LIB = "/system/lib/libiap2session.so";
    /** NX4 260902's stock libiap2session.so (2026-12-03 diagnosis) */
    static final String LIB_MD5 = "fc7cb675b46a44bd893a1edc054c5e71";
    static final String SETTING = "kor_tbt_lanes";
    static final String LOAD = "framework.runtime.load", LOAD_LIBRARY = "framework.runtime.load_library";

    /** one place: file offset, the md5 of its len bytes before and after, the bytes written at its start */
    static final class Spot {
        final long off;
        final int len;
        final String before, after;
        final byte[] bytes;

        Spot(long off, int len, String before, String after, byte[] bytes) {
            this.off = off;
            this.len = len;
            this.before = before;
            this.after = after;
            this.bytes = bytes;
        }
    }

    private static final String LIST_AFTER = "c31b034959815c44d4dafd6f30846159";   // 0b 00 00 00
    /** in the order written: the lane row last */
    static final Spot[] SPOTS = {
        new Spot(0x23690, 2, "ce52790629679d930ca16c39a4f619c3", "9286618fe0b2c104a3fbbec4c6cd20a4", new byte[] { 0x00, 0x20 }),
        new Spot(0x33b7c, 4, "cbe23d9655fccd4311acdd6261c81bd8", LIST_AFTER, new byte[] { 0x0b }),
        new Spot(0x33b94, 4, "cbe23d9655fccd4311acdd6261c81bd8", LIST_AFTER, new byte[] { 0x0b }),
        new Spot(0x33bac, 4, "72cd0fdf88475ff6f794c96d91e6cdfe", LIST_AFTER, new byte[] { 0x0b }),
        new Spot(0x33bc4, 4, "41883520c3071f5f4a4a4613fb005e0c", LIST_AFTER, new byte[] { 0x0b }),
        new Spot(0x30c80, 4, "7854bf9d170009565c2c9028213539a2", "dd92dc890f4f1e381a54d7e674e96ae7", new byte[] { 0x04 }),
    };

    static ModContext mod;
    static boolean installed;
    /** tried on the library (whatever came of it): not again in this process */
    static boolean done;
    /** where the mappings are read (tests point it at a file of their own) */
    static String mapsFile = "/proc/self/maps";
    /** the library file whose md5 and ELF header are read (tests point it at a file of their own; the mappings name LIB) */
    static String libFile = LIB;
    /** the memory the patch goes through; null: the car's (Real, by reflection). Tests give their own */
    static Access memory;

    private Iap2Lanes() {
    }

    /** The iAP2 server process, once: now if the library is loaded, else after the library load that brings it in */
    static void install(ModContext m, LoadedApp app) {
        if (installed) return;
        installed = true;
        mod = m;
        if (!m.settingBoolean("kor_tbt", true) || !m.settingBoolean(SETTING, true)) {
            m.log(LOG + "off (setting " + (m.settingBoolean("kor_tbt", true) ? SETTING : "kor_tbt") + "): the lane message (0x5204) stays in the library as stock");
            return;
        }
        MethodHook after = new MethodHook() {
            @Override
            protected void afterHookedMethod(Param p) {
                if (p.getThrowable() == null) tryNow();
            }
        };
        m.hook(null, LOAD_LIBRARY, after);
        m.hook(null, LOAD, after);
        tryNow();
    }

    /** once the library is in this process: patch it (one line either way); never throws */
    static void tryNow() {
        try {
            String line;
            synchronized (Iap2Lanes.class) {
                if (done) return;
                List<Mapping> maps = maps(readMaps(), LIB);
                if (maps.isEmpty()) return;   // not loaded yet
                done = true;
                line = apply(maps);
            }
            mod.log(LOG + line);
        } catch (Throwable t) {
            synchronized (Iap2Lanes.class) {
                done = true;
            }
            mod.error(LOG + "the lane message (0x5204) isn't let through", t);
        }
    }

    private static String apply(List<Mapping> maps) throws Exception {
        if (!mod.enabled()) return "turned off in the HMG-API app: the lane message (0x5204) stays in the library as stock";
        String md5 = ModContext.md5(libFile);
        // another package may have changed the file (and let the lanes through itself): only say what this mod does
        if (!LIB_MD5.equals(md5)) return "not this car's library (md5 " + md5 + "): this mod writes nothing";
        List<Load> loads = loads(head(libFile, 512));
        if (loads == null) return "the library's ELF header isn't the expected one: nothing written, lanes stay off";
        long base = base(maps);
        if (base < 0) return "no code mapping of the library: nothing written, lanes stay off";
        Access access = memory;
        if (access == null) {
            try {
                access = Real.get();
            } catch (Throwable t) {
                return "no writer (" + t.getClass().getSimpleName() + ": " + t.getMessage() + "): nothing written, lanes stay off";
            }
        }
        return patch(new Mem(base, loads, maps, access));
    }

    /**
     * Puts SPOTS on the library through m; the line to log. Nothing is written unless every place maps to the library as
     * it should and holds the stock bytes; then they are written in order and read back.
     */
    static String patch(Mem m) {
        long[] at = new long[SPOTS.length];
        for (int i = 0; i < SPOTS.length; i++) {
            Spot s = SPOTS[i];
            Load seg = m.seg(s.off, s.len);
            if (seg == null) return "0x" + Long.toHexString(s.off) + " isn't in the library's segments: nothing written, lanes stay off";
            at[i] = m.base + seg.vaddr + (s.off - seg.off);
            if (!m.mapped(at[i], s.len, 'r') || !m.mapped(at[i], s.len, seg.write ? 'w' : 'x')) {
                return "0x" + Long.toHexString(s.off) + " isn't mapped " + (seg.write ? "read+write" : "read+exec") + " at 0x" + Long.toHexString(at[i]) + ": nothing written, lanes stay off";
            }
        }
        int before = 0, after = 0;
        StringBuilder other = new StringBuilder();
        for (int i = 0; i < SPOTS.length; i++) {
            String h = md5(m.access.peek(at[i], SPOTS[i].len));
            if (SPOTS[i].before.equals(h)) before++;
            else if (SPOTS[i].after.equals(h)) after++;
            else other.append(" 0x").append(Long.toHexString(SPOTS[i].off));
        }
        if (after == SPOTS.length) return "the lane message (0x5204) was already let through";
        if (before != SPOTS.length) {
            return "not the stock bytes (" + (other.length() > 0 ? "other at" + other : "partly changed already") + "): this mod writes nothing";
        }
        for (int i = 0; i < SPOTS.length; i++) {
            boolean ok = m.seg(SPOTS[i].off, SPOTS[i].len).write ? m.access.pokeData(at[i], SPOTS[i].bytes) : m.access.pokeCode(at[i], SPOTS[i].bytes);
            if (!ok) return "couldn't write at 0x" + Long.toHexString(SPOTS[i].off) + " (" + i + " of " + SPOTS.length + " written; the lane row is the last, so 0x5204 still isn't let in): lanes stay off";
        }
        for (int i = 0; i < SPOTS.length; i++) {
            if (!SPOTS[i].after.equals(md5(m.access.peek(at[i], SPOTS[i].len)))) {
                return "0x" + Long.toHexString(SPOTS[i].off) + " didn't come out as written: lanes may not show";
            }
        }
        return "the lane message (0x5204) is let through to DiPO (6 places written in memory)";
    }

    static String md5(byte[] b) {
        if (b == null) return "";
        try {
            StringBuilder s = new StringBuilder();
            for (byte x : MessageDigest.getInstance("MD5").digest(b)) s.append(Character.forDigit((x >> 4) & 15, 16)).append(Character.forDigit(x & 15, 16));
            return s.toString();
        } catch (Exception e) {
            return "";
        }
    }

    // ----------------------------------------------------------------------------------------------------- the library

    /** a PT_LOAD segment of the library: file offset and size in the file, address (from the library's base), writable */
    static final class Load {
        final long off, size, vaddr;
        final boolean write;

        Load(long off, long size, long vaddr, boolean write) {
            this.off = off;
            this.size = size;
            this.vaddr = vaddr;
            this.write = write;
        }
    }

    /** the PT_LOAD segments from the start of a 32-bit little-endian ARM ELF file, or null when it isn't one or is cut short */
    static List<Load> loads(byte[] h) {
        if (h == null || h.length < 52 || h[0] != 0x7f || h[1] != 'E' || h[2] != 'L' || h[3] != 'F' || h[4] != 1 || h[5] != 1) return null;
        if (u16(h, 18) != 40) return null;   // EM_ARM
        long phoff = u32(h, 28);
        int phentsize = u16(h, 42), phnum = u16(h, 44);
        if (phentsize < 32 || phnum == 0 || phoff + (long) phentsize * phnum > h.length) return null;
        List<Load> r = new ArrayList<Load>();
        for (int i = 0; i < phnum; i++) {
            int p = (int) (phoff + (long) i * phentsize);
            if (u32(h, p) != 1) continue;   // PT_LOAD
            r.add(new Load(u32(h, p + 4), u32(h, p + 16), u32(h, p + 8), (u32(h, p + 24) & 2) != 0));
        }
        return r.isEmpty() ? null : r;
    }

    private static int u16(byte[] b, int p) {
        return (b[p] & 0xff) | (b[p + 1] & 0xff) << 8;
    }

    private static long u32(byte[] b, int p) {
        return (b[p] & 0xffL) | (b[p + 1] & 0xffL) << 8 | (b[p + 2] & 0xffL) << 16 | (b[p + 3] & 0xffL) << 24;
    }

    private static byte[] head(String path, int n) throws Exception {
        InputStream in = new FileInputStream(path);
        try {
            byte[] b = new byte[n];
            int got = 0;
            while (got < n) {
                int k = in.read(b, got, n - got);
                if (k <= 0) break;
                got += k;
            }
            return got == n ? b : java.util.Arrays.copyOf(b, got);
        } finally {
            in.close();
        }
    }

    // ------------------------------------------------------------------------------------------------- /proc/self/maps

    /** one mapping of the library in /proc/self/maps */
    static final class Mapping {
        final long start, end, off;
        final String perms;

        Mapping(long start, long end, String perms, long off) {
            this.start = start;
            this.end = end;
            this.perms = perms;
            this.off = off;
        }
    }

    private static List<String> readMaps() throws Exception {
        List<String> r = new ArrayList<String>();
        BufferedReader in = new BufferedReader(new FileReader(mapsFile));
        try {
            String l;
            while ((l = in.readLine()) != null) r.add(l);
        } finally {
            in.close();
        }
        return r;
    }

    /** the mappings of path ("4011c000-402e2000 r-xp 00000000 b3:02 1234   /system/lib/libX.so") */
    static List<Mapping> maps(List<String> lines, String path) {
        List<Mapping> r = new ArrayList<Mapping>();
        for (String l : lines) {
            String[] w = l.trim().split("\\s+");
            if (w.length < 6 || !w[5].equals(path)) continue;
            int dash = w[0].indexOf('-');
            if (dash < 0) continue;
            try {
                r.add(new Mapping(Long.parseLong(w[0].substring(0, dash), 16), Long.parseLong(w[0].substring(dash + 1), 16), w[1], Long.parseLong(w[2], 16)));
            } catch (NumberFormatException e) {
                // not a mapping line
            }
        }
        return r;
    }

    /** the library's base: where its code mapping (file offset 0, executable) starts; -1 if none */
    static long base(List<Mapping> maps) {
        for (Mapping m : maps) if (m.off == 0 && m.perms.indexOf('x') >= 0) return m.start;
        return -1;
    }

    // --------------------------------------------------------------------------------------------------------- memory

    /** this process's memory, as the patch reaches it */
    interface Access {
        byte[] peek(long addr, int len);

        /** code (a read+exec page): writable for the copy, then read+exec again, the instruction cache flushed */
        boolean pokeCode(long addr, byte[] data);

        /** data (a read+write page): a plain store */
        boolean pokeData(long addr, byte[] data);
    }

    /** the library in this process: its base, segments and mappings, and the memory */
    static final class Mem {
        final long base;
        final List<Load> loads;
        final List<Mapping> maps;
        final Access access;

        Mem(long base, List<Load> loads, List<Mapping> maps, Access access) {
            this.base = base;
            this.loads = loads;
            this.maps = maps;
            this.access = access;
        }

        /** the segment holding file offsets [off, off + len), or null */
        Load seg(long off, int len) {
            for (Load s : loads) if (off >= s.off && off + len <= s.off + s.size) return s;
            return null;
        }

        /** is [a, a + len) inside one of the library's mappings that has perm */
        boolean mapped(long a, int len, char perm) {
            for (Mapping m : maps) if (a >= m.start && a + len <= m.end && m.perms.indexOf(perm) >= 0) return true;
            return false;
        }
    }

    /** on the car: HMG-API's native peek and code writer, and libcore's plain store, by reflection */
    static final class Real implements Access {
        final Method peek, pokeCode, store;
        final boolean storeLong;

        private Real(Method peek, Method pokeCode, Method store, boolean storeLong) {
            this.peek = peek;
            this.pokeCode = pokeCode;
            this.store = store;
            this.storeLong = storeLong;
        }

        static Real get() throws Exception {
            Class<?> bridge = Class.forName("hmgapi.hook.Bridge", false, ModContext.class.getClassLoader());
            Method pk = bridge.getDeclaredMethod("peekNative", long.class, int.class);
            Method pc = bridge.getDeclaredMethod("pokeNative", long.class, byte[].class);
            Class<?> memory = Class.forName("libcore.io.Memory");
            Method st;
            boolean lng;
            try {
                st = memory.getDeclaredMethod("pokeByteArray", long.class, byte[].class, int.class, int.class);
                lng = true;
            } catch (NoSuchMethodException e) {
                st = memory.getDeclaredMethod("pokeByteArray", int.class, byte[].class, int.class, int.class);   // Android 4.4
                lng = false;
            }
            pk.setAccessible(true);
            pc.setAccessible(true);
            st.setAccessible(true);
            return new Real(pk, pc, st, lng);
        }

        @Override
        public byte[] peek(long addr, int len) {
            try {
                return (byte[]) peek.invoke(null, Long.valueOf(addr), Integer.valueOf(len));
            } catch (Exception e) {
                return null;
            }
        }

        @Override
        public boolean pokeCode(long addr, byte[] data) {
            try {
                return ((Integer) pokeCode.invoke(null, Long.valueOf(addr), data)).intValue() == 0;
            } catch (Exception e) {
                return false;
            }
        }

        @Override
        public boolean pokeData(long addr, byte[] data) {
            try {
                store.invoke(null, storeLong ? (Object) Long.valueOf(addr) : (Object) Integer.valueOf((int) addr), data, Integer.valueOf(0), Integer.valueOf(data.length));
                return true;
            } catch (Exception e) {
                return false;
            }
        }
    }
}
