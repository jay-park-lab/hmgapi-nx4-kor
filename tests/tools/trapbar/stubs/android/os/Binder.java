package android.os;
// NX4 KOR (#126): a PC test stub for RearBeltTest. Not from Korea Projection.

/** PC 테스트용 가짜 Binder: 테스트가 부른 쪽의 pid·uid를 정한다 */
public class Binder {
    public static int callingPid = 0;
    public static int callingUid = 0;

    public static int getCallingPid() { return callingPid; }

    public static int getCallingUid() { return callingUid; }
}
