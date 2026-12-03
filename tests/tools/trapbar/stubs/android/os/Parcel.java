package android.os;
// NX4 KOR (#126): a PC test stub for RearBeltTest. Not from Korea Projection.

import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/** PC 테스트용 가짜 Parcel: 안드로이드처럼 4바이트 단위로 쓰고 읽고, 위치(dataPosition)가 있다 */
public final class Parcel {
    private final ByteBuffer b = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN);
    private int size;

    public int dataPosition() { return b.position(); }

    public int dataSize() { return size; }

    public void setDataPosition(int pos) { b.position(pos); }

    private void wrote() { size = Math.max(size, b.position()); }

    public void writeInt(int v) { b.putInt(v); wrote(); }

    public void writeFloat(float v) { b.putFloat(v); wrote(); }

    public void writeLong(long v) { b.putLong(v); wrote(); }

    public void writeNoException() { writeInt(0); }

    private void need(int n) {
        if (b.position() + n > size) throw new IllegalStateException("read past the data");
    }

    public int readInt() { need(4); return b.getInt(); }

    public float readFloat() { need(4); return b.getFloat(); }

    public long readLong() { need(8); return b.getLong(); }
}
