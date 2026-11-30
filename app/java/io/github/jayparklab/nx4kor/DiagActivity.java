package io.github.jayparklab.nx4kor;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.os.Bundle;
import android.os.Handler;

import java.io.File;

/** The manual diag service owns collection; this screen may be closed and reopened. */
public class DiagActivity extends Activity implements Runnable, DialogInterface.OnClickListener {
    private static final String RESULT = "/data/hmgapi/public/nx4-kor-diag.txt";
    private static final long START_TIMEOUT = 15000L;
    private static final long COLLECT_TIMEOUT = 600000L;
    private final Handler handler = new Handler();
    private AlertDialog dialog;
    private long id;
    private boolean finished;
    private boolean visible;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        dialog = new AlertDialog.Builder(this).setTitle("USB 진단 기록")
            .setMessage("진단 수집을 시작하고 있습니다.")
            .setPositiveButton("닫기", this).create();
        dialog.setOnCancelListener(new DialogInterface.OnCancelListener() {
            public void onCancel(DialogInterface ignored) { finish(); }
        });
        dialog.show();
        if (state != null) {
            id = state.getLong("id");
            return;
        }
        File request = new File(getFilesDir(), "diag.req");
        String pending = StatusActivity.read(request.getPath());
        if (pending != null) {
            try { id = Long.parseLong(pending.trim()); } catch (NumberFormatException ignored) { }
        }
        String previous = result();
        long age = System.currentTimeMillis() - id;
        if (id > 0 && id != getPreferences(MODE_PRIVATE).getLong("shown", 0)) {
            if (previous.startsWith("done ") || previous.startsWith("error ")) return;
            if (age >= 0 && age < (previous.isEmpty() ? START_TIMEOUT : COLLECT_TIMEOUT)) return;
        }
        id = System.currentTimeMillis();
        if (!StatusActivity.writeText(request, id + "\n")) {
            message("진단 요청을 저장하지 못했습니다. 다시 시도해 주세요.", true);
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
                        message("진단 서비스를 시작하지 못했습니다. HMG-API 상태를 확인한 뒤 다시 눌러 주세요.", true);
                    }
                });
            }
        }).start();
    }

    private String result() {
        String text = StatusActivity.read(RESULT);
        String prefix = id + " ";
        return text != null && text.startsWith(prefix) ? text.substring(prefix.length()).trim() : "";
    }

    private void message(String text, boolean done) {
        if (isFinishing() || isDestroyed()) return;
        finished = done;
        if (done && visible) getPreferences(MODE_PRIVATE).edit().putLong("shown", id).apply();
        dialog.setMessage(text);
    }

    public void run() {
        if (!visible || finished) return;
        String text = result();
        if (text.startsWith("done ")) message("USB에 저장했습니다.\n" + text.substring(5), true);
        else if (text.startsWith("error ")) message(text.substring(6), true);
        else if (text.isEmpty() && System.currentTimeMillis() - id >= START_TIMEOUT)
            message("진단 서비스의 시작 응답이 없습니다. HMG-API 상태를 확인한 뒤 다시 눌러 주세요.", true);
        else if (System.currentTimeMillis() - id >= COLLECT_TIMEOUT)
            message("완료 결과를 받지 못했습니다. USB를 확인한 뒤 다시 시도해 주세요.", true);
        else if (text.startsWith("running ")) message(text.substring(8), false);
        if (!finished) handler.postDelayed(this, 1000);
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putLong("id", id);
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
        dialog.dismiss();
        super.onDestroy();
    }

    public void onClick(DialogInterface ignored, int which) { finish(); }
}
