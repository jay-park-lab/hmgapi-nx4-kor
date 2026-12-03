package io.github.jayparklab.nx4kor;

import android.app.Activity;
import android.content.Context;
import android.os.Bundle;
import android.os.Handler;
import android.os.SystemClock;
import android.view.View;
import android.widget.LinearLayout;

import java.io.File;
import java.util.UUID;

/**
 * USB 진단 기록 화면. 관리 앱 결과 화면의 [USB 진단 기록 모으기]가 연다. 수집은 HMG-API 수동 서비스 diag(root, mod/svc/diag.sh)가
 * 하므로 이 화면을 닫았다 다시 열어도 같은 요청을 이어 보인다.
 * 모양은 설치 진행 화면과 같다(Ui.progress, 2026-12-03 사용자 결정): 제목, "단계 N/M · 하는 일", 막대, %, 경과 시간, 회색 안내
 * "끝날 때까지 USB를 빼지 마세요 …", 아래 [닫기]. 끝나면 결과 줄(저장함: 시안 표시 "이제 USB를 빼도 됩니다", 일부만: 노란 띠,
 * 실패: 빨간 띠)과 저장한 폴더, 걸린 시간을 보인다. 닫아도 결과 화면 버튼 위 진단 띠가 진행과 결과를 이어 보인다(StatusActivity.diagTick).
 * 요청은 앱 폴더의 diag.req("<id>\n<boot_id> <요청한 때, 부팅 뒤 밀리초>\n", diag.sh는 첫 줄만 읽음), 결과는 RESULT(Report.diagParse).
 */
public class DiagActivity extends Activity implements Runnable, View.OnClickListener {
    static final String RESULT = "/data/hmgapi/public/nx4-kor-diag.txt";
    static final String REQ_NAME = "diag.req";
    static final long START_TIMEOUT = 15000L;
    static final long COLLECT_TIMEOUT = 600000L;
    private final Handler handler = new Handler();
    private Ui ui;
    private Ui.Progress pv;
    /** 끝난 뒤 결과 줄과 저장한 폴더를 담는 칸(설치 진행 화면의 알림 띠 자리). 모으는 동안은 숨긴다 */
    private LinearLayout resultBox;
    private long id;
    private long started;
    private boolean finished;
    private boolean visible;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        ui = new Ui(this);
        resultBox = ui.vertical();
        resultBox.setVisibility(View.GONE);
        pv = ui.progress(Report.DIAG_TITLE_RUN, resultBox, this);
        pv.stage.setText(Report.DIAG_STARTING);
        pv.pct.setText("0%");
        pv.hint.setText(Report.DIAG_HINT);
        setContentView(pv.root);
        if (state != null && state.containsKey("started")) {
            id = state.getLong("id");
            started = state.getLong("started");
            return;
        }
        File request = new File(getFilesDir(), REQ_NAME);
        String pending = StatusActivity.read(request.getPath());
        String boot = StatusActivity.read(StatusActivity.BOOT_ID);
        boot = boot == null ? "unknown" : boot.trim();
        String[] parts = pending == null ? new String[0] : pending.trim().split("\\s+");
        long now = SystemClock.elapsedRealtime();
        if (pending != null) {
            try {
                id = Long.parseLong(parts[0]);
                if (parts.length == 3) started = Long.parseLong(parts[2]);
            } catch (NumberFormatException ignored) { id = 0; }
        }
        String previous = result();
        if (id > 0 && id != shownId(this)) {
            if (previous.startsWith("done ") || previous.startsWith("error ") || previous.startsWith("partial ")) return;
            if (parts.length == 3 && Report.diagPending(parts[1], boot, started, now,
                    previous.isEmpty() ? START_TIMEOUT : COLLECT_TIMEOUT)) return;
            // Preserve an in-flight request written by the previous app version.
            if (parts.length == 1 && previous.startsWith("running ")) {
                started = now;
                if (StatusActivity.writeText(request, id + "\n" + boot + " " + started + "\n")) return;
            }
        }
        id = (UUID.randomUUID().getMostSignificantBits() & Long.MAX_VALUE) | 1L;
        started = now;
        if (!StatusActivity.writeText(request, id + "\n" + boot + " " + started + "\n")) {
            fail("진단 요청을 저장하지 못했습니다. 다시 시도해 주세요.", null);
            return;
        }
        new Thread(new Runnable() {
            public void run() {
                try {
                    Process p = new ProcessBuilder(StatusActivity.HMGAPID, "service-start", "diag")
                        .redirectErrorStream(true).start();
                    java.io.InputStream in = p.getInputStream();
                    try { byte[] buf = new byte[256]; while (in.read(buf) >= 0) { } }
                    finally { in.close(); }
                    if (p.waitFor() == 0) return;
                } catch (Exception ignored) { }
                handler.post(new Runnable() {
                    public void run() {
                        // 서비스가 돌지 않으니 요청을 거둔다: 결과 화면의 진단 띠가 15초 동안 "모으는 중 0%"로 남지 않게
                        new File(getFilesDir(), REQ_NAME).delete();
                        fail("진단 서비스를 시작하지 못했습니다. HMG-API 상태를 확인한 뒤 다시 눌러 주세요.", null);
                    }
                });
            }
        }).start();
    }

    /**
     * 이번 부팅의 진단 요청 {id, 요청한 때(부팅 뒤 밀리초)}. 요청이 없거나 다른 부팅의 것이거나 깨졌으면 null.
     * 결과 화면(StatusActivity.diagTick)이 진단 띠를 그릴 때 쓴다
     */
    static long[] request(File dir, String boot) {
        String pending = StatusActivity.read(new File(dir, REQ_NAME).getPath());
        if (pending == null || boot == null) return null;
        String[] parts = pending.trim().split("\\s+");
        if (parts.length != 3 || !parts[1].equals(boot)) return null;
        try {
            return new long[] { Long.parseLong(parts[0]), Long.parseLong(parts[2]) };
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /**
     * 결과를 본 요청 번호("shown"). 끝 화면을 보였거나 결과 화면의 진단 띠가 결과를 보였으면 남기고, 이 요청이면 버튼을 다시 눌렀을 때
     * 지난 끝 화면 대신 새로 모은다(PR #134 리뷰 2). 파일 이름은 전에 쓰던 getPreferences(MODE_PRIVATE)와 같다(클래스 이름)
     */
    static final String PREFS = "DiagActivity";

    static long shownId(Context c) {
        return c.getSharedPreferences(PREFS, MODE_PRIVATE).getLong("shown", 0);
    }

    static void markShown(Context c, long id) {
        c.getSharedPreferences(PREFS, MODE_PRIVATE).edit().putLong("shown", id).apply();
    }

    /** 이 요청의 결과 파일 첫 줄에서 id를 뗀 것("running …", "done …"). 다른 요청의 것이면 "" */
    private String result() {
        String text = StatusActivity.read(RESULT);
        if (text == null) return "";
        int nl = text.indexOf('\n');
        String first = nl < 0 ? text : text.substring(0, nl);
        String prefix = id + " ";
        return first.startsWith(prefix) ? first.substring(prefix.length()).trim() : "";
    }

    /** 모으는 중(결과가 아직 없을 때 포함): 단계, 막대, %, 요청한 때부터 경과 시간 */
    private void showRunning(Report d) {
        int pct = d.progPct();
        pv.stage.setText(d.diagStage());
        pv.bar.setProgress(pct);
        pv.pct.setText(pct + "%");
        long el = SystemClock.elapsedRealtime() - started;
        pv.time.setText(el >= 0 ? "경과 " + Report.mmss(el / 1000) : "");
    }

    /** 끝남: 결과 줄(수준 0 시안 표시, 1 노란 띠, 2 빨간 띠)과 저장한 폴더, 걸린 시간. 회색 안내는 거둔다 */
    private void showEnd(Report d) {
        if (isFinishing() || isDestroyed()) return;
        finished = true;
        if (visible) markShown(this, id);
        int level = d.diagLevel();
        pv.title.setText(Report.DIAG_TITLE_END);
        pv.stage.setText(d.diagStage());
        // 실패는 멈춘 자리의 %를 그대로 둔다(앱이 정한 실패라 %를 모르면 비움)
        boolean saved = level < 2;
        int pct = saved ? 100 : d.progPct();
        pv.bar.setProgress(pct);
        pv.pct.setText(saved || !d.get("pct").isEmpty() ? pct + "%" : "");
        long took = d.diagTook();
        pv.time.setText(took >= 0 ? "걸린 시간 " + Report.mmss(took) : "");
        resultBox.removeAllViews();
        resultBox.addView(ui.verdict(d.diagResult(), level), new LinearLayout.LayoutParams(-1, -2));
        String detail = d.diagDetail();
        if (!detail.isEmpty()) resultBox.addView(ui.text(detail, Ui.INFO_TEXT, Ui.TEXT_SUB), ui.lp(-1, -2, Ui.GAP));
        resultBox.setVisibility(View.VISIBLE);
        pv.hint.setVisibility(View.GONE);
    }

    /** 앱이 정한 실패(요청을 쓰지 못함, 서비스를 띄우지 못함, 답이 없음). last가 있으면 마지막으로 받은 단계·%를 둔다 */
    private void fail(String text, Report last) {
        Report d = new Report();
        if (last != null) d.v.putAll(last.v);
        d.v.remove("took");
        d.v.put("state", "error");
        d.v.put("msg", text);
        showEnd(d);
    }

    public void run() {
        if (!visible || finished) return;
        Report d = Report.diagParse(StatusActivity.read(RESULT), id);
        long waited = SystemClock.elapsedRealtime() - started;
        if (d.diagFinal()) showEnd(d);
        else if (d.empty() && waited >= START_TIMEOUT)
            fail("진단 서비스의 시작 응답이 없습니다. HMG-API 상태를 확인한 뒤 다시 눌러 주세요.", null);
        else if (waited >= COLLECT_TIMEOUT)
            fail("완료 결과를 받지 못했습니다. USB를 확인한 뒤 다시 시도해 주세요.", d);
        else showRunning(d);
        if (!finished) handler.postDelayed(this, 1000);
    }

    /** [닫기]: 화면만 닫는다. 수집은 서비스에서 계속되고 결과 화면의 진단 띠가 이어 보인다 */
    @Override public void onClick(View v) { finish(); }

    @Override protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putLong("id", id);
        state.putLong("started", started);
    }

    @Override protected void onResume() {
        super.onResume();
        visible = true;
        run();
    }

    @Override protected void onPause() {
        super.onPause();
        visible = false;
        handler.removeCallbacks(this);
    }

    @Override protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
