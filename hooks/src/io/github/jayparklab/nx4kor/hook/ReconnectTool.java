package io.github.jayparklab.nx4kor.hook;
// The order and the stock calls follow lemoyneiv/hmgapi-bounce 5748e8701d506ee8ed0446c702c408fb91ae22ee (2026-12-01,
// AGPL-3.0), hmgapi-bounce/app/java/dev/lemoyne/bounce/BounceRunner.java and BouncePolicy.java: Bluetooth off without
// saving it (IBluetoothManager.disable(false), else disable("android", false)), the projection AP off
// (IWifiManager.setWifiApEnabledForConnectivity(null, false): the null configuration keeps the stock connectivity SSID
// and key), wait until Bluetooth is off and the AP is out of its disabling state, the AP on first, then Bluetooth on
// (enable(), else enable("android")), never while Bluetooth is turning on or on (Android 4.4 then drops it a minute
// later); the Bluetooth state from getState(), else isEnabled().
// Written for NX4 KOR (jay-park-lab/hmgapi-nx4-kor), 2026-12-04 (#122). NX4 KOR's own: run only from the management app's
// button (no automatic run), no projection disconnect, no mute, no app restart, no reconnect request to the phone, no
// client Wi-Fi change (the car's own Wi-Fi client on: nothing done), no second AP call with another configuration,
// Bluetooth asked again every BT_ASK_MS while it stays off only where getState() tells turning on from off (Android 4.4
// has none: asked once, as the source), every wait bounded, one line for the result.

import java.lang.reflect.Method;

/**
 * [무선 다시 붙이기] (#122, 2026-12-04): the wireless CarPlay session stuck (the picture or the sound gone, or the phone
 * not coming back after a drop) and the owner's way out was to turn the car off and on. The management app's button
 * asks root (svc/reconnect.sh, through the service req) to run this once:
 *   CLASSPATH=<mod>/hooks.jar app_process /system/bin io.github.jayparklab.nx4kor.hook.ReconnectTool reconnect
 * Bluetooth off (not saved: Settings keeps it on), the projection AP (apMode 2) off, both down (DOWN_MS at most), the AP
 * on (AP_UP_MS at most), then Bluetooth on (BT_UP_MS at most): the phone finds the AP up when Bluetooth brings it back.
 * Bluetooth is turned back on whatever happens to the AP. Bluetooth that was off before is left off. The car's own Wi-Fi
 * client (home Wi-Fi while parked) has the radio, or Android will restore it: nothing is done (as ApTool).
 * Exit: 0 the AP on (and Bluetooth on again if it was on), 1 the AP didn't come on, 3 Bluetooth didn't come back on,
 * 4 the car's Wi-Fi client is on (nothing done), 5 no Wi-Fi or Bluetooth service, or a stock call threw before the AP was
 * touched (the AP not touched, Bluetooth back on if it was on), 2 usage.
 * Not loaded by HMG-API (only Nx4KorHooks is the entry); it rides in hooks.jar to be one dex.
 */
public final class ReconnectTool {
    private ReconnectTool() {}

    /**
     * waits: both down, the AP on, Bluetooth on (35 s at most in all); Bluetooth still off is asked again every BT_ASK_MS
     * only where its state tells turning on from off (Radios.btTurningKnown)
     */
    static final long DOWN_MS = 10000, AP_UP_MS = 15000, BT_UP_MS = 10000, BT_ASK_MS = 3000, POLL_MS = 250;
    static final int OK = 0, NO_AP = 1, NO_BT = 3, CLIENT = 4, NO_SERVICE = 5;
    /** Android's SoftAP states (ApTool has 11 to 13) and BluetoothAdapter states */
    static final int AP_DISABLING = 10;
    static final int BT_OFF = 10, BT_TURNING_ON = 11, BT_ON = 12, BT_TURNING_OFF = 13;

    /** the two stock services (AndroidRadios on the car, a fake in tests/tools/reconnect) */
    interface Radios {
        /** BT_OFF, BT_TURNING_ON, BT_ON or BT_TURNING_OFF (only BT_ON or BT_OFF where !btTurningKnown()) */
        int bt() throws Exception;

        /**
         * bt() tells turning on from off (getState()). Android 4.4's IBluetoothManager has none: isEnabled() is true only
         * when on, so turning on reads as off and Bluetooth is asked once (a second enable() while it turns on drops it a
         * minute later, PR #145 review 1)
         */
        boolean btTurningKnown();

        void bt(boolean on) throws Exception;

        int ap() throws Exception;

        /** false: the stock call said no */
        boolean ap(boolean on) throws Exception;

        boolean clientOn() throws Exception;
    }

    interface Clock {
        long now();

        void sleep(long ms) throws InterruptedException;
    }

    static final class Result {
        final int code;
        final String line;

        Result(int code, String line) {
            this.code = code;
            this.line = line;
        }
    }

    public static void main(String[] args) {
        if (args.length != 1 || !"reconnect".equals(args[0])) {
            System.out.println("usage: ReconnectTool reconnect");
            System.exit(2);
        }
        Radios r;
        try {
            r = new AndroidRadios();
        } catch (Throwable t) {
            System.out.println("nothing done: " + why(t));
            System.exit(NO_SERVICE);
            return;
        }
        Result res = run(r, new Clock() {
            @Override
            public long now() {
                return System.nanoTime() / 1000000L;
            }

            @Override
            public void sleep(long ms) throws InterruptedException {
                Thread.sleep(ms);
            }
        });
        System.out.println(res.line);
        System.exit(res.code);
    }

    /** the AP may be turned on again: out of its disabling state, not on or turning on (BouncePolicy.isSoftApReadyForReenable) */
    static boolean apReady(int ap) {
        return ap != AP_DISABLING && ap != ApTool.AP_ENABLING && ap != ApTool.AP_ENABLED;
    }

    /** the whole run, every wait bounded: DOWN_MS + AP_UP_MS + BT_UP_MS at most */
    static Result run(Radios r, Clock c) {
        int bt0, ap0;
        try {
            if (r.clientOn()) return new Result(CLIENT, "the car's own Wi-Fi client is on or set to restore: nothing done");
            bt0 = r.bt();
            ap0 = r.ap();
        } catch (Throwable t) {
            return new Result(NO_SERVICE, "nothing done: " + why(t));
        }
        StringBuilder sb = new StringBuilder(200);
        // set before the call: a throw half-way still turns it back on (BT_UP below asks only while it is off)
        boolean btOff = bt0 == BT_ON || bt0 == BT_TURNING_ON;
        // set before each AP call: a throw before it leaves the AP as it was (exit 5, not 1: nothing to bring back, review 7)
        boolean apTouched = false;
        int apNow = -1;
        try {
            if (btOff) r.bt(false);
            if (ap0 == ApTool.AP_ENABLED || ap0 == ApTool.AP_ENABLING) {
                apTouched = true;
                r.ap(false);
            }
            long t = c.now();
            int bt, ap;
            boolean down;
            while (true) {
                bt = btOff ? r.bt() : bt0;
                ap = r.ap();
                down = (!btOff || bt == BT_OFF) && apReady(ap);
                if (down || c.now() - t >= DOWN_MS) break;
                c.sleep(POLL_MS);
            }
            sb.append(down ? "down in " + (c.now() - t) + " ms"
                    : "not down in " + DOWN_MS + " ms (Bluetooth state " + bt + ", AP state " + ap + ")");
            t = c.now();
            apTouched = true;
            boolean took = r.ap(true);
            while ((apNow = r.ap()) != ApTool.AP_ENABLED && c.now() - t < AP_UP_MS) c.sleep(POLL_MS);
            sb.append(", projection AP ").append(apNow == ApTool.AP_ENABLED ? "on in " + (c.now() - t) + " ms"
                    : "didn't come on in " + AP_UP_MS + " ms (state " + apNow + (took ? "" : ", the stock call said no") + ")");
        } catch (Throwable e) {
            sb.append(sb.length() > 0 ? ", " : "").append("threw ").append(why(e));
            if (!apTouched) sb.append(", the AP not touched");
            apNow = -1;
        }
        sb.append(" (AP was ").append(ap0).append(", Bluetooth was ").append(bt0).append(")");
        boolean btBack = true;
        if (btOff) {
            // Bluetooth back on whatever happened to the AP (the phone comes back over it): asked while it is off, never
            // while it turns on (Android 4.4 drops it a minute later). Again every BT_ASK_MS only where turning on is told
            // from off: else (4.4, isEnabled() only) turning on reads as off and is asked once, as the source
            boolean again = r.btTurningKnown();
            long t = c.now(), asked = -1;
            int s = -1, asks = 0;
            String err = null;
            btBack = false;
            try {
                while (true) {
                    try {
                        s = r.bt();
                    } catch (Exception e) {
                        s = -1;
                        err = why(e);
                    }
                    if (s == BT_ON) {
                        btBack = true;
                        break;
                    }
                    if (c.now() - t >= BT_UP_MS) break;
                    if (s == BT_OFF && (asked < 0 || again && c.now() - asked >= BT_ASK_MS)) {
                        asked = c.now();
                        asks++;
                        try {
                            r.bt(true);
                        } catch (Exception e) {
                            err = why(e);
                        }
                    }
                    c.sleep(POLL_MS);
                }
            } catch (InterruptedException e) {
                err = "interrupted";
            }
            sb.append(", Bluetooth ").append(btBack ? "on in " + (c.now() - t) + " ms" : "didn't come back on in " + BT_UP_MS + " ms (state " + s + ")")
                    .append(" (asked ").append(asks).append(asks == 1 ? " time" : " times").append(err == null ? ")" : ", " + err + ")");
        } else {
            sb.append(", Bluetooth was off: left off");
        }
        int code = !btBack ? NO_BT : apNow == ApTool.AP_ENABLED ? OK : apTouched ? NO_AP : NO_SERVICE;
        return new Result(code, sb.toString());
    }

    /** the stock exception under reflection's wrapper */
    static String why(Throwable t) {
        if (t instanceof java.lang.reflect.InvocationTargetException && t.getCause() != null) t = t.getCause();
        String s = t.getMessage();
        return s == null ? t.getClass().getSimpleName() : t.getClass().getSimpleName() + ": " + s;
    }

    /** the car's services through their stock interfaces (as root: both take uid 0) */
    static final class AndroidRadios implements Radios {
        final Object wifi, btm;
        final Method apState, clientState, setAp, btEnabled, btState;
        final Class<?> wifiType, btType;

        AndroidRadios() throws Exception {
            Class<?> sm = Class.forName("android.os.ServiceManager");
            Class<?> binder = Class.forName("android.os.IBinder");
            Object wb = sm.getMethod("getService", String.class).invoke(null, "wifi");
            Object bb = sm.getMethod("getService", String.class).invoke(null, "bluetooth_manager");
            if (wb == null) throw new IllegalStateException("no Wi-Fi service");
            if (bb == null) throw new IllegalStateException("no Bluetooth service");
            wifiType = Class.forName("android.net.wifi.IWifiManager");
            wifi = Class.forName("android.net.wifi.IWifiManager$Stub").getMethod("asInterface", binder).invoke(null, wb);
            btType = Class.forName("android.bluetooth.IBluetoothManager");
            btm = Class.forName("android.bluetooth.IBluetoothManager$Stub").getMethod("asInterface", binder).invoke(null, bb);
            apState = wifiType.getMethod("getWifiApEnabledState");
            clientState = wifiType.getMethod("getWifiEnabledState");
            setAp = wifiType.getMethod("setWifiApEnabledForConnectivity", Class.forName("android.net.wifi.WifiConfiguration"), boolean.class);
            btEnabled = btType.getMethod("isEnabled");
            Method st = null;
            try {
                st = btType.getMethod("getState");
            } catch (NoSuchMethodException e) {
                // Android 4.4's IBluetoothManager has none: on or off from isEnabled()
            }
            btState = st;
        }

        @Override
        public int bt() throws Exception {
            if (btState != null) return (Integer) btState.invoke(btm);
            return Boolean.TRUE.equals(btEnabled.invoke(btm)) ? BT_ON : BT_OFF;
        }

        @Override
        public boolean btTurningKnown() {
            return btState != null;
        }

        /** off: disable(persist false), so Settings' Bluetooth stays on (4.4 disable(boolean); later disable(String, boolean)) */
        @Override
        public void bt(boolean on) throws Exception {
            if (on) {
                try {
                    btType.getMethod("enable").invoke(btm);
                } catch (NoSuchMethodException e) {
                    btType.getMethod("enable", String.class).invoke(btm, "android");
                }
            } else {
                try {
                    btType.getMethod("disable", boolean.class).invoke(btm, false);
                } catch (NoSuchMethodException e) {
                    btType.getMethod("disable", String.class, boolean.class).invoke(btm, "android", false);
                }
            }
        }

        @Override
        public int ap() throws Exception {
            return (Integer) apState.invoke(wifi);
        }

        /** null configuration: the stock connectivity SSID and key stay as they are */
        @Override
        public boolean ap(boolean on) throws Exception {
            Object res = setAp.invoke(wifi, null, on);
            return !(res instanceof Boolean) || (Boolean) res;
        }

        @Override
        public boolean clientOn() throws Exception {
            int s = (Integer) clientState.invoke(wifi);
            return s == ApTool.CLIENT_ENABLED || s == ApTool.CLIENT_ENABLING || ApTool.clientSavedOn(wifiType, wifi);
        }
    }
}
