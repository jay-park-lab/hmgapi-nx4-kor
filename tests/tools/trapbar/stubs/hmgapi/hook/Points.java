package hmgapi.hook;
// From StopDragon/HMG-API korea-build ebca56f3824a2234e48b336abda927d7a635e243, mods/wireless-carplay-aa/tools/trapbar/stubs/hmgapi/hook/Points.java
// (Korea Projection, AGPL-3.0): a PC test stub for TrapBarTest (#96).
// Modified by NX4 KOR, 2026-12-03 (#126, PR #129 review 1): HMG-API's message for a missing point. (ONLY, which tied a
//   point's class to one class loader for RearBeltTest, was taken out with that test on 2026-12-09.)
// Modified by NX4 KOR, 2026-12-03 (#131, Iap2HandoverTest): call goes to the test's CALLEE (none: null), and a throw
//   comes out wrapped as HMG-API's ("<id> threw").
// Modified by NX4 KOR, 2026-12-04 (#122, CpKeyFrameTest): method answers for any point but those in MISSING, which throw as
//   HMG-API's does for a method that isn't there.

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/**
 * PC 테스트용 가짜 Points: 테스트가 정한 클래스만 돌려준다.
 */
public final class Points {
    public static final Map<String, Class<?>> CLASSES = new HashMap<String, Class<?>>();

    public static Class<?> cls(ClassLoader cl, String id) {
        Class<?> c = CLASSES.get(id);
        if (c == null) throw new IllegalArgumentException("no hook point " + id + " in this car's map");
        return c;
    }

    public static Field field(ClassLoader cl, String id) {
        throw new IllegalArgumentException("no field " + id);
    }

    /** 테스트용(#122): Points.method가 HMG-API처럼 "isn't there"로 던질 지점 */
    public static final Set<String> MISSING = new HashSet<String>();

    /** 가짜: MISSING이 아니면 찾은 것으로 친다(돌려주는 Method는 쓰지 않음) */
    public static Method method(ClassLoader cl, String id) {
        if (MISSING.contains(id)) throw new IllegalArgumentException(id + ": CarPlayService." + id + " isn't there");
        return null;
    }

    /** 테스트용(#131): Points.call을 받는 쪽(훅이 걸린 순정 메서드처럼 부름) */
    public interface Callee {
        Object call(String id, Object target, Object[] args) throws Throwable;
    }

    public static Callee CALLEE;

    public static Object call(ClassLoader cl, String id, Object target, Object... args) {
        Callee c = CALLEE;
        if (c == null) return null;
        try {
            return c.call(id, target, args);
        } catch (Throwable t) {
            throw new IllegalStateException(id + " threw", t);   // HMG-API Points.call: InvocationTargetException의 원인을 쌈
        }
    }

    public static Object get(ClassLoader cl, String id, Object target) {
        return null;
    }
}
