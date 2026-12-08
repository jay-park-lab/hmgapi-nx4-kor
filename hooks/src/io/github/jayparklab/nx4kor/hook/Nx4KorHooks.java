package io.github.jayparklab.nx4kor.hook;

import hmgapi.hook.LoadedApp;
import hmgapi.hook.ModContext;
import hmgapi.hook.ModEntry;

/**
 * The nx4-kor mod's hooks (#67). HMG-API loads this class in the zygote; when DiPO (the
 * CarPlay app) starts, it opens the DiPO part (KorTbt), which takes CarPlay turn-by-turn
 * beside the official Wireless CarPlay + Android Auto mod and fits it to the Korean
 * cluster as Korea Projection did. Setting kor_tbt off: nothing here runs.
 *
 * The DiPO part lives in a package of its own (HMG-API appPart): it links against DiPO's
 * iAP2 library. No direct reference either way; it is reached by reflection.
 *
 * #96 (2026-11-27): in the car navigation (com.mnsoft.navi) TrapBar puts the near-turn bar
 * that the DiPO part broadcasts (dipo.PhoneBarOut) into the stock trap frame's bar slot, as
 * Korea Projection did: the cluster draws the near-turn gauge from that slot, so with the bar
 * in the turn frame only the gauge stayed empty.
 *
 * #126 (2026-12-03): RearBelt hooks the stock HSCAN service's rear seat belt buckle and SBR mat queries, read only, and
 * logs who asked and what they got (not tied to kor_tbt: it changes nothing, except the #127 test value for the rear
 * buckles on the caller side while the owner sets one in the manager app, 2026-12-08). HSCAN is a shared library outside the boot
 * class path, so it is hooked in each app process that has it (appLoaded), or in the zygote where the boot class path has it.
 *
 * #131 (2026-12-03): in the stock iAP2 server (com.tcc.iap2server) Iap2Handover calls receive_connect(5) again when the
 * official mod's handover to the CarPlay channel throws (not tied to kor_tbt: Now Playing comes over the same session).
 *
 * #90 (2026-12-04): in the same process Iap2Lanes lets CarPlay lane guidance (0x5204) through the stock libiap2session.so
 * (six places in memory, once the library is loaded) with kor_tbt and kor_tbt_lanes on; the DiPO part reads its lanes as bytes.
 *
 * #122 (2026-12-04): in DiPO CpKeyFrame asks the phone for a key frame when the CarPlay picture stalls (a decoder failure or
 * a screen timeout, which stock DiPO only logs). Not tied to kor_tbt (the picture); setting cp_key_frame turns it off.
 */
public final class Nx4KorHooks extends ModEntry {
    static final String DIPO = "com.daudio.app.dipo";
    static final String DIPO_PART = "io.github.jayparklab.nx4kor.hook.dipo.KorTbt";
    static final String NAVIGATION = "com.mnsoft.navi";

    @Override
    public void zygoteInit(ModContext mod) {
        try {
            RearBelt.zygote(mod);
        } catch (Throwable t) {
            mod.error(RearBelt.LOG + "the query log didn't start", t);
        }
    }

    @Override
    public void appLoaded(ModContext mod, LoadedApp app) {
        try {
            RearBelt.app(mod, app);
        } catch (Throwable t) {
            mod.error(RearBelt.LOG + "the query log didn't start in " + app.processName, t);
        }
        if (Iap2Handover.IAP2.equals(app.packageName)) {
            try {
                Iap2Handover.install(mod, app);
            } catch (Throwable t) {
                mod.error(Iap2Handover.LOG + "calling receive_connect(5) again didn't start", t);
            }
            try {
                Iap2Lanes.install(mod, app);
            } catch (Throwable t) {
                mod.error(Iap2Lanes.LOG + "letting the lane message (0x5204) through didn't start", t);
            }
            return;
        }
        if (NAVIGATION.equals(app.packageName)) {
            if (!mod.settingBoolean("kor_tbt", true)) return;   // the DiPO side says it is off
            try {
                TrapBar.install(mod, app);
            } catch (Throwable t) {
                mod.error("navigation (NX4 KOR): the near-turn bar in the trap frame didn't start", t);
            }
            return;
        }
        if (!DIPO.equals(app.packageName)) return;   // as the official mod (Wireless.appLoaded)
        try {
            CpKeyFrame.install(mod, app);   // #122: the picture, not turn-by-turn (kor_tbt off too)
        } catch (Throwable t) {
            mod.error(CpKeyFrame.LOG + "asking for a key frame didn't start", t);
        }
        if (!mod.settingBoolean("kor_tbt", true)) {
            mod.log("CarPlay (NX4 KOR): Korean turn-by-turn off (setting kor_tbt): the official mod's as it is");
            return;
        }
        try {
            Class<?> c = mod.appPart(app, DIPO_PART);
            c.getMethod("start", ModContext.class, LoadedApp.class).invoke(null, mod, app);
        } catch (Throwable t) {
            mod.error("CarPlay (NX4 KOR): Korean turn-by-turn didn't start", t);
        }
    }
}
