package android.os;
// NX4 KOR (#126): a PC test stub for RearBeltTest. Not from Korea Projection.

/** PC 테스트용 가짜 Process: 테스트가 이 프로세스의 pid를 정한다 */
public final class Process {
    public static int pid = 0;

    public static int myPid() { return pid; }
}
