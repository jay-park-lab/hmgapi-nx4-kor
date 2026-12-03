package hmgapi.hook;
// From StopDragon/HMG-API korea-build ebca56f3824a2234e48b336abda927d7a635e243, mods/wireless-carplay-aa/tools/trapbar/stubs/hmgapi/hook/MethodHook.java
// (Korea Projection, AGPL-3.0): a PC test stub for TrapBarTest (#96).
// Modified by NX4 KOR, 2026-12-03 (#131, Iap2HandoverTest): Param keeps the original method's exception (setThrowable),
//   as HMG-API's after hooks see it.

import java.lang.reflect.Member;

/** PC 시험용 가짜(HMG-API MethodHook과 같은 모양). Param 만들기만 시험이 할 수 있게 public */
public abstract class MethodHook {
    protected void beforeHookedMethod(Param param) throws Throwable {}

    protected void afterHookedMethod(Param param) throws Throwable {}

    public static final class Param {
        public final Member method;
        public final Object thisObject;
        public final Object[] args;
        private Object result;
        private Throwable throwable;
        private boolean returnEarly;

        public Param(Member method, Object thisObject, Object[] args) {
            this.method = method;
            this.thisObject = thisObject;
            this.args = args;
        }

        public Object getResult() { return result; }

        public void setResult(Object r) {
            result = r;
            returnEarly = true;
        }

        public boolean returnEarly() { return returnEarly; }

        /** 진짜 HMG-API Param처럼(모드 2.4.10 AaWifi의 뒤 훅이 씀). 테스트가 setThrowable로 준 원래 메서드의 예외(없으면 null) */
        public Throwable getThrowable() { return throwable; }

        public boolean hasThrowable() { return throwable != null; }

        /** 테스트용(#131): 원래 메서드가 던진 것(HMG-API Bridge가 InvocationTargetException을 벗겨 넣는 것과 같음) */
        public void setThrowable(Throwable t) { throwable = t; }
    }

    /** 시험용: 훅을 부른다(protected를 같은 패키지에서 부를 수 있게) */
    public void before(Param p) throws Throwable { beforeHookedMethod(p); }

    public void after(Param p) throws Throwable { afterHookedMethod(p); }
}
