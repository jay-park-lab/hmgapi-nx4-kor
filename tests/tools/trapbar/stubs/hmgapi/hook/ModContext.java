package hmgapi.hook;
// From StopDragon/HMG-API korea-build ebca56f3824a2234e48b336abda927d7a635e243, mods/wireless-carplay-aa/tools/trapbar/stubs/hmgapi/hook/ModContext.java
// (Korea Projection, AGPL-3.0): a PC test stub for TrapBarTest (#96). Modified by NX4 KOR: enabled() is the test's
// (on), so the mod turned off in the HMG-API app can be tested (PR #98 review 2); md5() gives the test's value (#90).

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** PC 시험용 가짜 ModContext: 로그 줄과 지도 지점 훅을 적어 둔다. 설정은 모두 기본값 */
public final class ModContext {
    public final List<String> logs = new ArrayList<String>();
    public final Map<String, MethodHook> points = new LinkedHashMap<String, MethodHook>();
    public final Map<String, Boolean> settings = new java.util.HashMap<String, Boolean>();

    public java.lang.reflect.Member hook(ClassLoader cl, String point, MethodHook hook) {
        points.put(point, hook);
        return null;
    }

    public Class<?> appPart(LoadedApp app, String className) throws Exception {
        throw new ClassNotFoundException(className);
    }

    public void nativePatch(LoadedApp app, String lib) {}

    /** 시험용: HMG-API 앱에서 이 모드가 켜져 있는지 */
    public boolean on = true;

    public boolean enabled() { return on; }

    /** 시험용(#90, Iap2Lanes): md5(path)가 돌려줄 값(파일을 읽지 않음) */
    public static String md5Value;

    public static String md5(String path) { return md5Value; }

    public boolean settingBoolean(String key, boolean fallback) {
        Boolean v = settings.get(key);
        return v == null ? fallback : v.booleanValue();
    }

    public void log(String message) { logs.add(message); }

    public void error(String message, Throwable t) { logs.add("ERROR " + message + " " + t); }

    /** 시험용: 이 글자가 든 줄 수 */
    public int count(String part) {
        int n = 0;
        for (String l : logs) if (l.contains(part)) n++;
        return n;
    }
}
