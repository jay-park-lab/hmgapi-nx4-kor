package hmgapi.hook;
// From StopDragon/HMG-API korea-build ebca56f3824a2234e48b336abda927d7a635e243, mods/wireless-carplay-aa/tools/trapbar/stubs/hmgapi/hook/Points.java
// (Korea Projection, AGPL-3.0): a PC test stub for TrapBarTest (#96).
// Modified by NX4 KOR, 2026-12-03 (#126, RearBeltTest, PR #129 review 1): ONLY ties a point's class to the one class
//   loader that has it (null: the boot class path), with HMG-API's messages for a missing point or class.
// Modified by NX4 KOR, 2026-12-03 (#131, Iap2HandoverTest): call goes to the test's CALLEE (none: null), and a throw
//   comes out wrapped as HMG-API's ("<id> threw").

import java.lang.reflect.Field;
import java.util.HashMap;
import java.util.Map;

/**
 * PC 테스트용 가짜 Points: 테스트가 정한 클래스만 돌려준다.
 * ONLY에 든 지점은 그 클래스로더(null이면 boot)로 찾을 때만 돌려주고, 다른 로더면 HMG-API처럼 "class not found"를 던진다.
 */
public final class Points {
    public static final Map<String, Class<?>> CLASSES = new HashMap<String, Class<?>>();
    public static final Map<String, ClassLoader> ONLY = new HashMap<String, ClassLoader>();

    public static Class<?> cls(ClassLoader cl, String id) {
        Class<?> c = CLASSES.get(id);
        if (c == null) throw new IllegalArgumentException("no hook point " + id + " in this car's map");
        if (ONLY.containsKey(id) && ONLY.get(id) != cl) throw new IllegalArgumentException("class not found: " + c.getName());
        return c;
    }

    public static Field field(ClassLoader cl, String id) {
        throw new IllegalArgumentException("no field " + id);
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
