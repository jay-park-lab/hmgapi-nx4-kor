package io.github.jayparklab.nx4kor;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;

/**
 * NX4 KOR 관리 앱의 화면. HMG-API 앱의 모드 실행 항목(mod.json provides.launcher)으로 연다. 열릴 때 HMG-API 서비스 "launch"를
 * 불러 bin/status.sh(root)가 상태 파일을 새로 쓰게 하고, 이 화면은 그것을 읽어 판정·요약·상태표를 보여 준다. 판단은 Report에 있다.
 * 설치가 진행 중이면(서비스의 진행 기록 state=run) 먼저 진행 막대(0~100%)와 단계·경과 시간을 보여 준다.
 * 1초마다 다시 읽고, 끝나면(그리고 status.sh가 상태 파일을 새로 쓰면) 결과 화면으로 바뀐다.
 * 설치는 서비스가 하므로 이 화면을 닫아도 계속된다.
 * 모양(색·크기·부품)은 순정 내비 화면에 맞춘 Ui에 있다(#28).
 */
public class StatusActivity extends Activity implements View.OnClickListener, Runnable, android.content.DialogInterface.OnClickListener {
    /** bin/status.sh가 쓰는 파일 (644, 비밀값 없음) */
    static final String STATUS = "/data/local/tmp/nx4-kor-status.txt";
    /** USB 설치기가 쓰는 설치 진행 기록 (644, 비밀값 없음, 형식은 svc/lib.sh PROG) */
    static final String PROG = "/data/local/tmp/nx4-kor-progress.txt";
    static final String BOOT_ID = "/proc/sys/kernel/random/boot_id";
    /** 알림 기록(644, 토스트 대신). 이번 부팅의 줄만 보인다 */
    static final String NOTICE = "/data/local/tmp/nx4-kor-notice.txt";
    /** 2.0.x 서비스(svc/hotspot.sh hint_write)가 쓰던 상태 안내(644, 코드와 시각뿐). 2.1.0에는 쓰는 곳이 없다. 이번 부팅의 것만 보인다 */
    static final String HINT = "/data/local/tmp/nx4-kor-hint.txt";
    /** 알림을 보여 주는 시간(초): 그보다 오래된 안내는 지난 단계의 것이다 */
    static final long NOTICE_SHOW = 1800;
    /** 설치가 끝난 뒤 status.sh가 상태 파일을 다시 쓰기를 기다리는 최대 시간(초). 넘으면 있는 대로 보인다. */
    static final int AFTER_WAIT = 25;
    /** [지금 재부팅] 요청 파일 이름(앱 개인 폴더). root 쪽(svc/lib.sh RBREQ)과 같아야 한다. 앱을 지우면 폴더째 지워진다 */
    static final String RB_NAME = "reboot.req";
    /** root(status.sh --take)가 재부팅 요청을 받지 않았거나 명령이 돌아왔을 때 남기는 결과(id·boot·code, 644) */
    static final String RBRES = "/data/local/tmp/nx4-kor-reboot-result.txt";
    /**
     * 순정 기능 목록 파일 이름(앱 개인 폴더, #82). root 쪽(status.sh FEATF)과 같아야 한다. 이번 부팅 것이면 status.sh가
     * pm list features(Dalvik VM을 새로 띄움)를 부르지 않는다. 꼴은 Report.featText
     */
    static final String FEAT_NAME = "features.txt";
    /**
     * [무선 다시 붙이기] 요청 파일 이름(앱 개인 폴더, #122. 2026-12-05 [동글 켜기]의 dongle.req를 여기에 합침). root 쪽(svc/lib.sh RCREQ)과
     * 같아야 한다. 꼴은 reboot.req와 같다
     */
    static final String RC_NAME = "reconnect.req";
    /**
     * [무선 다시 붙이기] 기다림 기록(앱 개인 폴더, reconnect.req와 같은 꼴). root는 요청을 받자마자 reconnect.req를 지우므로, 화면을 다시
     * 그리거나 다시 열어도 기다림을 이어 가도록 앱이 따로 남긴다. 결과가 오거나 RC_WAIT초가 지나면 지운다(PR #100 리뷰 1)
     */
    static final String RC_WAIT_NAME = "reconnect.wait";
    /** root(svc/reconnect.sh --now, 받지 않으면 status.sh --take)가 남기는 [무선 다시 붙이기] 결과(id·boot·code·way·tool·cp·usb·drv, 644) */
    static final String RCRES = "/data/local/tmp/nx4-kor-reconnect-result.txt";
    /** 뒷좌석 버클 테스트 요청 파일 이름(앱 개인 폴더, #127). root 쪽(svc/lib.sh BTREQ)과 같아야 한다. 꼴은 Report.btLine */
    static final String BT_NAME = "belt.req";

    final Handler handler = new Handler();
    /** 화면 부품(그릴 때마다 지금 화면 크기로 새로 만든다) */
    Ui ui;
    String boot;
    boolean watching;
    /** [지금 재부팅] 바로 위 안내 한 줄(보냄·거절 이유·실패) */
    TextView msgText;
    /** [지금 재부팅] 버튼과 요청을 보낸 때(부팅 뒤 밀리초, 0이면 없음) */
    TextView rebootBtn;
    long rbEl;
    TextView diagBtn;
    /**
     * [무선 다시 붙이기] 버튼(상태 파일이 rc_btn=yes일 때만, #122. 2026-12-05 [동글 켜기]를 합침), 요청을 보낸 때(부팅 뒤 밀리초, 0이면
     * 없음)와 그 id. rcDongle: 동글로 무선을 쓰는 내비(dongle_btn=yes)라 확인 창·보냄 안내가 동글 켜기까지 말함
     */
    TextView reconnectBtn;
    long rcEl, rcId;
    boolean rcDongle;
    /**
     * USB 진단 기록 띠(버튼 위, [지금 재부팅]·[무선 다시 붙이기] 안내 칸과 따로). 진단 화면을 닫아도 진행(%)을 1초마다, 끝나면 결과를 보인다
     * (2026-12-03 사용자 결정). diagWatch: 이 화면에서 진단 화면을 열었거나 이번 부팅의 진단이 도는 것을 봄.
     * diagMsg·diagBg·diagFg: 화면을 다시 그려도 띠를 되살린다(새로 열면 지움)
     */
    TextView diagText;
    boolean diagWatch;
    String diagMsg;
    int diagBg, diagFg;
    /**
     * 화면이 보이는 중(onResume~onPause). 진단 띠는 보일 때만 고친다: 가려진 동안(진단 화면이 앞에 있거나 지도로 나감) 1초마다 읽지
     * 않고, 보이지 않은 결과를 "본 요청"으로 남기지 않는다. 돌아오면 onResume의 diagTick이 띠와 갱신을 다시 건다(PR #134 리뷰 6)
     */
    boolean resumed;
    /**
     * 화면을 다시 그린 뒤(상태 파일이 새로 써짐) 버튼 위에 다시 올릴 마지막 안내 한 칸: [무선 다시 붙이기] 결과(PR #100 리뷰 6)와
     * [지금 재부팅]의 답(리뷰 9). 늦게 온 안내가 앞의 것을 바꾼다
     */
    String reShow;
    int reShowBg, reShowFg;
    /**
     * 띄운 확인 창이 무엇인가(확인 창의 버튼을 이 화면이 받으므로): 1 재부팅, 3 무선 다시 붙이기, 4 USB 진단 기록 모으기, 5 뒷좌석 버클
     * 테스트 고르기(2는 예전 [동글 켜기])
     */
    int dialogFor;
    /**
     * 뒷좌석 버클 테스트(#127, 2026-12-08 사용자 결정: "자세히" 표 맨 아래 줄, 누르면 체결 / 미체결 / 끔을 고르는 창, 재부팅해도 끌 때까지
     * 남음). 그 줄과 값 글, 창에서 고른 자리, 기다리는 요청(보낸 때 부팅 뒤 밀리초, 0이면 없음)과 그 값, 서비스를 부르지 못한 요청의 id
     */
    View btRow;
    TextView btCellText;
    int btChoice;
    long btEl, btId, btNoSend;
    String btWant;
    /** 기다리는 재부팅 요청의 id(요청 파일 첫 칸). 결과 파일과 맞춰 본다 */
    long rbId;
    /** 서비스 req를 부르지 못한 요청의 id(재부팅·무선 다시 붙이기, 0이면 없음). 그 요청은 답을 기다리지 않고 바로 끝낸다(askRoot) */
    long rbNoSend, rcNoSend;
    /**
     * 이어진 install·sysw 거절 기록 파일(앱 폴더, "<boot_id> <처음 거절 부팅 뒤 초> <마지막 거절 부팅 뒤 초>").
     * 파일로 두어 화면을 다시 열어도 이어진다. 앱을 지우면 함께 지워진다
     */
    static final String RB_STUCK_NAME = "reboot-stuck.txt";
    /** 기록 파일을 쓰지 못했을 때 대신 쓰는 화면 안 값(같은 3칸 한 줄, 화면을 다시 열면 사라짐). 있으면 파일보다 먼저 본다 */
    String rbStuckMem;
    long finishedAt;
    Ui.Bar bar;
    TextView pctText, stageText, timeText, noticeText, hintText;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        start();
    }

    /** 화면을 다시 열면(singleTask) 같은 화면을 새 상태로 다시 그린다 */
    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        setIntent(i);
        handler.removeCallbacks(this);
        // 새로 열면 지난 진단 결과 띠는 보이지 않는다(아직 도는 진단은 onResume의 diagTick이 다시 찾음)
        diagWatch = false; diagMsg = null;
        start();
    }

    /**
     * 화면을 열 때 root의 bin/status.sh를 HMG-API 서비스 "launch"(mod.json, start=manual)로 돌린다. hmgapid는 이 앱을
     * 모드의 앱(mod.json apps)으로 알 때만 받는다(종료 코드 0). status.sh는 상태 파일을 새로 쓰고 끝난다(감시자 없음, #82:
     * [지금 재부팅]·[무선 다시 붙이기]는 누를 때 서비스 "req"가 받는다). 부르기 앞에 순정 기능 목록을 넘긴다(writeFeatures).
     * 받았으면 상태 파일이 새로 쓰일 때까지(최대 KICK_WAIT초) 1초마다 보고, 바뀌면 화면을 다시 그린다.
     */
    static final String HMGAPID = "/system/bin/hmgapid";
    static final int KICK_WAIT = 40;
    /** 서비스를 부른 때(부팅 뒤 밀리초, 0이면 아직)와 그때 상태 파일의 수정 시각 */
    long kickEl, kickMtime;

    final Runnable kickWatch = new Runnable() {
        @Override
        public void run() {
            if (isFinishing()) return;
            if (new File(STATUS).lastModified() != kickMtime) {
                handler.removeCallbacks(StatusActivity.this);
                render();
                return;
            }
            if (android.os.SystemClock.elapsedRealtime() - kickEl < KICK_WAIT * 1000L) handler.postDelayed(this, 1000);
        }
    };

    void kickStatus() {
        long el = android.os.SystemClock.elapsedRealtime();
        // 화면을 빠르게 여러 번 열면 한 번만(돌고 있는 status.sh를 service-start가 멈추고 다시 띄우지 않게)
        if (kickEl > 0 && el - kickEl < 10000) return;
        if (!new File(HMGAPID).exists()) return;
        kickEl = el;
        kickMtime = new File(STATUS).lastModified();
        new Thread(new Runnable() {
            @Override
            public void run() {
                String bid = read(BOOT_ID);
                writeFeatures(bid == null ? null : bid.trim());
                if (svcStart("launch") != 0) return;
                handler.post(new Runnable() {
                    @Override
                    public void run() {
                        handler.removeCallbacks(kickWatch);
                        handler.postDelayed(kickWatch, 1000);
                    }
                });
            }
        }).start();
    }

    /** "hmgapid service-start 서비스이름"(name)을 돌리고 종료 코드(돌리지 못하면 -1). 화면 스레드에서 부르지 않는다(hmgapid를 띄우고 기다림) */
    static int svcStart(String name) {
        try {
            Process pr = new ProcessBuilder(HMGAPID, "service-start", name).redirectErrorStream(true).start();
            InputStream in = pr.getInputStream();
            byte[] buf = new byte[256];
            while (in.read(buf) >= 0) { }
            return pr.waitFor();
        } catch (Exception e) {
            return -1;
        }
    }

    /**
     * 순정 기능 목록을 앱 개인 폴더의 features.txt에 이번 부팅 것으로 한 번 남긴다(#82). 이미 이번 부팅 것이면 파일(수 KB)을 한 번
     * 읽어 첫 줄을 보고 끝난다(순정 기능은 부팅 동안 바뀌지 않음). 앱은 이미 떠 있는 PackageManager에 묻고, root의 status.sh는 이것을 읽어
     * pm list features(Dalvik VM을 새로 띄워 1초 남짓)를 부르지 않는다. 화면 스레드 밖에서 부른다
     */
    void writeFeatures(String bootId) {
        File f = new File(getFilesDir(), FEAT_NAME);
        if (Report.featFresh(read(f.getPath()), bootId)) return;
        String[] names;
        try {
            android.content.pm.FeatureInfo[] fi = getPackageManager().getSystemAvailableFeatures();
            names = new String[fi == null ? 0 : fi.length];
            for (int i = 0; i < names.length; i++) names[i] = fi[i].name;
        } catch (Exception e) {
            return;
        }
        String text = Report.featText(bootId, names);
        if (text != null) writeText(f, text);
    }

    /**
     * 요청 파일(reboot.req·reconnect.req)을 쓴 뒤 HMG-API 서비스 "req"(svc/req.sh → status.sh --take, 한 번 돌고 끝남)를 불러
     * root가 받게 한다(#82). 화면 스레드 밖에서 부른다. hmgapid가 있는데 받지 않았으면(종료 코드가 0이 아님) 그 요청(what 1 재부팅,
     * 3 무선 다시 붙이기, id)은 답이 오지 않으므로 다음 1초 확인에서 기다림을 끝낸다. hmgapid가 없으면(에뮬레이터 테스트) 부르지 않고
     * 기다린다(tests/emu/watch.sh가 대신 답함)
     */
    void askRoot(final int what, final long id) {
        if (!new File(HMGAPID).exists()) return;
        new Thread(new Runnable() {
            @Override
            public void run() {
                if (svcStart("req") == 0) return;
                handler.post(new Runnable() {
                    @Override
                    public void run() {
                        if (what == 1) rbNoSend = id;
                        else if (what == 5) btNoSend = id;
                        else rcNoSend = id;
                    }
                });
            }
        }).start();
    }

    void start() {
        kickStatus();
        render();
    }

    void render() {
        String bid = read(BOOT_ID);
        boot = bid == null ? null : bid.trim();
        finishedAt = 0;
        Report p = Report.parse(read(PROG));
        if (p.progRunning(boot, System.currentTimeMillis() / 1000)) {
            showProgress(p);
            watching = true;
            handler.postDelayed(this, 1000);
        } else {
            watching = false;
            showStatus();
        }
    }

    /** 화면이 가려지면 읽기를 멈추고, 다시 보이면 이어서 */
    @Override
    protected void onPause() {
        resumed = false;
        handler.removeCallbacks(this);
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        resumed = true;
        // 진단 화면을 닫고 돌아왔거나 진단이 도는 중에 관리 앱을 열면 진단 띠를 이어 그린다
        boolean diag = !watching && diagTick();
        if (watching || rbEl > 0 || rcEl > 0 || btEl > 0 || diag) {
            handler.removeCallbacks(this);
            handler.postDelayed(this, 1000);
        }
    }

    @Override
    protected void onDestroy() {
        watching = false;
        handler.removeCallbacks(this);
        handler.removeCallbacks(kickWatch);
        super.onDestroy();
    }

    /** 1초마다: 진행 기록을 다시 읽어 막대를 고치고, 끝났으면 결과 화면으로. 결과 화면에서는 재부팅 기다림만 */
    @Override
    public void run() {
        if (!watching) {
            boolean more = false;
            if (rbEl > 0 && rebootTick()) more = true;
            if (rcEl > 0 && reconnectTick()) more = true;
            if (btEl > 0 && beltTick()) more = true;
            // 진단 띠는 화면이 보일 때만(재부팅·다시 붙이기 기다림 때문에 가려진 동안에도 이 갱신이 돌 수 있음, PR #134 리뷰 6)
            if (diagWatch && resumed && diagTick()) more = true;
            if (more) {
                handler.removeCallbacks(this);
                handler.postDelayed(this, 1000);
            }
            return;
        }
        Report p = Report.parse(read(PROG));
        long now = System.currentTimeMillis() / 1000;
        if (p.progRunning(boot, now)) {
            update(p, now);
            handler.postDelayed(this, 1000);
            return;
        }
        // 끝남: status.sh(--wait)가 상태 파일을 새로 쓸 때까지 잠시(최대 AFTER_WAIT초) "결과 정리 중"
        if (finishedAt == 0) finishedAt = now;
        long t = 0;
        try { t = Long.parseLong(p.get("t")); } catch (NumberFormatException e) { t = 0; }
        long st = new File(STATUS).lastModified() / 1000;
        if (st >= t || now - finishedAt >= AFTER_WAIT) {
            watching = false;
            showStatus();
            return;
        }
        if (bar != null) bar.setProgress(100);
        if (pctText != null) pctText.setText("100%");
        if (stageText != null) stageText.setText("끝났습니다. 결과를 정리하는 중입니다…");
        handler.postDelayed(this, 1000);
    }

    /**
     * 설치 진행 화면(본보기: 순정의 화면 전체를 쓰는 안내 화면). 가운데에 제목·단계·막대·%·경과 시간·알림·안내,
     * 아래에 [닫기] 버튼 블록
     */
    void showProgress(Report p) {
        ui = new Ui(this);
        // 설치 중 알림(토스트 대신)은 단계 아래에 최근 것 하나(연노랑 띠). 없으면 숨긴다(update)
        noticeText = ui.band("", Ui.SMALL_TEXT, Ui.NOTICE, Color.BLACK);
        noticeText.setVisibility(View.GONE);
        // 모양은 USB 진단 기록 화면과 함께 쓴다(Ui.progress). [닫기]는 익명 클래스 대신 이 화면이 직접 받는다(onClick의 끝 finish())
        Ui.Progress pv = ui.progress("NX4 KOR " + appVersion() + " 설치 중", noticeText, this);
        stageText = pv.stage;
        stageText.setText(p.get("stage"));
        bar = pv.bar;
        pctText = pv.pct;
        timeText = pv.time;
        // 안내는 두 문장. 10분이 넘으면 "평소보다 오래 걸립니다" 문구로 바꾼다(update)
        hintText = pv.hint;
        hintText.setText(Report.PROGRESS_HINT);

        setContentView(pv.root);
        update(p, System.currentTimeMillis() / 1000);
    }

    void update(Report p, long now) {
        int pct = p.progPct();
        if (bar != null) bar.setProgress(pct);
        if (pctText != null) pctText.setText(pct + "%");
        String step = p.progStep();
        if (stageText != null) stageText.setText(step.isEmpty() ? p.get("stage") : step + " · " + p.get("stage"));
        if (timeText != null) timeText.setText("경과 " + Report.mmss(p.progElapsed(now)));
        if (hintText != null) {
            String slow = p.progSlow(now, Report.upSec(read("/proc/uptime")));
            hintText.setText(slow.isEmpty() ? Report.PROGRESS_HINT : slow);
            hintText.setTextColor(slow.isEmpty() ? Ui.TEXT_SUB : Ui.NOTICE);
        }
        if (noticeText != null) {
            java.util.List<String[]> ns = Report.notices(read(NOTICE), boot, 1, now, NOTICE_SHOW);
            noticeText.setText(ns.isEmpty() ? "" : "알림 " + clock(ns.get(0)[0]) + "  " + ns.get(0)[1]);
            noticeText.setVisibility(ns.isEmpty() ? View.GONE : View.VISIBLE);
        }
    }

    /** 알림 시각(초) → "HH:MM". 읽지 못하면 빈 값 */
    static String clock(String sec) {
        try {
            java.util.Calendar c = java.util.Calendar.getInstance();
            c.setTimeInMillis(Long.parseLong(sec) * 1000L);
            return String.format(java.util.Locale.US, "%02d:%02d", c.get(java.util.Calendar.HOUR_OF_DAY), c.get(java.util.Calendar.MINUTE));
        } catch (Exception e) {
            return "";
        }
    }

    String appVersion() {
        try {
            return getPackageManager().getPackageInfo(getPackageName(), 0).versionName;
        } catch (Exception e) {
            return "";
        }
    }

    /**
     * 결과 화면(본보기: 순정 설정 상세 화면). 위에 제목 줄(가운데 제목만. 닫기는 차 화면 맨 위 시스템 줄의 `<`), 아래는 두 칸이다.
     * 왼쪽(1280): 요약 3줄과 "자세히" 표를 목록 줄로, 맨 아래 정보 줄. 오른쪽(640, 분할 칸): 판정, 지우는 법, 상태 안내, 알림,
     * 버튼 안내, [지금 재부팅]. 설치 결과가 재부팅 필요·실패면 판정을 그 문구로 바꾼다
     */
    void showStatus() {
        // 이 화면에서 보낸 재부팅 기다림: root(status.sh --take)가 reboot.req를 받자마자 지우므로, 다시 그릴 때(상태 파일이 새로 써짐) 파일이 없어도
        // 메모리의 값으로 이어 간다(PR #100 리뷰 8)
        long keepRb = rbEl, keepRbId = rbId;
        bar = null; pctText = null; stageText = null; timeText = null; noticeText = null; hintText = null; rebootBtn = null; rbEl = 0;
        msgText = null; diagText = null; reconnectBtn = null; rcEl = 0;
        btRow = null; btCellText = null;
        Report r = Report.parse(read(STATUS));
        Report p = Report.parse(read(PROG));
        ui = new Ui(this);

        LinearLayout root = ui.screen();
        root.addView(ui.header("NX4 KOR " + r.get("pkgver")), new LinearLayout.LayoutParams(-1, ui.px(Ui.HEAD_H)));
        root.addView(ui.line(Ui.LINE_HEAD), new LinearLayout.LayoutParams(-1, ui.thin()));
        LinearLayout body = new LinearLayout(this);
        body.setOrientation(LinearLayout.HORIZONTAL);
        root.addView(body, new LinearLayout.LayoutParams(-1, 0, 1f));

        // 왼쪽: 차주용 요약 3줄을 위에("설치: 끝남"은 제목 "설치", 설명 "끝남"), 상태표는 "자세히" 아래
        LinearLayout left = ui.vertical();
        body.addView(left, new LinearLayout.LayoutParams(0, -1, Ui.LIST_W));
        LinearLayout list = ui.vertical();
        java.util.List<String> sum = r.summary();
        for (String sl : sum) {
            int i = sl.indexOf(": ");
            ui.addRow(list, i > 0 ? ui.row2(sl.substring(0, i), sl.substring(i + 2)) : ui.row2(sl, null));
        }
        if (!sum.isEmpty()) {
            TextView dt = ui.text("자세히", Ui.SECTION_TEXT, Ui.TEXT_DIM);
            dt.setPadding(ui.px(Ui.PAD_X), ui.px(28), ui.px(Ui.PAD_X), ui.px(8));
            list.addView(dt);
        }
        for (String[] row : r.rows()) ui.addRow(list, ui.row1(row[0], row[1]));
        // 뒷좌석 버클 테스트(#127, 2026-12-08 사용자 결정): 표 맨 아래 줄. 누르면 고르는 창. 켜져 있으면 값을 노란 글자로(재부팅해도
        // 남으므로 잊지 않게). root가 요청을 받지 못하는 내비(nobb)에는 두지 않는다
        if (!r.nobb()) {
            LinearLayout br = ui.row1(Report.BT_TITLE, "");
            btCellText = (TextView) br.getChildAt(1);
            br.setClickable(true);
            br.setOnClickListener(this);
            btRow = br;
            ui.addRow(list, br);
            showBelt();
        }
        left.addView(ui.scroll(list), new LinearLayout.LayoutParams(-1, 0, 1f));
        left.addView(ui.line(Ui.LINE_PANEL), new LinearLayout.LayoutParams(-1, ui.thin()));
        android.util.DisplayMetrics dm = getResources().getDisplayMetrics();
        TextView made = ui.text("확인 " + r.get("made") + " · 앱 " + appVersion() + " · 화면 " + dm.widthPixels + "x" + dm.heightPixels
            + " (밀도 " + dm.density + ")", Ui.FOOT_TEXT, Ui.TEXT_DIM);
        made.setGravity(Gravity.CENTER_VERTICAL);
        made.setSingleLine(true);
        made.setPadding(ui.px(Ui.PAD_X), 0, ui.px(Ui.PAD_X), 0);
        left.addView(made, new LinearLayout.LayoutParams(-1, ui.px(Ui.FOOT_H)));

        body.addView(ui.line(Ui.LINE_PANEL), new LinearLayout.LayoutParams(ui.thin(), -1));

        // 오른쪽(분할 칸)
        LinearLayout right = ui.vertical();
        body.addView(right, new LinearLayout.LayoutParams(0, -1, Ui.PANEL_W));
        LinearLayout info = ui.vertical();
        info.setPadding(ui.px(Ui.PANEL_PAD), ui.px(Ui.PANEL_PAD), ui.px(Ui.PANEL_PAD), ui.px(Ui.GAP));
        // 상태 파일의 판정(status.sh st_verdict)을 쓴다. 판정 문구가 없으면 이번 부팅의 진행 결과(재부팅 필요·실패)가 대신한다.
        // 정상은 순정처럼 표시와 시안 글자만, 확인 필요·문제는 노랑·빨강 띠(Ui.WARN·BAD)
        String pv = r.get("verdict_msg").isEmpty() ? p.progVerdict(boot) : null;
        int lv = pv != null ? p.progLevel() : r.level();
        info.addView(ui.verdict(pv != null ? pv : r.verdict(), lv), new LinearLayout.LayoutParams(-1, -2));
        // "안 됨"으로 끝나면(verdict_end=yes) 지우는 법(회색). 설치 진행 결과가 판정을 대신할 때는 보이지 않는다
        if (pv == null && !r.endHint().isEmpty()) info.addView(ui.text(r.endHint(), Ui.SMALL_TEXT, Ui.TEXT_SUB), ui.lp(-1, -2, Ui.GAP));

        // 서비스가 정한 상태 안내(폰 블루투스 다시 켜기·아이폰 Wi-Fi·설정 바뀜). 화면을 열 때 읽는다. 좋은 소식은 표시만, 할 일은 노란 띠
        for (String[] h : Report.hints(read(HINT), boot, System.currentTimeMillis() / 1000)) {
            String msg = h[1] + (h[2].isEmpty() ? "" : " (" + clock(h[2]) + ")");
            View hv = "0".equals(h[0]) ? ui.marked(msg, Ui.INFO_TEXT, Ui.TEXT) : ui.band(msg, Ui.INFO_TEXT, Ui.WARN, Color.BLACK);
            info.addView(hv, ui.lp(-1, -2, Ui.GAP));
        }

        // 알림(토스트 대신, 연노랑 띠): 이번 부팅의 최근 3개, 새것이 위. 진행이 끝난 시각보다 앞선 알림(지난 단계의 "재부팅하지 마세요" 등)은 숨긴다
        for (String[] n: Report.notices(read(NOTICE), boot, 3, System.currentTimeMillis() / 1000, NOTICE_SHOW, p.progEndedAt(boot))) {
            info.addView(ui.band("알림 " + clock(n[0]) + "  " + n[1], Ui.SMALL_TEXT, Ui.NOTICE, Color.BLACK), ui.lp(-1, -2, Ui.GAP));
        }
        right.addView(ui.scroll(info), new LinearLayout.LayoutParams(-1, 0, 1f));

        // 버튼을 누른 뒤의 안내(보냄·거절 이유·실패). 버튼 바로 위에 둔다. 위 목록이 넘쳐도 맨 아래 띠와 붙어 한 덩어리로
        // 보이지 않게 위에도 틈을 둔다(목록의 아래 여백은 스크롤 안에 있어 넘치면 밀려난다, PR #34 리뷰 1)
        // USB 진단 기록 띠: 진단이 돌거나 방금 끝났을 때만(diagTick). 재부팅·다시 붙이기 안내와 서로 덮지 않게 따로 두고 그 위에 놓는다
        diagText = ui.band("", Ui.INFO_TEXT, Ui.MSG_BG, Color.WHITE);
        diagText.setVisibility(View.GONE);
        LinearLayout.LayoutParams dp = new LinearLayout.LayoutParams(-1, -2);
        dp.setMargins(ui.px(Ui.PANEL_PAD), ui.px(Ui.GAP), ui.px(Ui.PANEL_PAD), ui.px(Ui.GAP));
        right.addView(diagText, dp);

        msgText = ui.band("", Ui.INFO_TEXT, Ui.MSG_BG, Color.WHITE);
        msgText.setVisibility(View.GONE);
        LinearLayout.LayoutParams mp = new LinearLayout.LayoutParams(-1, -2);
        mp.setMargins(ui.px(Ui.PANEL_PAD), ui.px(Ui.GAP), ui.px(Ui.PANEL_PAD), ui.px(Ui.GAP));
        right.addView(msgText, mp);
        if (diagMsg != null) setDiag(diagMsg, diagBg, diagFg);
        // 진단을 지켜보던 중에 다시 그리면(상태 파일이 새로 쓰여 kickWatch가 1초 갱신을 지운 뒤 등) 갱신을 다시 건다.
        // 걸지 않으면 띠가 "모으는 중 N%"에 멈추고 끝나도 바뀌지 않는다(PR #134 리뷰 1). 가려진 동안에는 걸지 않는다(리뷰 6)
        if (diagWatch && resumed) {
            handler.removeCallbacks(this);
            handler.postDelayed(this, 1000);
        }

        diagBtn = ui.button("USB 진단 기록 모으기", false, this);
        right.addView(diagBtn, new LinearLayout.LayoutParams(-1, ui.px(Ui.BTN_H)));

        long el = android.os.SystemClock.elapsedRealtime();
        // [무선 다시 붙이기](#122, 2026-12-04 사용자 결정)는 공식 무선 모드가 프로젝션 AP를 요청한 내비와 동글로 무선을 쓰는 내비에서
        // [지금 재부팅] 바로 위에 둔다(보조 버튼. 재부팅 전에 먼저 해 볼 것). 예전 [동글 켜기](#60)는 2026-12-05 사용자 결정으로 여기에
        // 합쳤다: 누른 때 root가 동글 켜기와 블루투스·AP 껐다 켜기 중 고른다. 버튼은 많아야 셋
        rcDongle = r.dongleCar();
        if (r.reconnectButton()) {
            reconnectBtn = ui.button("무선 다시 붙이기", false, this);
            right.addView(reconnectBtn, new LinearLayout.LayoutParams(-1, ui.px(Ui.BTN_H)));
        }

        // [지금 재부팅]은 늘 둔다(오른쪽 칸 아래 주 버튼 블록). 누르면 확인 창을 띄우고(운행 중에도 막지 않음), root가 설치 중·마무리 중이면 거절한다.
        // busybox를 실행하지 못한 내비(nobb)는 status.sh --take가 요청을 받지 못하고 끝나므로 버튼이 없다.
        if (!r.nobb()) {
            rebootBtn = ui.button("지금 재부팅", true, this);
            right.addView(rebootBtn, new LinearLayout.LayoutParams(-1, ui.px(Ui.BTN_H)));
        }

        // 화면을 다시 그릴 때 남은 재부팅 요청: 이번 부팅·RB_WAIT초 안이면 기다림을 이어 보이고, 아니면 지운다
        // (뒤에 다른 버튼이 부른 서비스 req가 늦게 받아 예고 없이 재부팅하지 않게. root도 40초 넘은 요청은 받지 않는다)
        File rbf = new File(getFilesDir(), RB_NAME);
        long[] rbq = Report.rbParse(read(rbf.getPath()), boot);
        if (rbq == null && keepRb > 0) rbq = new long[] { keepRbId, keepRb };
        if (rbq != null && rebootBtn != null && el >= rbq[1] && (el - rbq[1]) / 1000 < Report.RB_WAIT) {
            rbEl = rbq[1]; rbId = rbq[0];
            rebootBtn.setEnabled(false);
            showMsg(Report.RB_SENT, Ui.MSG_BG, Color.WHITE);
            handler.removeCallbacks(this);
            handler.postDelayed(this, 1000);
        } else if (rbf.exists()) {
            try { rbf.delete(); } catch (Exception ignored) { }
        }
        // 남은 [무선 다시 붙이기] 기다림(reconnect.wait): 이번 부팅·RC_WAIT초 안이면 이어 보이고, 아니면 지운다. reconnect.req는 root가
        // 받자마자 지우므로 기다림은 앱의 reconnect.wait로 되살린다(PR #100 리뷰 1). 재부팅 기다림 안내가 있으면 그 안내를 덮지 않는다.
        // 버튼이 없으면(도는 중에 상태가 바뀌어 숨음) 기다림을 지운다
        File rcw = new File(getFilesDir(), RC_WAIT_NAME);
        long[] rcq = Report.rbParse(read(rcw.getPath()), boot);
        if (rcq != null && reconnectBtn != null && el >= rcq[1] && (el - rcq[1]) / 1000 < Report.RC_WAIT) {
            rcEl = rcq[1]; rcId = rcq[0];
            if (rbEl == 0) showMsg(rcDongle ? Report.RC_SENT_DG : Report.RC_SENT, Ui.MSG_BG, Color.WHITE);
            handler.removeCallbacks(this);
            handler.postDelayed(this, 1000);
        } else if (rcw.exists()) {
            try { rcw.delete(); } catch (Exception ignored) { }
        }
        syncButtons();
        // 뒷좌석 버클 테스트를 바꾸는 중에 다시 그렸으면(상태 파일이 새로 써짐) 기다림을 이어 간다(kickWatch가 1초 갱신을 지움)
        if (btEl > 0) {
            handler.removeCallbacks(this);
            handler.postDelayed(this, 1000);
        }
        // 방금 받은 [무선 다시 붙이기] 결과나 재부팅 답 안내(reconnectTick·rebootTick): 상태를 새로 읽어 다시 그린
        // 화면에 한 번 다시 올린다(PR #100 리뷰 6·9)
        if (reShow != null) {
            if (rbEl == 0 && rcEl == 0) showMsg(reShow, reShowBg, reShowFg);
            reShow = null;
        }
        setContentView(root);
    }

    @Override
    public void onClick(View v) {
        if (v == btRow) {
            if (btEl > 0) return;   // 바꾸는 중
            dialogFor = 5;
            btChoice = Report.btIndex(Report.btValue(read(Report.BT_FILE)));
            new android.app.AlertDialog.Builder(this)
                .setTitle(Report.BT_TITLE)
                .setSingleChoiceItems(Report.BT_ITEMS, btChoice, this)
                .setPositiveButton("바꾸기", this)
                .setNegativeButton("취소", this)
                .show();
            return;
        }
        if (v == diagBtn) {
            // 진단 화면이 새로 모으지 않고 이어 보일 요청(도는 중이거나 아직 보지 않은 결과)이면 묻지 않고 연다.
            // 그 밖은 먼저 묻는다(2026-12-07 사용자 결정)
            if (diagResumes()) {
                openDiag();
                return;
            }
            dialogFor = 4;
            new android.app.AlertDialog.Builder(this)
                .setTitle("USB 진단 기록 모으기")
                .setMessage(Report.DIAG_CONFIRM)
                .setPositiveButton("모으기", this)
                .setNegativeButton("취소", this)
                .show();
            return;
        }
        if (v == rebootBtn) {
            // 확인 창. 익명 클래스 대신 이 화면이 직접 받는다(JDK 21 + d8 8.2가 익명 클래스에서 멈춤)
            dialogFor = 1;
            new android.app.AlertDialog.Builder(this)
                .setTitle("지금 재부팅")
                .setMessage(Report.RB_CONFIRM)
                .setPositiveButton("재부팅", this)
                .setNegativeButton("취소", this)
                .show();
            return;
        }
        if (v == reconnectBtn) {
            dialogFor = 3;
            new android.app.AlertDialog.Builder(this)
                .setTitle("무선 다시 붙이기")
                .setMessage(rcDongle ? Report.RC_CONFIRM_DG : Report.RC_CONFIRM)
                .setPositiveButton("다시 붙이기", this)
                .setNegativeButton("취소", this)
                .show();
            return;
        }
        finish();
    }

    /** 확인 창의 버튼: 띄운 창에 따라 재부팅·무선 다시 붙이기를 요청한다(취소는 닫기만) */
    @Override
    public void onClick(android.content.DialogInterface d, int which) {
        // 뒷좌석 버클 테스트 창의 항목을 누름: 고른 자리만 두고 창은 열어 둔다([바꾸기]로 보냄)
        if (dialogFor == 5 && which >= 0) {
            btChoice = which;
            return;
        }
        d.dismiss();
        if (which != android.content.DialogInterface.BUTTON_POSITIVE) return;
        if (dialogFor == 5) requestBelt(Report.BT_VALUES[Math.max(0, Math.min(btChoice, Report.BT_VALUES.length - 1))]);
        else if (dialogFor == 4) openDiag();
        else if (dialogFor == 3) requestReconnect();
        else requestReboot();
    }

    /** 진단 화면을 연다. 닫고 돌아오면 진단 띠로 진행·결과를 이어 보인다(onResume → diagTick) */
    void openDiag() {
        diagWatch = true;
        startActivity(new Intent(this, DiagActivity.class));
    }

    /**
     * 버튼을 누르면 진단 화면이 새로 모으지 않고 요청을 이어 보이는가. DiagActivity.onCreate와 같은 함수(Report.diagResumeId)로
     * 정한다: 결과를 본 요청이 아니고, 끝난 결과가 있거나(지도로 나간 사이 끝남, 그대로 시동을 끈 지난 부팅 것 포함) 이번 부팅에 아직
     * 도는 중이면 true(PR #151 리뷰 1)
     */
    boolean diagResumes() {
        String req = read(new File(getFilesDir(), DiagActivity.REQ_NAME).getPath());
        return Report.diagResumeId(req, boot == null ? "unknown" : boot, DiagActivity.shownId(this),
            read(DiagActivity.RESULT), android.os.SystemClock.elapsedRealtime(),
            DiagActivity.START_TIMEOUT, DiagActivity.COLLECT_TIMEOUT) > 0;
    }

    /** 표 줄의 값: 바꾸는 중이면 그렇다고, 아니면 공개 파일의 지금 값(켜져 있으면 노란 글자) */
    void showBelt() {
        if (btCellText == null) return;
        if (btEl > 0) {
            btCellText.setText(Report.BT_SENDING);
            btCellText.setTextColor(Ui.TEXT_SUB);
            return;
        }
        String v = Report.btValue(read(Report.BT_FILE));
        btCellText.setText(Report.btCell(v));
        btCellText.setTextColor("off".equals(v) ? Ui.TEXT_SUB : Ui.WARN);
    }

    /**
     * 뒷좌석 버클 테스트 값(1·0·off)을 바꾼다(#127): 앱은 belt.req를 쓰고 서비스 req를 부른다(askRoot). root(status.sh --take)가
     * 공개 파일에 값을 쓰고 훅에 방송을 보낸다. 바뀌기를 기다리는 동안 줄은 "바꾸는 중"
     */
    void requestBelt(String value) {
        if (btEl > 0) return;
        long el = android.os.SystemClock.elapsedRealtime();
        if (!writeText(new File(getFilesDir(), BT_NAME), Report.btLine(el, boot, value))) {
            showMsg(Report.BT_WRITE_FAILED, Ui.WARN, Color.BLACK);
            return;
        }
        btEl = el; btId = el; btWant = value; btNoSend = 0;
        showBelt();
        askRoot(5, el);
        handler.removeCallbacks(this);
        handler.postDelayed(this, 1000);
    }

    /** 뒷좌석 버클 테스트 기다림. 더 기다려야 하면 true. 공개 파일의 id가 내 요청이 되면 바뀜, BT_WAIT초가 지나면 바꾸지 못함 */
    boolean beltTick() {
        long el = android.os.SystemClock.elapsedRealtime();
        if (el < btEl) btEl = el;
        boolean done = Report.btId(read(Report.BT_FILE)) == btId;
        if (!done && btNoSend != btId && (el - btEl) / 1000 < Report.BT_WAIT) return true;
        btEl = 0; btNoSend = 0;
        try { new File(getFilesDir(), BT_NAME).delete(); } catch (Exception ignored) { }
        showBelt();
        // 재부팅·다시 붙이기 기다림 안내는 덮지 않는다
        if (rbEl == 0 && rcEl == 0) {
            if (done) showMsg(Report.btDone(btWant), Ui.MSG_BG, Color.WHITE);
            else showMsg(Report.BT_FAILED, Ui.WARN, Color.BLACK);
        }
        return false;
    }

    /** [무선 다시 붙이기]: 결과를 기다리는 동안 버튼을 막는다(무선 연결용 Wi-Fi를 껐다 켜거나 동글을 켬) */
    void syncButtons() {
        if (reconnectBtn != null) reconnectBtn.setEnabled(rcEl == 0);
    }

    /**
     * [무선 다시 붙이기](#122): 앱은 reconnect.req를 쓰고 서비스 req를 부른다(askRoot). root(status.sh --take)가 받아
     * svc/reconnect.sh --now를 띄우고(동글 쪽이 서지 않았으면 동글을 켜고, 그 밖이면 블루투스와 무선 연결용 Wi-Fi를 껐다 켠 뒤 폰이
     * 다시 붙는지 봄) 그것이 결과를 RCRES에 남긴다
     */
    void requestReconnect() {
        if (rcEl > 0) return;
        long el = android.os.SystemClock.elapsedRealtime();
        String line = Report.rbLine(el, boot);
        // 기다림 기록을 먼저 쓴다(root가 요청을 받아 지운 뒤에도 화면이 기다림을 이어 가게)
        if (!writeText(new File(getFilesDir(), RC_WAIT_NAME), line) || !writeText(new File(getFilesDir(), RC_NAME), line)) {
            try { new File(getFilesDir(), RC_WAIT_NAME).delete(); } catch (Exception ignored) { }
            showMsg(Report.RC_WRITE_FAILED, Ui.WARN, Color.BLACK);
            return;
        }
        rcEl = el; rcId = el; rcNoSend = 0;
        syncButtons();
        showMsg(rcDongle ? Report.RC_SENT_DG : Report.RC_SENT, Ui.MSG_BG, Color.WHITE);
        askRoot(3, el);
        handler.removeCallbacks(this);
        handler.postDelayed(this, 1000);
    }

    /** [무선 다시 붙이기] 결과 기다림. 더 기다려야 하면 true. 결과가 오거나 RC_WAIT초가 지나면 안내를 보이고 상태를 다시 읽는다 */
    boolean reconnectTick() {
        long el = android.os.SystemClock.elapsedRealtime();
        if (el < rcEl) rcEl = el;
        Report res = Report.parse(read(RCRES));
        String ans = Report.rcAnswer(res, boot, rcId);
        // 서비스 req를 부르지 못한 요청이면(askRoot) 답이 오지 않으므로 기다리지 않는다
        if (ans == null && rcNoSend != rcId && (el - rcEl) / 1000 < Report.RC_WAIT) return true;
        rcEl = 0; rcNoSend = 0;
        try { new File(getFilesDir(), RC_NAME).delete(); } catch (Exception ignored) { }
        try { new File(getFilesDir(), RC_WAIT_NAME).delete(); } catch (Exception ignored) { }
        syncButtons();
        // 재부팅 기다림 중이면 그 안내를 덮지 않는다
        if (rbEl > 0) return false;
        if (ans == null) { reShow = Report.RC_TIMEOUT; reShowBg = Ui.WARN; reShowFg = Color.BLACK; }
        else if (Report.rcGood(res)) { reShow = ans; reShowBg = Ui.MSG_BG; reShowFg = Color.WHITE; }
        else { reShow = ans; reShowBg = Ui.WARN; reShowFg = Color.BLACK; }
        showMsg(reShow, reShowBg, reShowFg);
        // busy(다른 다시 붙이기·동글 작업이 돎)·old·bad(root가 받지 않음)는 상태 파일을 새로 쓰지 않고 답한다(PR #113 리뷰 4)
        String c = res.get("code").trim();
        if (ans != null && !"busy".equals(c) && !"old".equals(c) && !"bad".equals(c)) {
            // 판정 띠와 표(AP·연결 수·동글 칸)를 결과에 맞춘다. root(svc/reconnect.sh --now)가 결과를 쓰기 바로 앞에 상태 파일을 새로
            // 썼으므로 그것을 다시 읽어 그리고, showStatus가 이 안내를 다시 올린다(#111. 예전에는 hmgapid로 새로 쓰게 하고 바뀌기를
            // 기다렸는데, 띠가 "꺼져 있습니다"로 남은 일이 있었음, PR #100 리뷰 6)
            showStatus();
        } else {
            // 답이 없거나(시간 초과) 상태를 새로 쓰지 않는 답이면 hmgapid로 새로 쓰게 하고 바뀌면 다시 그린다
            kickEl = 0;
            kickStatus();
        }
        return false;
    }

    /**
     * 앱은 reboot.req를 쓰고 서비스 req를 부른다(askRoot). root(status.sh --take)가 막는 조건(설치 중·설치 마무리·시스템 영역을
     * 바꾸는 작업·HMG-API 부팅 보호·다른 부팅·40초 지남)을 다시 보고 재부팅한다. RB_WAIT초 뒤에도 이 화면이 살아 있으면(또는 서비스를
     * 부르지 못했으면 바로) 재부팅하지 못한 것으로 알린다.
     */
    void requestReboot() {
        long el = android.os.SystemClock.elapsedRealtime();
        if (!writeText(new File(getFilesDir(), RB_NAME), Report.rbLine(el, boot))) {
            showMsg(Report.RB_WRITE_FAILED, Ui.BAD, Color.WHITE);
            return;
        }
        rbEl = el; rbId = el; rbNoSend = 0;
        if (rebootBtn != null) rebootBtn.setEnabled(false);
        showMsg(Report.RB_SENT, Ui.MSG_BG, Color.WHITE);
        askRoot(1, el);
        handler.removeCallbacks(this);
        handler.postDelayed(this, 1000);
    }

    /** 재부팅 기다림. 더 기다려야 하면 true */
    boolean rebootTick() {
        long el = android.os.SystemClock.elapsedRealtime();
        if (el < rbEl) rbEl = el;
        // root가 받지 않았다고 답했으면(설치 마무리 중 등) RB_WAIT초를 기다리지 않고 그 이유에 맞게 알린다
        Report res = Report.parse(read(RBRES));
        File sf = new File(getFilesDir(), RB_STUCK_NAME);
        long nowS = el / 1000;
        // 화면 안 값이 있으면(파일 쓰기가 실패했던 경우) 그것이 가장 새 값이다
        String st = rbStuckMem != null ? rbStuckMem : read(sf.getPath());
        long since = Report.stuckSince(st, boot, nowS);
        String ans = Report.rbAnswer(res, boot, rbId, since, nowS);
        // 서비스 req를 부르지 못한 요청이면(askRoot) 답이 오지 않으므로 기다리지 않는다(RESET 안내)
        if (ans == null && rbNoSend != rbId && (el - rbEl) / 1000 < Report.RB_WAIT) return true;
        rbNoSend = 0;
        // 답이 install·sysw 거절이면 처음 거절 시각(없으면 지금)과 이번 거절 시각을 남기고, 다른 답·답 없음이면 지운다.
        // 파일을 쓰지 못하면 화면 안 값으로 대신한다. guard(시간이 지나면 풀림)는 기록을 만들지도 지우지도 않는다
        if (ans != null && Report.rbStuckCode(res)) {
            String line = Report.stuckLine(boot, since < 0 ? nowS : since, nowS);
            if (writeText(sf, line)) rbStuckMem = null;
            else {
                // 쓰지 못했으면 옛 파일이 다음에 앞서지 않게 지우고 화면 안 값으로 이어 간다
                rbStuckMem = line;
                try { sf.delete(); } catch (Exception ignored) { }
            }
        } else if (!"guard".equals(res.get("code").trim()) || ans == null) {
            rbStuckMem = null;
            try { sf.delete(); } catch (Exception ignored) { }
        }
        rbEl = 0;
        try { new File(getFilesDir(), RB_NAME).delete(); } catch (Exception ignored) { }
        // 아무도 답하지 않았으면(재부팅 명령이 끝나지 않음·서비스를 부르지 못함) RESET 안내
        if (ans == null) ans = Report.RB_FAILED;
        reShow = ans;
        if (Report.RB_FAILED.equals(ans)) { reShowBg = Ui.BAD; reShowFg = Color.WHITE; }
        else { reShowBg = Ui.WARN; reShowFg = Color.BLACK; }
        // 늦게 오는 다시 그리기(동글 결과 뒤 상태 새로 쓰기)가 이 답을 지우고 동글 안내를 다시 올리지 않게, 다시 올릴 안내를 이 답으로 바꾼다(리뷰 9)
        showMsg(reShow, reShowBg, reShowFg);
        if (rebootBtn != null) rebootBtn.setEnabled(true);
        return false;
    }

    /**
     * USB 진단 기록 띠(2026-12-03 사용자 결정: 진단 화면을 닫아도 결과 화면에 알림). 이번 부팅의 진단 요청(DiagActivity.request)과
     * 결과(Report.diagParse)를 읽어, 도는 중이면 "모으는 중 N%"를, 끝났으면 결과(저장함·일부만 중립 상자/노란 띠, 실패 빨간 띠)를 띠에 둔다.
     * 이 화면에서 진단 화면을 열었거나(diagWatch) 진단이 도는 동안만 보인다. 답 없이 시간이 지났으면 띠를 거둔다(진단 화면을 다시 열면
     * 그쪽이 알림). 더 볼 것(도는 중)이면 true
     */
    boolean diagTick() {
        long[] q = DiagActivity.request(getFilesDir(), boot);
        if (q == null) {
            // 요청이 없어짐(서비스를 띄우지 못해 진단 화면이 거둠): 띄워 둔 띠도 거둔다
            if (diagMsg != null) setDiag(null, 0, 0);
            diagWatch = false;
            return false;
        }
        Report d = Report.diagParse(read(DiagActivity.RESULT), q[0]);
        long el = android.os.SystemClock.elapsedRealtime();
        boolean live = !d.diagFinal() && Report.diagPending(boot, boot, q[1], el,
            d.empty() ? DiagActivity.START_TIMEOUT : DiagActivity.COLLECT_TIMEOUT);
        if (live) diagWatch = true;
        if (!diagWatch) return false;
        if (live) {
            setDiag(d.diagLine(), Ui.MSG_BG, Color.WHITE);
            return true;
        }
        diagWatch = false;
        if (!d.diagFinal()) {
            setDiag(null, 0, 0);
            return false;
        }
        int lv = d.diagLevel();
        setDiag(d.diagLine(), lv == 0 ? Ui.MSG_BG : lv == 1 ? Ui.WARN : Ui.BAD, lv == 1 ? Color.BLACK : Color.WHITE);
        // 띠로 결과를 보였으니 본 요청으로 남긴다: 버튼을 다시 누르면 지난 끝 화면이 아니라 새로 모은다(PR #134 리뷰 2)
        DiagActivity.markShown(this, q[0]);
        return false;
    }

    /** 진단 띠의 글·바탕·글자색(msg가 null이면 숨김). 다시 그릴 때 되살리게 값도 둔다 */
    void setDiag(String msg, int bg, int fg) {
        diagMsg = msg; diagBg = bg; diagFg = fg;
        if (diagText == null || ui == null) return;
        if (msg == null) {
            diagText.setVisibility(View.GONE);
            return;
        }
        diagText.setText(msg);
        diagText.setBackground(ui.box(bg));
        diagText.setTextColor(fg);
        diagText.setVisibility(View.VISIBLE);
    }

    /** 앱 폴더의 작은 파일 쓰기(임시 파일 → 이름 바꾸기: root 쪽이 반쯤 쓴 파일을 읽지 않게). 실패하면 아무것도 남기지 않고 false */
    static boolean writeText(File f, String text) {
        File tmp = new File(f.getPath() + ".tmp");
        java.io.FileOutputStream out = null;
        boolean ok = false;
        try {
            out = new java.io.FileOutputStream(tmp);
            out.write(text.getBytes("UTF-8"));
            out.close();
            out = null;
            ok = tmp.renameTo(f);
        } catch (Exception e) {
            ok = false;
        } finally {
            if (out != null) try { out.close(); } catch (Exception ignored) { }
        }
        if (!ok) tmp.delete();
        return ok;
    }

    /** 버튼 위 안내 한 줄(바탕색·글자색). 보냄은 중립 상자(Ui.MSG_BG), 거절·실패는 노랑·빨강 띠 */
    void showMsg(String msg, int bg, int fg) {
        if (msgText == null || ui == null) return;
        msgText.setText(msg);
        msgText.setBackground(ui.box(bg));
        msgText.setTextColor(fg);
        msgText.setVisibility(View.VISIBLE);
    }

    static String read(String path) {
        InputStream in = null;
        try {
            in = new FileInputStream(path);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
            return out.toString("UTF-8");
        } catch (Exception e) {
            return null;
        } finally {
            if (in != null) try { in.close(); } catch (Exception ignored) { }
        }
    }

}
