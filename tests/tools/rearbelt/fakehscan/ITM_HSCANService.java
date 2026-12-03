package fakehscan;

import android.os.Parcel;

/**
 * PC test fake of the stock com.hkmc.telematics.hscan.tm_interface.ITM_HSCANService (#126), shaped like AIDL output: Stub
 * with TRANSACTION_* codes and onTransact (writeNoException, then the value), and Stub$Proxy. The rear names are the ones
 * in Tilepad's reports from other Gen5W cars; getDrvStBltSwSta stands for a front buckle.
 */
public interface ITM_HSCANService {
    float getCarSpeed(byte unit);

    byte getRrLfgStBltSwSta();

    byte getRrCtrStBltSwSta();

    byte getRrRtStBltSwSta();

    byte getRrLftSBRMATSwSta();

    byte getRrRhtSBRMATSwSta();

    byte getDrvStBltSwSta();

    abstract class Stub implements ITM_HSCANService {
        static final int TRANSACTION_getCarSpeed = 1;
        static final int TRANSACTION_getRrLfgStBltSwSta = 2;
        static final int TRANSACTION_getRrCtrStBltSwSta = 3;
        static final int TRANSACTION_getRrRtStBltSwSta = 4;
        static final int TRANSACTION_getRrLftSBRMATSwSta = 5;
        static final int TRANSACTION_getRrRhtSBRMATSwSta = 6;
        static final int TRANSACTION_getDrvStBltSwSta = 7;
        /** test: write an exception header instead of the value */
        public boolean throwing;

        public boolean onTransact(int code, Parcel data, Parcel reply, int flags) {
            if (throwing) {
                reply.writeInt(-1);
                reply.writeInt(0);
                return true;
            }
            switch (code) {
                case TRANSACTION_getCarSpeed:
                    reply.writeNoException();
                    reply.writeFloat(getCarSpeed((byte) 0));
                    return true;
                case TRANSACTION_getRrLfgStBltSwSta:
                    reply.writeNoException();
                    reply.writeInt(getRrLfgStBltSwSta());
                    return true;
                case TRANSACTION_getRrCtrStBltSwSta:
                    reply.writeNoException();
                    reply.writeInt(getRrCtrStBltSwSta());
                    return true;
                case TRANSACTION_getRrRtStBltSwSta:
                    reply.writeNoException();
                    reply.writeInt(getRrRtStBltSwSta());
                    return true;
                case TRANSACTION_getRrLftSBRMATSwSta:
                    reply.writeNoException();
                    reply.writeInt(getRrLftSBRMATSwSta());
                    return true;
                case TRANSACTION_getRrRhtSBRMATSwSta:
                    reply.writeNoException();
                    reply.writeInt(getRrRhtSBRMATSwSta());
                    return true;
                case TRANSACTION_getDrvStBltSwSta:
                    reply.writeNoException();
                    reply.writeInt(getDrvStBltSwSta());
                    return true;
                default:
                    return false;
            }
        }

        /** Stub$Proxy: every call goes to the stub's onTransact (unhooked here: the test calls the proxy through Hooks.call) */
        private static class Proxy implements ITM_HSCANService {
            private final Stub remote;

            Proxy(Stub remote) {
                this.remote = remote;
            }

            private Parcel call(int code) {
                Parcel r = new Parcel();
                remote.onTransact(code, null, r, 0);
                r.setDataPosition(0);
                r.readInt();
                return r;
            }

            public float getCarSpeed(byte unit) { return call(TRANSACTION_getCarSpeed).readFloat(); }

            public byte getRrLfgStBltSwSta() { return (byte) call(TRANSACTION_getRrLfgStBltSwSta).readInt(); }

            public byte getRrCtrStBltSwSta() { return (byte) call(TRANSACTION_getRrCtrStBltSwSta).readInt(); }

            public byte getRrRtStBltSwSta() { return (byte) call(TRANSACTION_getRrRtStBltSwSta).readInt(); }

            public byte getRrLftSBRMATSwSta() { return (byte) call(TRANSACTION_getRrLftSBRMATSwSta).readInt(); }

            public byte getRrRhtSBRMATSwSta() { return (byte) call(TRANSACTION_getRrRhtSBRMATSwSta).readInt(); }

            public byte getDrvStBltSwSta() { return (byte) call(TRANSACTION_getDrvStBltSwSta).readInt(); }
        }

        /** test: a proxy to this stub */
        public ITM_HSCANService proxy() {
            return new Proxy(this);
        }
    }
}
