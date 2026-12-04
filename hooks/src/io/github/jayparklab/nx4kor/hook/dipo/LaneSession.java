package io.github.jayparklab.nx4kor.hook.dipo;

/** One route guidance session, updated on the guidance thread. */
final class LaneSession {
    interface Logger { void log(String line); }
    private final Logger logger;
    final int id;
    int callbacks;
    int received, noBody, noGroup, emptyList, requested;
    /** #90: messages with raw lanes (the patched iAP2 server) read, and dropped because a lane didn't parse */
    int raw, rawBad;
    int lastIndex = -1, lastCount;

    LaneSession(int id, Logger logger) {
        this.id = id;
        this.logger = logger;
    }

    void callback(boolean lane, boolean missingBody) {
        callbacks++;
        if (lane) received(missingBody);
        if (callbacks == 1 || callbacks % 256 == 0) summary("guidance");
    }

    private void received(boolean missingBody) {
        received++;
        if (missingBody) noBody++;
        if (received == 1 || (missingBody && noBody == 1)) summary("received");
    }

    void emptyGroup() {
        if (++noGroup == 1) summary("missing group");
    }

    /** #90: a message with raw lanes was read (ok) or dropped (a lane didn't parse) */
    void raw(boolean ok) {
        if (ok) {
            if (++raw == 1) summary("raw lanes");
        } else if (++rawBad == 1) {
            summary("raw lane bad");
        }
    }

    void output(int index, int count) {
        lastIndex = index;
        lastCount = count;
        if (count == 0) {
            if (++emptyList == 1) summary("empty lanes");
        } else {
            requested++;
            if ((requested & (requested - 1)) == 0) summary("output requested");
        }
    }

    void summary(String event) {
        logger.log("CarPlay lane 122: session=" + id + " " + event + " received=" + received
                + " noBody=" + noBody + " noGroup=" + noGroup + " emptyList=" + emptyList
                + " requested=" + requested + " lastIndex=" + lastIndex + " lastCount=" + lastCount
                + " raw=" + raw + " rawBad=" + rawBad);
    }
}
