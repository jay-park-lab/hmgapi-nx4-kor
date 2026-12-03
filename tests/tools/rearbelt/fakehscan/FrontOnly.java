package fakehscan;

/** PC test fake (#126): an HSCAN interface with a front buckle query and no rear one (a firmware without them) */
public interface FrontOnly {
    float getCarSpeed(byte unit);

    byte getDrvStBltSwSta();
}
