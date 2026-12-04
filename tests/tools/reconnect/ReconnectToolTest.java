package io.github.jayparklab.nx4kor.hook;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * ReconnectTool (#122, [무선 다시 붙이기]) on fake radios and a fake clock: no Android, javac only. The fake Bluetooth and
 * projection AP change state as the stock services do (off and on take time, Bluetooth turning on, the AP disabling), and
 * count the calls the stock services must not get (enable while Bluetooth turns on or is on, the AP on while it is
 * still disabling). only44 answers as Android 4.4 does (isEnabled() only: turning on reads as off).
 */
public final class ReconnectToolTest {
    private static int fails;

    private static void is(boolean ok, String what) {
        System.out.println((ok ? "ok " : "FAIL ") + what);
        if (!ok) fails++;
    }

    static final class FakeClock implements ReconnectTool.Clock {
        long now = 1000;

        @Override
        public long now() {
            return now;
        }

        @Override
        public void sleep(long ms) {
            now += ms;
        }
    }

    static final class FakeRadios implements ReconnectTool.Radios {
        final FakeClock c;
        int bt = ReconnectTool.BT_ON, ap = ApTool.AP_ENABLED;
        boolean client;
        /** how long each change takes */
        long btOffMs = 800, btOnMs = 1500, apOffMs = 1200, apOnMs = 2500;
        /** the next this many enable() calls do nothing; the AP never leaves ENABLING; the AP never leaves DISABLING */
        int btIgnore;
        boolean apStuckOn, apStuckOff, apSaysNo, apThrows, btOffThrows, clientThrows;
        /** Android 4.4: no getState(), bt() from isEnabled() (true only when on) */
        boolean only44;
        final List<String> calls = new ArrayList<String>();
        /** calls the stock services must not get */
        int bad;
        int btTo = -1, apTo = -1;
        long btAt, apAt;

        FakeRadios(FakeClock c) {
            this.c = c;
        }

        private void tick() {
            if (btTo >= 0 && c.now >= btAt) {
                bt = btTo;
                btTo = -1;
            }
            if (apTo >= 0 && c.now >= apAt) {
                ap = apTo;
                apTo = -1;
            }
        }

        @Override
        public int bt() {
            tick();
            if (only44) return bt == ReconnectTool.BT_ON ? ReconnectTool.BT_ON : ReconnectTool.BT_OFF;
            return bt;
        }

        @Override
        public boolean btTurningKnown() {
            return !only44;
        }

        @Override
        public void bt(boolean on) throws Exception {
            tick();
            calls.add(on ? "bt on" : "bt off");
            if (on) {
                if (bt == ReconnectTool.BT_TURNING_ON || bt == ReconnectTool.BT_ON) bad++;
                if (btIgnore > 0) {
                    btIgnore--;
                    return;
                }
                bt = ReconnectTool.BT_TURNING_ON;
                btTo = ReconnectTool.BT_ON;
                btAt = c.now + btOnMs;
            } else {
                if (btOffThrows) throw new IllegalStateException("binder died");
                bt = ReconnectTool.BT_TURNING_OFF;
                btTo = ReconnectTool.BT_OFF;
                btAt = c.now + btOffMs;
            }
        }

        @Override
        public int ap() {
            tick();
            return ap;
        }

        @Override
        public boolean ap(boolean on) throws Exception {
            tick();
            calls.add(on ? "ap on" : "ap off");
            if (on) {
                if (apThrows) throw new java.lang.reflect.InvocationTargetException(new IllegalStateException("softap busy"));
                if (ap == ReconnectTool.AP_DISABLING && !apStuckOff) bad++;
                if (apSaysNo || apStuckOff) return false;
                ap = ApTool.AP_ENABLING;
                apTo = apStuckOn ? -1 : ApTool.AP_ENABLED;
                apAt = c.now + apOnMs;
            } else {
                ap = ReconnectTool.AP_DISABLING;
                apTo = apStuckOff ? -1 : ApTool.AP_DISABLED;
                apAt = c.now + apOffMs;
            }
            return true;
        }

        @Override
        public boolean clientOn() {
            if (clientThrows) throw new IllegalStateException("no Wi-Fi service");
            return client;
        }
    }

    private static final long ALL = ReconnectTool.DOWN_MS + ReconnectTool.AP_UP_MS + ReconnectTool.BT_UP_MS + 3 * ReconnectTool.POLL_MS;

    public static void main(String[] args) {
        // the usual run: Bluetooth on, the AP on
        FakeClock c = new FakeClock();
        FakeRadios r = new FakeRadios(c);
        ReconnectTool.Result res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.calls.equals(Arrays.asList("bt off", "ap off", "ap on", "bt on")),
                "Bluetooth off, the AP off, the AP on, Bluetooth on, exit 0 (" + r.calls + ": " + res.line + ")");
        is(r.bt == ReconnectTool.BT_ON && r.ap == ApTool.AP_ENABLED && r.bad == 0, "both on at the end, no call the stock services must not get");
        is(res.line.startsWith("down in ") && res.line.contains(", projection AP on in ") && res.line.contains(", Bluetooth on in ")
                && res.line.contains("(asked 1 time)") && res.line.contains("(AP was 13, Bluetooth was 12)"), "one line: each step's time, what it was (" + res.line + ")");
        is(c.now - 1000 < 1200 + 2500 + 1500 + 3 * ReconnectTool.POLL_MS, "no wait longer than the radios take (" + (c.now - 1000) + " ms)");

        // the AP on only after Bluetooth is off and the AP out of disabling (both waited for)
        c = new FakeClock();
        r = new FakeRadios(c);
        r.btOffMs = 4000;
        r.apOffMs = 500;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.bad == 0 && res.line.startsWith("down in 4000 ms"), "the AP on waits for Bluetooth off too (" + res.line + ")");

        // Bluetooth off before: left off
        c = new FakeClock();
        r = new FakeRadios(c);
        r.bt = ReconnectTool.BT_OFF;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.calls.equals(Arrays.asList("ap off", "ap on")) && r.bt == ReconnectTool.BT_OFF
                && res.line.contains("Bluetooth was off: left off"), "Bluetooth off before: not touched (" + r.calls + ")");

        // Bluetooth turning on before: counted as on (turned off, back on)
        c = new FakeClock();
        r = new FakeRadios(c);
        r.bt = ReconnectTool.BT_TURNING_ON;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.calls.equals(Arrays.asList("bt off", "ap off", "ap on", "bt on")) && r.bt == ReconnectTool.BT_ON,
                "Bluetooth turning on before: counted as on (" + r.calls + ")");

        // the AP off before (the official mod asked for it but it's down): only turned on
        c = new FakeClock();
        r = new FakeRadios(c);
        r.ap = ApTool.AP_DISABLED;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.calls.equals(Arrays.asList("bt off", "ap on", "bt on")) && r.ap == ApTool.AP_ENABLED,
                "the AP off before: turned on, not off first (" + r.calls + ")");

        // the car's own Wi-Fi client: nothing done
        c = new FakeClock();
        r = new FakeRadios(c);
        r.client = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.CLIENT && r.calls.isEmpty() && c.now == 1000, "the car's Wi-Fi client on: no call, no wait, exit 4");

        // no service: nothing done
        c = new FakeClock();
        r = new FakeRadios(c);
        r.clientThrows = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_SERVICE && r.calls.isEmpty() && res.line.startsWith("nothing done: IllegalStateException"),
                "a service that throws before anything: no call, exit 5 (" + res.line + ")");

        // the AP throws when turned on: Bluetooth still back on, exit 1
        c = new FakeClock();
        r = new FakeRadios(c);
        r.apThrows = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_AP && r.bt == ReconnectTool.BT_ON && r.calls.get(r.calls.size() - 1).equals("bt on")
                && res.line.contains("threw IllegalStateException: softap busy"), "the AP throws: Bluetooth back on anyway, exit 1, the stock exception (" + res.line + ")");

        // the AP never on: bounded, Bluetooth back on, exit 1
        c = new FakeClock();
        r = new FakeRadios(c);
        r.apStuckOn = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_AP && r.bt == ReconnectTool.BT_ON && res.line.contains("didn't come on in 15000 ms (state 12)") && c.now - 1000 <= ALL,
                "the AP stays turning on: given up after 15 s, Bluetooth back on, exit 1 (" + res.line + ")");

        // the stock call says no
        c = new FakeClock();
        r = new FakeRadios(c);
        r.apSaysNo = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_AP && res.line.contains("the stock call said no") && r.bt == ReconnectTool.BT_ON
                && r.calls.equals(Arrays.asList("bt off", "ap off", "ap on", "bt on")), "the stock AP call says no: said so, no second AP call with another configuration (" + r.calls + ")");

        // the AP never leaves disabling: not down after DOWN_MS, the AP is still asked, everything bounded
        c = new FakeClock();
        r = new FakeRadios(c);
        r.apStuckOff = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_AP && res.line.startsWith("not down in 10000 ms (Bluetooth state 10, AP state 10)") && r.bt == ReconnectTool.BT_ON
                && c.now - 1000 <= ALL, "the AP stuck disabling: not down in 10 s, then on anyway, Bluetooth back on (" + res.line + ")");

        // Bluetooth off throws: the AP left alone, Bluetooth (still on) not asked to turn on, exit 5 (not 1: the AP was
        // not touched, nothing for the script to bring back, PR #145 review 7)
        c = new FakeClock();
        r = new FakeRadios(c);
        r.btOffThrows = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_SERVICE && r.calls.equals(Arrays.asList("bt off")) && r.bt == ReconnectTool.BT_ON && r.ap == ApTool.AP_ENABLED && r.bad == 0
                && res.line.contains("threw IllegalStateException: binder died, the AP not touched"),
                "Bluetooth off throws: nothing else, Bluetooth on, exit 5 and said the AP was not touched (" + r.calls + ": " + res.line + ")");

        // Bluetooth on is ignored once: asked again after 3 s
        c = new FakeClock();
        r = new FakeRadios(c);
        r.btIgnore = 1;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.bt == ReconnectTool.BT_ON && res.line.contains("(asked 2 times)") && r.bad == 0,
                "Bluetooth on ignored once: asked again after 3 s, exit 0 (" + res.line + ")");

        // Bluetooth never back: bounded, asked every 3 s (4 times in 10 s), exit 3
        c = new FakeClock();
        r = new FakeRadios(c);
        r.btIgnore = 100;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_BT && res.line.contains("Bluetooth didn't come back on in 10000 ms (state 10) (asked 4 times)") && c.now - 1000 <= ALL,
                "Bluetooth never back: 4 asks in 10 s, exit 3 (" + res.line + ")");
        is(r.bad == 0, "never enable() while Bluetooth turns on or is on");

        // Bluetooth slower to turn on than BT_ASK_MS: turning on is seen, not asked again (PR #145 review 2: with 1.5 s it
        // was never asked again, so asking while it turns on could not fail here)
        c = new FakeClock();
        r = new FakeRadios(c);
        r.btOnMs = 4500;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.bad == 0 && res.line.contains("(asked 1 time)") && r.bt == ReconnectTool.BT_ON,
                "Bluetooth turning on for 4.5 s: enable() once, never while it turns on (" + res.line + ")");

        // Android 4.4 (isEnabled() only, the car): turning on reads as off, so Bluetooth is asked once and never again
        // (PR #145 review 1: a second enable() while it turns on drops it a minute later)
        c = new FakeClock();
        r = new FakeRadios(c);
        r.only44 = true;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.OK && r.bad == 0 && res.line.contains("(asked 1 time)") && r.calls.equals(Arrays.asList("bt off", "ap off", "ap on", "bt on")),
                "Android 4.4: the usual run, exit 0 (" + r.calls + ": " + res.line + ")");
        for (long ms : new long[] { 3100, 4500, 6000 }) {
            c = new FakeClock();
            r = new FakeRadios(c);
            r.only44 = true;
            r.btOnMs = ms;
            res = ReconnectTool.run(r, c);
            is(res.code == ReconnectTool.OK && r.bad == 0 && res.line.contains("(asked 1 time)"),
                    "Android 4.4, Bluetooth on in " + ms + " ms: enable() once, never while it turns on (" + res.line + ")");
        }
        c = new FakeClock();
        r = new FakeRadios(c);
        r.only44 = true;
        r.btIgnore = 100;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_BT && res.line.contains("(asked 1 time)") && c.now - 1000 <= ALL,
                "Android 4.4, Bluetooth never back: asked once, exit 3, bounded (" + res.line + ")");

        // the worst: everything stuck, still bounded
        c = new FakeClock();
        r = new FakeRadios(c);
        r.apStuckOff = true;
        r.btIgnore = 100;
        res = ReconnectTool.run(r, c);
        is(res.code == ReconnectTool.NO_BT && c.now - 1000 <= ALL, "everything stuck: " + (c.now - 1000) + " ms (at most " + ALL + ")");
        is(ReconnectTool.DOWN_MS + ReconnectTool.AP_UP_MS + ReconnectTool.BT_UP_MS == 35000, "35 s at most in all (the script's watch comes after)");

        System.out.println(fails == 0 ? "ok" : "FAIL " + fails);
    }
}
