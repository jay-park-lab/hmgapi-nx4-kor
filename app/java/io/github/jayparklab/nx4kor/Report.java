package io.github.jayparklab.nx4kor;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 상태 파일(bin/status.sh가 root로 쓰는 key=value 줄)을 읽어 화면에 보일 줄을 만든다.
 * 안드로이드 클래스를 쓰지 않아 PC에서 시험할 수 있다(tests/ReportTest.java).
 * 상태 파일에는 SSID, 비밀번호, 휴대폰 이름, MAC, IP가 없다. 이 클래스도 그런 값을 만들지 않는다.
 * 판정(verdict·verdict_lv·verdict_msg·verdict_end)과 요약(s1~s3)은 status.sh(st_verdict) 한 곳에서 정하고, 앱은 그대로 보인다.
 */
final class Report {
    static boolean diagPending(String requestBoot, String currentBoot, long start, long now, long timeout) {
        return requestBoot.equals(currentBoot) && start >= 0 && now >= start && now - start < timeout;
    }

    /**
     * 진단 화면이 새로 모으지 않고 이어 보일 요청 id, 없으면 0. 진단 화면(DiagActivity.onCreate)과 결과 화면의 확인 창 판단
     * (StatusActivity.diagResumes)이 함께 쓴다(PR #151 리뷰 1: 두 곳이 따로 판단하면 지난 부팅의 끝난 결과에서 어긋남).
     * 결과를 본 요청(shown)이 아닐 때만 이어 보인다. 끝난 결과가 있으면 어느 부팅의 요청이든 그 끝 화면을, 아니면 이번 부팅에
     * 기다릴 시간(결과가 아직 없으면 startTimeout, 있으면 collectTimeout) 안의 요청을, 앞 판이 쓴 요청(id 한 줄)이면 아직 도는 것을 보인다.
     * request는 diag.req("<id>\n<boot_id> <요청한 때>"), result는 결과 파일 그대로
     */
    static long diagResumeId(String request, String boot, long shown, String result, long now,
                             long startTimeout, long collectTimeout) {
        if (request == null) return 0;
        String[] p = request.trim().split("\\s+");
        long id, start = -1;
        try {
            id = Long.parseLong(p[0]);
            if (p.length == 3) start = Long.parseLong(p[2]);
        } catch (NumberFormatException e) {
            return 0;
        }
        if (id <= 0 || id == shown) return 0;
        Report d = diagParse(result, id);
        if (d.diagFinal()) return id;
        if (p.length == 3) return diagPending(p[1], boot, start, now, d.empty() ? startTimeout : collectTimeout) ? id : 0;
        return p.length == 1 && d.diagRunning() ? id : 0;
    }

    // --- USB 진단 기록 결과(/data/hmgapi/public/nx4-kor-diag.txt, mod/svc/diag.sh publish) ---
    // 첫 줄 "<요청 id> <running|done|partial|error> <글>"(done·partial의 글은 저장한 폴더). 2026-12-03부터 그 아래에 pct=, step=N/M,
    // took=<초>가 붙는다. 진단 화면을 설치 진행 화면처럼 그리고(DiagActivity), 결과 화면 버튼 위 안내 칸에 보인다(StatusActivity).
    // 진행 값은 설치 진행 기록과 같은 키라 progPct·progStep을 그대로 쓴다

    /** 진단 결과 파일을 읽는다. 요청 id가 다르거나 없으면 빈 Report. 키: state, msg, 그리고 있으면 pct·step·took */
    static Report diagParse(String text, long id) {
        Report r = new Report();
        if (text == null || id <= 0) return r;
        String[] lines = text.split("\n");
        String first = lines[0].trim(), prefix = id + " ";
        if (!first.startsWith(prefix)) return r;
        String rest = first.substring(prefix.length()).trim();
        int sp = rest.indexOf(' ');
        r.v.put("state", sp < 0 ? rest : rest.substring(0, sp));
        r.v.put("msg", sp < 0 ? "" : rest.substring(sp + 1).trim());
        for (int i = 1; i < lines.length; i++) {
            int e = lines[i].indexOf('=');
            if (e <= 0) continue;
            String k = lines[i].substring(0, e).trim();
            if ("pct".equals(k) || "step".equals(k) || "took".equals(k)) r.v.put(k, lines[i].substring(e + 1).trim());
        }
        return r;
    }

    boolean diagRunning() { return "running".equals(get("state")); }

    /** 끝났는가(저장함·일부 저장함·실패) */
    boolean diagFinal() {
        String s = get("state");
        return "done".equals(s) || "partial".equals(s) || "error".equals(s);
    }

    /** 0: 저장함(시안 표시), 1: 일부만 저장함(노란 띠), 2: 실패(빨간 띠) */
    int diagLevel() {
        String s = get("state");
        return "done".equals(s) ? 0 : "partial".equals(s) ? 1 : 2;
    }

    /** 걸린 시간(초, diag.sh가 부팅 뒤 초로 잼). 없거나 깨졌으면 -1 */
    long diagTook() {
        try {
            long t = Long.parseLong(get("took"));
            return t >= 0 ? t : -1;
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    static final String DIAG_TITLE_RUN = "USB 진단 기록 모으는 중";
    static final String DIAG_TITLE_END = "USB 진단 기록";
    static final String DIAG_STARTING = "진단 수집을 시작하고 있습니다.";
    /**
     * 모으는 동안 회색 안내(설치 진행 화면의 안내 자리, 2026-12-03 사용자 결정). 걸리는 시간은 차 기록(2.2.0-beta.7, 2026-12-07)의
     * 89·97초에 맞춘다(전에는 "보통 1분 안에"였는데 실제로 1분을 넘김, 2026-12-07 사용자 지적)
     */
    static final String DIAG_HINT = "끝날 때까지 USB를 빼지 마세요. 보통 1분 30초쯤 걸리고, 화면을 닫아도 계속 모읍니다.";
    /**
     * [USB 진단 기록 모으기]를 눌렀을 때 먼저 묻는 확인 창(2026-12-07 사용자 결정: 잘못 누르면 끝날 때까지 1분 30초를 기다려야 해서).
     * 진단 화면이 새로 모으지 않고 이어 보일 때(도는 중이거나 아직 보지 않은 결과)는 묻지 않고 연다(StatusActivity.diagResumes)
     */
    static final String DIAG_CONFIRM = "USB에 진단 기록을 모읍니다. 1분 30초쯤 걸리고, 끝날 때까지 USB를 빼면 안 됩니다.";
    static final String DIAG_DONE = "USB에 저장했습니다. 이제 USB를 빼도 됩니다.";
    static final String DIAG_PARTIAL = "일부 기록만 USB에 저장했습니다. 이제 USB를 빼도 됩니다.";

    /**
     * 진행 화면의 단계 줄. 모으는 중(결과가 아직 없을 때 포함)이면 "단계 N/M · 문구"(단계가 없으면 문구만, 2026-12-03 전의 서비스는 단계를
     * 쓰지 않음), 끝났으면 끝난 모양 한 줄
     */
    String diagStage() {
        String s = get("state"), step = progStep(), m = get("msg");
        if ("done".equals(s)) return "진단 기록을 모두 모았습니다.";
        if ("partial".equals(s)) return "모으지 못한 기록이 있습니다.";
        if ("error".equals(s)) return step.isEmpty() ? "진단 기록을 모으지 못했습니다." : step + "에서 멈췄습니다.";
        if (m.isEmpty()) m = DIAG_STARTING;
        return step.isEmpty() ? m : step + " · " + m;
    }

    /** 끝난 화면의 결과 줄: 저장함·일부 저장함은 "이제 USB를 빼도 됩니다", 실패는 diag.sh가 쓴 까닭 */
    String diagResult() {
        String s = get("state");
        return "done".equals(s) ? DIAG_DONE : "partial".equals(s) ? DIAG_PARTIAL : get("msg");
    }

    /** 결과 줄 아래 회색 줄: 저장한 폴더(일부 저장이면 빠진 것을 볼 파일). 실패는 "" */
    String diagDetail() {
        String s = get("state"), m = get("msg");
        if (!"done".equals(s) && !"partial".equals(s)) return "";
        String d = "저장한 폴더: " + m;
        return "partial".equals(s) ? d + "\n빠진 파일과 사유는 그 폴더의 collection-errors.txt에 있습니다." : d;
    }

    /**
     * 결과 화면 버튼 위 진단 띠의 글(진단 화면을 닫은 뒤에도 진행과 결과를 보임, 2026-12-03 사용자 결정). 오른쪽 칸이 좁아 저장한 폴더는
     * 넣지 않는다(진단 화면에 있음)
     */
    String diagLine() {
        String s = get("state"), m = get("msg");
        if ("done".equals(s)) return "USB 진단 기록을 저장했습니다. 이제 USB를 빼도 됩니다.";
        if ("partial".equals(s)) return "USB 진단 기록을 일부만 저장했습니다. 이제 USB를 빼도 됩니다.";
        if ("error".equals(s)) return "USB 진단 기록: " + (m.isEmpty() ? "모으지 못했습니다." : m);
        return "USB 진단 기록 모으는 중 " + progPct() + "%. 끝날 때까지 USB를 빼지 마세요.";
    }
    final Map<String, String> v = new LinkedHashMap<String, String>();

    static Report parse(String text) {
        Report r = new Report();
        if (text == null) return r;
        for (String line : text.split("\n")) {
            int i = line.indexOf('=');
            if (i <= 0) continue;
            r.v.put(line.substring(0, i).trim(), line.substring(i + 1).trim());
        }
        return r;
    }

    String get(String k) { String s = v.get(k); return s == null ? "" : s; }
    boolean yes(String k) { return "yes".equals(v.get(k)); }
    boolean empty() { return v.isEmpty(); }

    /**
     * busybox를 실행하지 못한 내비인가. 그때 status.sh는 짧은 상태 파일(support=nobb, product, platform, pkgver, made)만 쓰고
     * 판정은 하지 않는다.
     */
    boolean nobb() { return "nobb".equals(v.get("support")); }

    /** mod.json "hmgapi"와 같은 최소 버전 (바꾸면 mod.json·svc/lib.sh HMG_MIN·README도 함께 고친다) */
    static final String MIN_HMGAPI = "1.1.0";

    /** 공식 무선 모드(wireless-carplay-aa)의 최소 버전 (svc/lib.sh WM_MIN과 같게) */
    static final String MIN_WIRELESS = "2.2.0";

    static final String NO_STATUS = "상태를 읽지 못했습니다. 잠시 뒤 화면을 닫았다가 다시 열어 주세요.";
    static final String NOBB_MSG = "이 내비에서는 동작하지 않습니다(busybox를 실행하지 못함). 무선 설정은 하지 않았습니다.";
    /** 상태 파일에 판정 문구가 없을 때(status.sh가 아직 쓰는 중이거나 판정을 쓰지 못함) */
    static final String NO_VERDICT = "상태를 읽는 중입니다. 잠시 뒤 화면을 다시 열어 주세요.";

    /** 판정 한 줄(결과 화면 오른쪽 칸): status.sh가 정한 판정 문구를 그대로 */
    String verdict() {
        if (empty()) return NO_STATUS;
        if (nobb()) return NOBB_MSG;
        String m = get("verdict_msg");
        return m.isEmpty() ? NO_VERDICT : m;
    }

    /** "이 차는 안 됨"으로 끝나는 판정(verdict_end=yes) 아래 회색 한 줄 */
    static final String UNINSTALL_HINT = "지우려면 USB의 NX4 폴더에 UNINSTALL 파일을 넣고 Engineering Mode의 Update OTA를 다시 실행한 뒤 재부팅하세요. 유선 카플레이는 그대로입니다.";

    /** 판정 아래 회색 한 줄(없으면 "") */
    String endHint() {
        return yes("verdict_end") ? UNINSTALL_HINT : "";
    }

    /** 차주용 요약 3줄(설치·무선 Wi-Fi·폰 연결). 없으면 빈 목록 */
    List<String> summary() {
        List<String> out = new ArrayList<String>();
        for (String k : new String[] { "s1", "s2", "s3" }) if (!get(k).isEmpty()) out.add(get(k));
        return out;
    }

    /** 0: 좋음, 1: 확인 필요, 2: 문제 (화면 색). status.sh의 verdict_lv, 판정이 없거나 값이 깨졌으면 1 */
    int level() {
        if (empty()) return 2;
        if (nobb()) return 1;
        if (get("verdict_msg").isEmpty()) return 1;
        try {
            int lv = Integer.parseInt(get("verdict_lv"));
            return lv < 0 ? 0 : lv > 2 ? 2 : lv;
        } catch (NumberFormatException e) {
            return 1;
        }
    }

    // --- 설치 진행 기록(USB 설치기가 쓰는 /data/local/tmp/nx4-kor-progress.txt) ---
    // 이 Report를 진행 기록 파일로 만들었을 때 쓴다. boot는 지금 부팅 id(/proc/sys/kernel/random/boot_id):
    // 지난 부팅의 기록은 무시한다(재부팅 전 "진행 중"이 남아 있어도 막대를 보이지 않게).

    /** 이번 부팅의 기록인가 */
    boolean progThisBoot(String boot) {
        return !empty() && boot != null && boot.trim().equals(get("boot"));
    }

    /** 진행 기록이 이만큼(초) 새로 쓰이지 않으면 멈춘 것으로 본다(status.sh --wait의 15분과 같다) */
    static final long STALE = 900;

    /** 이번 부팅에 설치가 진행 중인가(진행 막대를 보일지) */
    boolean progRunning(String boot) {
        return progThisBoot(boot) && "run".equals(get("state"));
    }

    /** progRunning이면서 최근(STALE초 안)에 쓰인 기록인가. now: 지금 시각(초) */
    boolean progRunning(String boot, long now) {
        if (!progRunning(boot)) return false;
        try {
            // 시계가 뒤로 바뀌어 기록 시각이 한참 미래면 멈춘 기록으로 본다
            long d = now - Long.parseLong(get("t"));
            return d <= STALE && d >= -STALE;
        } catch (NumberFormatException e) {
            return false;
        }
    }

    /** 진행률 0~100 (읽지 못하면 0) */
    int progPct() {
        try {
            int p = Integer.parseInt(get("pct"));
            return p < 0 ? 0 : p > 100 ? 100 : p;
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    /** 시작한 지 몇 초 (now: 지금 시각 초). 읽지 못하면 -1 */
    long progElapsed(long now) {
        try {
            long s = Long.parseLong(get("start"));
            return now >= s ? now - s : -1;
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    /** "3분 05초" */
    static String mmss(long sec) {
        if (sec < 0) return "-";
        long m = sec / 60, ss = sec % 60;
        return (m > 0 ? m + "분 " : "") + (ss < 10 && m > 0 ? "0" : "") + ss + "초";
    }

    /**
     * 설치가 끝난 결과가 판정을 대신할 때의 문구. 재부팅 필요·실패만(이번 부팅 기록일 때). 아니면 null.
     * 상태 파일에 판정 문구가 없을 때만 쓰인다.
     */
    String progVerdict(String boot) {
        if (!progThisBoot(boot)) return null;
        String st = get("state");
        if ("reboot".equals(st) || "fail".equals(st)) return get("stage").isEmpty() ? null : get("stage");
        return null;
    }

    /** 이번 부팅에 "재부팅 필요"(state=reboot)인가. [지금 재부팅] 버튼은 늘 보이므로 화면은 이것을 쓰지 않는다(시험용으로 둠) */
    boolean progReboot(String boot) {
        return progThisBoot(boot) && "reboot".equals(get("state"));
    }

    /** 진행 기록의 단계(step=N/M)를 "단계 N/M"으로. 줄이 없거나 깨진 값이면 "" */
    String progStep() {
        String st = get("step");
        int i = st.indexOf('/');
        if (i <= 0 || i == st.length() - 1) return "";
        try {
            int n = Integer.parseInt(st.substring(0, i)), m = Integer.parseInt(st.substring(i + 1));
            return n >= 1 && n <= m && m <= 20 ? "단계 " + n + "/" + m : "";
        } catch (NumberFormatException e) {
            return "";
        }
    }

    /** 이만큼(초) 넘게 걸리면 "평소보다 오래" 안내(STALE 900초 = 15분과 맞춤) */
    static final long SLOW = 600;
    static final String SLOW_MSG = "평소보다 오래 걸립니다. 15분이 지나도 그대로면 내비를 재부팅해 주세요.";
    static final String PROGRESS_HINT = "보통 5분 안에 끝납니다. 끝날 때까지 내비를 끄지 마세요.";

    /** 진행이 오래 걸리면 SLOW_MSG, 아니면 "" (now: 지금 시각 초) */
    String progSlow(long now) {
        return progSlow(now, -1);
    }

    /**
     * nowUp(지금 부팅 뒤 초, /proc/uptime)을 주고 진행 기록에 시작한 부팅 뒤 초(ust)가 있으면 그것으로 잰다(시계가 앞당겨져도
     * 설치 초반에 "재부팅해 주세요"가 나오지 않게). 없거나 잴 수 없으면 시각(start)으로 잰다.
     */
    String progSlow(long now, long nowUp) {
        long ust = num("ust");
        if (nowUp >= 0 && !get("ust").isEmpty() && nowUp >= ust) return nowUp - ust >= SLOW ? SLOW_MSG : "";
        return progElapsed(now) >= SLOW ? SLOW_MSG : "";
    }

    /** /proc/uptime 내용 → 부팅 뒤 초. 읽지 못하면 -1 */
    static long upSec(String uptime) {
        if (uptime == null) return -1;
        String t = uptime.trim();
        int i = t.indexOf('.');
        if (i < 0) i = t.indexOf(' ');
        try { return Long.parseLong(i < 0 ? t : t.substring(0, i)); } catch (NumberFormatException e) { return -1; }
    }

    /** 이번 부팅 진행이 재부팅 필요·실패로 끝난 시각(초). 이보다 앞선 알림은 지난 단계의 것이라 숨긴다. 없으면 0 */
    long progEndedAt(String boot) {
        // 끝난 차(done)는 서비스가 부팅마다 "준비됨"을 다시 쓴다. 그 시각으로 숨기면 그 앞의 다른 안내가 가려지므로
        // 진행이 재부팅 필요·실패로 끝났을 때만 숨긴다
        if (!progThisBoot(boot) || !("reboot".equals(get("state")) || "fail".equals(get("state")))) return 0;
        return num("t");
    }

    /** progVerdict의 색: 재부팅 필요는 노랑(1), 실패는 빨강(2) */
    int progLevel() {
        return "fail".equals(get("state")) ? 2 : 1;
    }

    /** 드라이버 이름(dongle.sh·usb-ids.txt의 rtl8831bu 등)을 화면 이름으로 */
    static String drvName(String d) {
        if ("rtl8831bu".equals(d)) return "RTL8831BU";
        if ("rtl88x2bu".equals(d)) return "RTL88x2BU";
        return d == null || d.isEmpty() || "none".equals(d) ? "?" : d;
    }

    // --- [무선 다시 붙이기] (#122, 2026-12-04 사용자 결정. 2026-12-05 [동글 켜기](#60)를 합침) ---
    // [지금 재부팅]과 같은 길: 앱 폴더에 reconnect.req를 쓰고 HMG-API 서비스 req를 부르면 root(status.sh --take)가 받아
    // svc/reconnect.sh --now를 띄운다. 그것이 누른 때 무엇을 할지 고른다: 칩 없는 내비에서 동글 쪽이 서지 않았으면 동글 켜기
    // (svc/dongle.sh --now, 블루투스는 둠, way=dongle), 그 밖이면 블루투스와 무선 연결용 Wi-Fi(프로젝션 AP) 껐다 켜기(hooks.jar의
    // ReconnectTool, way=bt). 그 뒤 폰이 붙는지 60초까지 보고 결과(id·boot·code·way·tool·cp·usb·drv)를 RCRES 파일에 남긴다.
    // 상태 파일의 rc_btn=yes(공식 무선 모드가 프로젝션 AP를 요청함, 또는 동글로 무선을 쓰는 내비)일 때만 보인다. 자동으로는 돌지 않는다
    static final String RC_CONFIRM = "무선 카플레이가 멈췄거나 다시 붙지 않을 때 누르세요. 블루투스와 무선 연결용 Wi-Fi를 잠깐 껐다 켭니다. 통화 중이면 통화가 끊깁니다. 1분쯤 걸립니다.";
    /** 동글로 무선을 쓰는 내비(dongle_btn=yes)의 확인 창: 동글 켜기와 블루투스·AP 껐다 켜기 중 무엇을 할지 root가 누른 때 고른다 */
    static final String RC_CONFIRM_DG = "무선 카플레이가 멈췄거나 붙지 않을 때 누르세요. USB Wi-Fi 동글이 아직 켜지지 않았으면 동글을 켜고, 켜져 있으면 블루투스와 무선 연결용 Wi-Fi를 잠깐 껐다 켭니다(통화 중이면 통화가 끊깁니다). 1~3분 걸립니다.";
    static final String RC_SENT = "블루투스와 무선 연결용 Wi-Fi를 껐다 켜는 중입니다…(1분쯤)";
    static final String RC_SENT_DG = "무선 연결을 다시 붙이는 중입니다…(1~3분)";
    static final String RC_WRITE_FAILED = "다시 붙이기 요청을 저장하지 못했습니다. 다시 눌러 주세요.";
    static final String RC_TIMEOUT = "다시 붙이기 결과를 받지 못했습니다. 관리 앱을 다시 열어 표를 확인하고, 안 되면 재부팅해 주세요.";
    /**
     * 결과를 기다리는 최대 시간(초). root 쪽은 동글 켜기면 찾기 15 + 순정 내리기 30 + 포트 끄고 켜기 20 + AP 껐다 켜기·기다림 약 45로
     * 2분 남짓, 블루투스·AP 껐다 켜기면 35(ReconnectTool). 그 뒤 폰 기다림 60과 앱·서비스 띄우기
     */
    static final long RC_WAIT = 240;

    /** [무선 다시 붙이기]를 보일지: busybox가 도는 내비이고 상태 파일이 rc_btn=yes */
    boolean reconnectButton() { return !nobb() && yes("rc_btn"); }

    /** 동글로 무선을 쓰는 내비인가(묶음에 동글 드라이버가 있고 칩이 없음): 확인 창·보냄 안내를 동글 켜기까지 말하는 것으로 */
    boolean dongleCar() { return yes("dongle_btn"); }

    /**
     * root가 남긴 [무선 다시 붙이기] 결과(res)에서 내 요청(reqId)에 대한 안내. 이번 부팅의 내 요청이 아니거나 아직 답이 없으면 null.
     * code: ok(붙음, cp=누른 뒤 초) · nocp(AP는 섰지만 폰이 아직) · noap · nobt · client(차의 Wi-Fi가 다른 Wi-Fi에) · noproj ·
     * busy(다시 붙이기나 동글 작업이 도는 중) · old·bad(요청을 받지 못함) · fail, 동글 켜기(way=dongle)면 dongle.sh의 code도
     * (nodongle · nodrivers · other(다른 것이 자리에 걸림) · gone(빠짐) · nowlan · chip)
     */
    static String rcAnswer(Report res, String boot, long reqId) {
        if (boot == null || boot.trim().isEmpty() || reqId <= 0) return null;
        if (!boot.trim().equals(res.get("boot").trim()) || !String.valueOf(reqId).equals(res.get("id").trim())) return null;
        String c = res.get("code").trim();
        if (c.isEmpty()) return null;
        if ("ok".equals(c)) {
            String s = res.get("cp").trim();
            return "무선 카플레이가 다시 붙었습니다" + (s.matches("[0-9]+") ? "(" + s + "초)." : ".");
        }
        if ("busy".equals(c)) return "다시 붙이기나 동글 작업이 이미 도는 중입니다. 잠시 뒤 다시 눌러 주세요.";
        if ("old".equals(c) || "bad".equals(c)) return "다시 붙이기 요청을 받지 못했습니다. 다시 눌러 주세요.";
        if ("dongle".equals(res.get("way").trim())) {
            // 동글 켜기(예전 [동글 켜기]의 안내, PR #100)
            String n = drvName(res.get("drv").trim());
            if ("nocp".equals(c)) return "동글(" + n + ")을 켜 무선 연결용 Wi-Fi가 떴습니다. 아이폰이 아직 붙지 않았으면 폰에서 무선 카플레이를 다시 연결해 보세요.";
            if ("noap".equals(c) || "nowlan".equals(c)) return "동글 드라이버(" + n + ")는 걸었지만 무선 연결용 Wi-Fi가 아직 뜨지 않았습니다. 1~2분 뒤 표를 확인하고, 안 되면 재부팅해 주세요.";
            if ("noproj".equals(c)) return "동글 드라이버(" + n + ")를 걸었습니다. 공식 무선 모드가 무선 연결용 Wi-Fi를 요청하지 않아 켜지 않았습니다.";
            if ("nodongle".equals(c)) return "꽂힌 동글을 찾지 못했습니다. 지원하는 동글(RTL8831BU·RTL88x2BU)인지, 포트에 끝까지 꽂혔는지 확인해 주세요.";
            if ("nodrivers".equals(c)) return "이 NX4 KOR 묶음에는 동글 드라이버가 없습니다.";
            if ("other".equals(c)) return "다른 모드가 순정 Wi-Fi 드라이버 자리를 쓰고 있어 동글 드라이버를 걸지 않았습니다.";
            if ("gone".equals(c)) return "동글이 빠졌습니다. 다시 꽂은 뒤 눌러 주세요.";
            return "동글을 켜지 못했습니다(" + c + "). 재부팅한 뒤 다시 눌러 주세요.";
        }
        if ("nocp".equals(c)) return "블루투스와 무선 연결용 Wi-Fi를 다시 켰습니다. 아이폰이 아직 붙지 않았으면 아이폰의 블루투스를 껐다 켜 보세요.";
        if ("noap".equals(c)) return "무선 연결용 Wi-Fi가 다시 켜지지 않았습니다. 1~2분 뒤 표를 확인하고, 안 되면 재부팅해 주세요.";
        if ("nobt".equals(c)) return "블루투스가 다시 켜지지 않았습니다. 순정 설정에서 블루투스를 켜거나 재부팅해 주세요.";
        if ("client".equals(c)) return "차의 Wi-Fi가 다른 Wi-Fi에 연결돼 있어 하지 않았습니다.";
        if ("noproj".equals(c)) return "공식 무선 모드가 무선 연결용 Wi-Fi를 요청하지 않아 하지 않았습니다.";
        return "다시 붙이지 못했습니다(" + c + "). 재부팅해 주세요.";
    }

    /** 결과가 좋은 소식인가(폰이 다시 붙음). 아니면 노란 띠로 보인다 */
    static boolean rcGood(Report res) {
        return "ok".equals(res.get("code").trim());
    }

    /** 표의 "USB Wi-Fi 동글" 칸: 안 꽂힘, 또는 "<드라이버> (<vid:pid>), 드라이버 걸림·안 걸림" */
    String dongleCell() {
        String d = get("dongle").trim();
        if (d.isEmpty() || "none".equals(d)) return "안 꽂힘";
        String[] f = d.split("\\s+");
        String drv = f.length > 1 ? f[1] : "";
        return drvName(drv) + " (" + f[0] + "), " + (!drv.isEmpty() && drv.equals(get("dongle_on").trim()) ? "드라이버 걸림" : "드라이버 안 걸림");
    }

    // --- 뒷좌석 버클 테스트(#127, 2026-12-08 사용자 요청과 결정) ---
    // "자세히" 표 맨 아래 줄. 누르면 체결 / 미체결 / 끔(순정 값)을 고르는 창. 고르면 앱 폴더에 belt.req("<요청 id> <boot_id> <부팅 뒤 초>
    // <값>")를 쓰고 서비스 req를 부른다. root(status.sh --take)가 공개 파일 BT_FILE(belt=<값>·id=<요청 id>, 644)에 쓰고 훅에 방송을
    // 보낸다. 앱은 그 파일의 id가 내 요청이 되면 바뀐 것으로 본다. 재부팅해도 끌 때까지 남는다(사용자 결정)
    static final String BT_FILE = "/data/hmgapi/public/nx4-kor-belt.txt";
    static final String BT_TITLE = "뒷좌석 버클 테스트";
    /** 고르는 창의 항목과 그 값(root·훅과 같은 1·0·off) */
    static final String[] BT_ITEMS = { "체결", "미체결", "끔(순정 값)" };
    static final String[] BT_VALUES = { "1", "0", "off" };
    static final String BT_SENDING = "바꾸는 중…";
    static final String BT_WRITE_FAILED = "뒷좌석 버클 테스트 요청을 저장하지 못했습니다. 다시 눌러 주세요.";
    static final String BT_FAILED = "뒷좌석 버클 테스트 값을 바꾸지 못했습니다. 다시 눌러 주세요.";
    /** 바뀌기를 기다리는 최대 시간(초): 서비스 띄우기 1초 + am 방송(Dalvik VM) 몇 초에 여유 */
    static final long BT_WAIT = 20;

    /** 공개 파일의 값(1·0), 없거나 끔·깨진 값이면 "off". 훅(BeltLog.testValue)과 같게 읽는다 */
    static String btValue(String text) {
        String v = parse(text).get("belt").trim();
        return "1".equals(v) || "0".equals(v) ? v : "off";
    }

    /** 공개 파일의 요청 id(없거나 숫자가 아니면 -1) */
    static long btId(String text) {
        try {
            return Long.parseLong(parse(text).get("id").trim());
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    /** 고르는 창에서 지금 값의 자리(BT_VALUES) */
    static int btIndex(String value) {
        for (int i = 0; i < BT_VALUES.length; i++) if (BT_VALUES[i].equals(value)) return i;
        return BT_VALUES.length - 1;
    }

    /** 표 줄의 값: 켜져 있으면 테스트 중이라는 것을 함께(재부팅해도 남으므로 잊지 않게) */
    static String btCell(String value) {
        if ("1".equals(value)) return "체결로 바꿔 보냄(테스트 중)";
        if ("0".equals(value)) return "미체결로 바꿔 보냄(테스트 중)";
        return "끔(순정 값)";
    }

    /** 바뀐 뒤 버튼 위 안내 */
    static String btDone(String value) {
        if ("off".equals(value)) return "뒷좌석 버클 테스트를 껐습니다. 순정 값으로 돌아갑니다.";
        return "뒷좌석 버클 값을 " + ("1".equals(value) ? "체결" : "미체결") + "로 바꿔 보냅니다. 재부팅해도 남으니 테스트가 끝나면 끔으로 돌려 주세요.";
    }

    /** 요청 파일(belt.req) 내용: rbLine 꼴 뒤에 값 */
    static String btLine(long elapsedMs, String boot, String value) {
        return elapsedMs + " " + (boot == null ? "" : boot.trim()) + " " + (elapsedMs / 1000) + " " + value + "\n";
    }

    // --- [지금 재부팅] ---
    // 앱은 일반 앱 권한이라 직접 재부팅하지 못한다. 앱 폴더에 reboot.req를 쓰고 HMG-API 서비스 req를 부르면 root(status.sh --take,
    // 한 번 돌고 끝남, #82)가 받아 재부팅한다. 받지 않으면 이유(code)를 RBRES 파일에 남긴다. #82 전에는 화면을 연 뒤 10분 동안
    // 도는 감시자(status.sh --watch)가 받았다.
    static final String RB_CONFIRM = "차를 세운 상태에서만 누르세요. 화면이 1~2분 꺼졌다 켜집니다.";
    static final String RB_SENT = "재부팅합니다…";
    static final String RB_FAILED = "재부팅하지 못했습니다. RESET 버튼으로 재부팅해 주세요.";
    /** 설치 중·설치 마무리 중·바깥 /system 작업 중(root가 일부러 막음) */
    static final String RB_FINISHING = "설정을 마무리하는 중입니다. 잠시 뒤 다시 눌러 주세요.";
    /** 요청이 늦게 닿았거나 이번 부팅의 새 요청으로 받지 못함(root는 요청을 봄) */
    static final String RB_RETRY = "재부팅 요청을 받지 못했습니다. 다시 눌러 주세요.";
    /** 앱 폴더에 요청 파일을 쓰지 못했을 때 */
    static final String RB_WRITE_FAILED = "재부팅 요청을 저장하지 못했습니다. RESET 버튼으로 재부팅해 주세요.";

    /**
     * 요청 파일(reboot.req) 내용: "<요청 id> <boot_id> <부팅 뒤 초>" 한 줄. id는 부팅 뒤 밀리초(숫자만), 부팅 뒤 초는 root가
     * 오래된 요청을 버리는 데 쓴다(svc/lib.sh req_peek). 다른 값(이름·주소)은 넣지 않는다.
     */
    static String rbLine(long elapsedMs, String boot) {
        return elapsedMs + " " + (boot == null ? "" : boot.trim()) + " " + (elapsedMs / 1000) + "\n";
    }

    /** 요청 파일에서 {요청 id, 보낸 때의 부팅 뒤 밀리초}. 이번 부팅의 요청이 아니거나 읽지 못하면 null */
    static long[] rbParse(String text, String boot) {
        if (text == null || boot == null || boot.trim().isEmpty()) return null;
        String[] f = text.trim().split("\\s+");
        if (f.length < 3 || !boot.trim().equals(f[1])) return null;
        try {
            long id = Long.parseLong(f[0]);
            Long.parseLong(f[2]);
            return id < 0 ? null : new long[] { id, id };
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /**
     * 관리 앱이 root에 넘기는 순정 기능 목록(앱 개인 폴더의 features.txt, #82): 첫 줄 "boot=<boot_id>", 다음 줄마다
     * "feature:<이름>"(pm list features와 같은 꼴). status.sh는 이번 부팅 것이면 이것을 쓰고 pm list features(Dalvik VM을 새로
     * 띄움)를 부르지 않는다. 이름 없는 항목(GL 판)·줄바꿈이 든 이름은 뺀다. 부팅 id가 없거나 이름이 하나도 없으면 null(쓰지 않음,
     * root는 pm으로 봄)
     */
    static String featText(String boot, String[] names) {
        if (boot == null || boot.trim().isEmpty() || names == null) return null;
        StringBuilder sb = new StringBuilder("boot=").append(boot.trim()).append('\n');
        int n = 0;
        for (String s : names) {
            if (s == null || s.isEmpty() || s.indexOf('\n') >= 0 || s.indexOf('\r') >= 0) continue;
            sb.append("feature:").append(s).append('\n');
            n++;
        }
        return n == 0 ? null : sb.toString();
    }

    /** features.txt(text)가 이번 부팅(boot) 것인가: 첫 줄이 "boot=<boot>". 그러면 다시 쓰지 않는다(순정 기능은 부팅 동안 바뀌지 않음) */
    static boolean featFresh(String text, String boot) {
        if (text == null || boot == null || boot.trim().isEmpty()) return false;
        int i = text.indexOf('\n');
        return (i < 0 ? text : text.substring(0, i)).equals("boot=" + boot.trim());
    }

    /**
     * root(status.sh --take)가 남긴 재부팅 결과(res: id·boot·code)에서 내 요청(reqId)에 대한 안내. 이번 부팅의 내 요청이 아니거나 아직 답이
     * 없으면 null(계속 기다림). install·fix·sysw → RB_FINISHING, old·bad → RB_RETRY, guard(HMG-API 부팅 보호) → RB_GUARD,
     * cmd(재부팅 명령이 돌아옴)와 모르는 값 → RB_FAILED.
     */
    static String rbAnswer(Report res, String boot, long reqId) {
        if (boot == null || boot.trim().isEmpty() || reqId <= 0) return null;
        if (!boot.trim().equals(res.get("boot").trim()) || !String.valueOf(reqId).equals(res.get("id").trim())) return null;
        String c = res.get("code").trim();
        if (c.isEmpty()) return null;
        if ("install".equals(c) || "fix".equals(c) || "sysw".equals(c)) return RB_FINISHING;
        if ("old".equals(c) || "bad".equals(c)) return RB_RETRY;
        if ("guard".equals(c)) return RB_GUARD;
        return RB_FAILED;
    }

    /**
     * root가 HMG-API 부팅 보호를 부추기지 않으려고 거절함(부팅 직후이고 HMG-API 시작 횟수 starts가 5·6. HMG-API rc.6 이후는
     * 2분을 버티지 못한 시작이 재부팅을 넘어 6번 이어지면 다음 시작의 훅을 끈다. status.sh take_rbreq).
     * 시간이 지나면 풀리므로 이어진 거절 세기(rbStuckCode)에 넣지 않는다.
     * "HMG-API"를 문장 앞에 둔다: 버튼 위 띠(폭 560)에서 줄 끝에 오면 "HMG-" 뒤에서 끊긴다(Android는 '-' 뒤에서 줄을 바꿀 수 있음).
     * 할 일(3~5분 뒤에 다시 누르기)은 새 줄로 따로 보인다
     */
    static final String RB_GUARD = "HMG-API는 내비가 켜지고 2분 안의 재부팅이 6번 이어지면 무선 기능을 끕니다.\n3~5분 뒤에 다시 눌러 주세요.";

    /**
     * 같은 이유(설치 중·바깥 /system 작업)로 이어진 거절이 처음 거절부터 이만큼(초) 지나도 계속되면 RESET 안내로 넘긴다.
     * 900초는 root가 설치 진행 기록(run)을 멈춘 것으로 보는 시각(status.sh RB_STALE)과 같다
     */
    static final long RB_STUCK_SECS = 900;
    /**
     * 거절과 다음 거절 사이가 이만큼(초, RB_STUCK_SECS의 2배) 넘게 비면 이어진 거절로 보지 않고 기록을 새로 시작한다
     * (한참 전의 거절 하나 때문에 다음 거절에서 바로 RESET 안내가 나오지 않게)
     */
    static final long RB_STUCK_GAP = 2 * RB_STUCK_SECS;
    /** 이어진 거절 기록(앱 폴더의 작은 파일) 한 줄: "<boot_id> <처음 거절 부팅 뒤 초> <마지막 거절 부팅 뒤 초>" */
    static String stuckLine(String boot, long sinceSec, long lastSec) {
        return (boot == null ? "" : boot.trim()) + " " + sinceSec + " " + lastSec + "\n";
    }
    /**
     * 기록에서 이번 부팅(boot)의 처음 거절 시각(부팅 뒤 초). 없거나 다른 부팅·깨진 값이면 -1.
     * 마지막 거절에서 nowSec까지 RB_STUCK_GAP 넘게 비었거나 시각이 거꾸로면 -1(새로 시작)
     */
    static long stuckSince(String text, String boot, long nowSec) {
        if (text == null || boot == null || boot.trim().isEmpty()) return -1;
        String[] f = text.trim().split("\\s+");
        if (f.length != 3 || !f[0].equals(boot.trim())) return -1;
        long since, last;
        try { since = Long.parseLong(f[1]); last = Long.parseLong(f[2]); } catch (NumberFormatException e) { return -1; }
        if (since < 0 || last < since || nowSec < last) return -1;
        if (nowSec - last >= RB_STUCK_GAP) return -1;
        return since;
    }

    /** 오래 풀리지 않을 수 있는 거절(install 설치 중, sysw 바깥 /system 작업)인가. 우리 설치 마무리(fix)는 끝나면 풀리므로 넣지 않는다 */
    static boolean rbStuckCode(Report res) {
        String c = res.get("code").trim();
        return "install".equals(c) || "sysw".equals(c);
    }

    /**
     * stuckSince는 이번 부팅에 이어진 install·sysw 거절이 처음 난 부팅 뒤 초(없으면 -1), nowSec는 지금 부팅 뒤 초.
     * 이번도 그렇고 처음 거절부터 RB_STUCK_SECS가 지났으면 "잠시 뒤 다시" 대신 RESET 안내(RB_FAILED)를 준다(root 판단이 틀려 영영
     * 막혀도 빠져나갈 길). 그 밖에는 rbAnswer와 같다
     */
    static String rbAnswer(Report res, String boot, long reqId, long stuckSince, long nowSec) {
        String a = rbAnswer(res, boot, reqId);
        if (a != null && rbStuckCode(res) && stuckSince >= 0 && nowSec - stuckSince >= RB_STUCK_SECS) return RB_FAILED;
        return a;
    }

    /** 요청 뒤 이만큼(초) 지나도 화면이 살아 있으면 재부팅하지 못한 것으로 본다(root 쪽 최악: 요청 나이 40초 + sync + 재부팅 명령 기다림 30초) */
    static final long RB_WAIT = 80;

    /**
     * 알림 기록(/data/local/tmp/nx4-kor-notice.txt, 토스트 대신. 2.0.x 서비스가 쓰던 것과 같은 꼴). 한 줄에 "<시각(초)> <부팅 id> <문구>".
     * 이번 부팅의 줄만, 새것부터 최대 max개. 돌려주는 값은 {시각(초), 문구}.
     * now·maxAge(초)를 주면 그보다 오래된 줄은 뺀다(지난 단계의 안내가 계속 남아 오해하지 않게).
     */
    static List<String[]> notices(String text, String boot, int max) {
        return notices(text, boot, max, 0, 0);
    }

    static List<String[]> notices(String text, String boot, int max, long now, long maxAge) {
        return notices(text, boot, max, now, maxAge, 0);
    }

    /** 앞의 "NX4 KOR: "을 뗀다(화면 위에 이미 이름이 있다) */
    static String plain(String msg) {
        String p = "NX4 KOR: ";
        return msg.startsWith(p) ? msg.substring(p.length()).trim() : msg;
    }

    /**
     * minT(초)를 주면 그보다 앞선 알림은 뺀다. 진행이 끝난 시각(progEndedAt)을 주면 "재부팅하지 마세요"(설치 중)와
     * "재부팅해 주세요"(설치 끝)가 함께 보이지 않는다.
     */
    static List<String[]> notices(String text, String boot, int max, long now, long maxAge, long minT) {
        List<String[]> out = new ArrayList<String[]>();
        if (text == null || boot == null || boot.isEmpty()) return out;
        String[] lines = text.split("\n");
        for (int i = lines.length - 1; i >= 0 && out.size() < max; i--) {
            String l = lines[i].trim();
            int a = l.indexOf(' ');
            int b = a < 0 ? -1 : l.indexOf(' ', a + 1);
            if (b < 0) continue;
            if (!boot.equals(l.substring(a + 1, b))) continue;
            String msg = plain(l.substring(b + 1).trim());
            if (msg.isEmpty()) continue;
            if (maxAge > 0 || minT > 0) {
                long t;
                try { t = Long.parseLong(l.substring(0, a)); } catch (NumberFormatException e) { continue; }
                if (maxAge > 0 && now - t > maxAge) continue;
                if (minT > 0 && t < minT) continue;
            }
            out.add(new String[] { l.substring(0, a), msg });
        }
        return out;
    }

    /** 안내가 이만큼(초) 지나면 보이지 않는다(서비스도 10분 뒤 지운다. 서비스가 멈춰 남은 안내를 가리려고) */
    static final long HINT_SHOW = 600;

    /**
     * 2.0.x 서비스(svc/hotspot.sh hint_write)가 30초마다 정하던 상태 안내(/data/local/tmp/nx4-kor-hint.txt, key=value).
     * 2.1.0에는 이 파일을 쓰는 곳이 없어(우리 핫스팟이 없음) 보통 빈 목록이다. 이번 부팅의 것만 보인다. 돌려주는 값은 {수준(0 좋음·1 확인 필요), 문구, 시각(초, 문구 옆에 HH:MM로 붙일 때만, 아니면 "")}.
     * 확인이 필요한 것(설정 바뀜·아이폰·AA 안내)을 먼저 둔다. 문구는 내비 화면에서 읽기 좋게 한두 문장.
     */
    static List<String[]> hints(String text, String boot, long now) {
        List<String[]> out = new ArrayList<String[]>();
        Report h = parse(text);
        if (boot == null || boot.isEmpty() || !boot.trim().equals(h.get("boot"))) return out;
        if ("wait".equals(h.get("conf")))
            out.add(new String[] { "1", "Wi-Fi 설정이 바뀌었습니다. 카플레이 연결이 끝나면 핫스팟을 다시 시작합니다.", "" });
        if ("wifi".equals(h.get("iph")) && h.fresh("iph_t", now))
            out.add(new String[] { "1", "아이폰이 차 Wi-Fi에 오지 않습니다. 아이폰 설정 → Wi-Fi에서 차 네트워크를 지우고 다시 연결하세요.", "" });
        // 우리 Wi-Fi에 기기는 붙었는데 카플레이가 60초 동안 안 열림. 아이폰인지 가릴 수 없어 "폰"이라고 쓴다
        if ("nocp".equals(h.get("iph")) && h.fresh("iph_t", now))
            out.add(new String[] { "1", "폰이 차 Wi-Fi에 연결됐지만 카플레이가 시작되지 않았습니다. 내비를 재부팅해 주세요.", "" });
        String aa = h.get("aa");
        boolean aaNow = h.fresh("aa_t", now);
        if ("bt".equals(aa) && aaNow)
            out.add(new String[] { "1", "안드로이드 폰의 블루투스를 껐다 켜 주세요(또는 내비 블루투스 화면에서 폰을 다시 연결).", "" });
        if ("cpwait".equals(aa) && aaNow)
            out.add(new String[] { "1", "카플레이가 연결되어 있어 안드로이드 오토는 기다립니다.", "" });
        // 무선 안드로이드 오토 준비됨·연결됨은 따로 줄을 두지 않는다. 판정 줄(status.sh st_verdict)이 카플레이와 함께 한 줄로 말한다
        return out;
    }

    /** 숫자 값(초). 없거나 숫자가 아니면 0 */
    long num(String k) {
        try { return Long.parseLong(get(k)); } catch (NumberFormatException e) { return 0; }
    }

    /** 시각 k가 있고 HINT_SHOW초 안인가 */
    boolean fresh(String k, long now) {
        long t = num(k);
        return t > 0 && now - t <= HINT_SHOW;
    }

    /** status.sh의 hmgapi 값("version 1.1.0-rc.4 build 180185d 2026-11-04")에서 버전만. 없으면 "" */
    String hmgapiVer() {
        String s = get("hmgapi");
        int i = s.indexOf("version ");
        if (i < 0) return "";
        String rest = s.substring(i + 8).trim();
        int sp = rest.indexOf(' ');
        return sp < 0 ? rest : rest.substring(0, sp);
    }

    /**
     * have가 need보다 낮은가: 0 아니요(같거나 높음), 1 낮음, 2 읽지 못함(빈 값, 숫자가 아님, 모르는 꼬리).
     * svc/lib.sh ver_lt·USB 설치기 vlt와 같은 규칙(HMG-API Version, semver)이다. major.minor.patch 다음 "-" 꼬리까지 본다:
     * 1.1.0-rc.4 < 1.1.0-rc.8 < 1.1.0-rc.10 < 1.1.0, alpha < beta < rc, 꼬리 없는 판이 같은 숫자의 꼬리 있는 판보다 높다.
     * "+빌드"는 보지 않는다.
     */
    static int older(String have, String need) {
        if (have == null || need == null) return 2;
        String x = have.trim(), y = need.trim();
        if (x.isEmpty() || y.isEmpty()) return 2;
        int p = x.indexOf('+'); if (p >= 0) x = x.substring(0, p);
        p = y.indexOf('+'); if (p >= 0) y = y.substring(0, p);
        String xt = "", yt = "";
        p = x.indexOf('-'); if (p >= 0) { xt = x.substring(p + 1); x = x.substring(0, p); }
        p = y.indexOf('-'); if (p >= 0) { yt = y.substring(p + 1); y = y.substring(0, p); }
        String[] a = x.split("\\.", -1), b = y.split("\\.", -1);
        for (int i = 0; i < 3; i++) {
            String sa = i < a.length ? a[i] : "", sb = i < b.length ? b[i] : "";
            if (!sa.matches("\\d*") || !sb.matches("\\d*")) return 2;
            long na, nb;
            try {
                na = sa.isEmpty() ? 0 : Long.parseLong(sa);
                nb = sb.isEmpty() ? 0 : Long.parseLong(sb);
            } catch (NumberFormatException e) {
                return 2;
            }
            if (na != nb) return na < nb ? 1 : 0;
        }
        if (xt.equals(yt) || xt.isEmpty()) return 0;
        if (yt.isEmpty()) return 1;
        String[] ta = xt.split("\\.", -1), tb = yt.split("\\.", -1);
        for (int i = 0; i < ta.length && i < tb.length; i++) {
            if (ta[i].equals(tb[i])) continue;
            boolean da = ta[i].matches("\\d+"), db = tb[i].matches("\\d+");
            if (da && db) {
                try { return Long.parseLong(ta[i]) < Long.parseLong(tb[i]) ? 1 : 0; } catch (NumberFormatException e) { return 2; }
            }
            if (da) return 1;
            if (db) return 0;
            int ra = rank(ta[i]), rb = rank(tb[i]);
            if (ra < 0 || rb < 0) return 2;
            return ra < rb ? 1 : 0;
        }
        return ta.length < tb.length ? 1 : 0;
    }

    private static int rank(String w) {
        if ("alpha".equals(w)) return 1;
        if ("beta".equals(w)) return 2;
        if ("rc".equals(w)) return 3;
        return -1;
    }

    /** 버전 칸: 값 옆에 필요 조건을 붙인다 */
    private static String ver(String have, String need) {
        if (have == null || have.isEmpty()) return "없음 (" + need + " 이상 필요)";
        int o = older(have, need);
        if (o == 1) return have + " (지원 안 함, " + need + " 이상 필요)";
        if (o == 2) return have + " (버전 확인 안 됨, " + need + " 이상 필요)";
        return have;
    }

    /**
     * 공식 무선 모드 칸(wireless-carplay-aa, HMG-API 앱에서 켜고 끔): 없음 / 판(지원 안 함) / 판, 꺼짐 /
     * 판, 훅이 안 켜짐 / 판, Wireless CarPlay 설정 꺼짐 / 판, 켜짐
     */
    private String wmCell() {
        if (!yes("wm")) return "no".equals(get("wm")) ? "없음 (설치 필요)" : "-";
        String v = get("wm_ver");
        String head = v.isEmpty() ? "판 모름" : older(v, MIN_WIRELESS) == 1 ? v + " (지원 안 함, " + MIN_WIRELESS + " 이상 필요)" : v;
        if ("no".equals(get("wm_on"))) return head + ", 꺼짐 (켜야 함)";
        if ("off".equals(get("wm_hooks"))) return head + ", 훅이 안 켜짐";
        if ("off".equals(get("bridge"))) return head + ", Wireless CarPlay 설정 꺼짐";
        return head + ", 켜짐";
    }

    /**
     * 한국 카플레이 길안내 칸(#71, 이 모드의 훅 #67): 안 돎(HMG-API 훅 꺼짐) / 꺼 둠(설정 kor_tbt) / 훅이 안 켜짐(HMG-API가
     * 건너뜀, 이유) / 켜짐(진단 기록 켬) / -(기록 없음). "켜짐"은 HMG-API가 이 모드의 훅을 올렸다는 뜻이다(DiPO 안에서 길안내를
     * 시작했는지는 HMG-API 앱 Logs 탭, PR #83 리뷰 4). 어느 쪽이든 공식 모드의 길안내는 돌아가므로 판정은 바꾸지 않는다
     */
    private String korCell() {
        // 이번 부팅에 HMG-API 훅이 꺼졌으면 이 모드의 훅도 돌지 않는다(지난 부팅 값이 남지 않게, PR #83 리뷰 3)
        if ("off".equals(get("hooks"))) return "안 돎 (HMG-API 훅 꺼짐)";
        if ("off".equals(get("kor_tbt"))) return "꺼 둠 (설정, 공식 모드 길안내로 동작)";
        String k = get("kor_hooks");
        if ("off".equals(k)) {
            String why = get("kor_hooks_why");
            return "훅이 안 켜짐 (공식 모드 길안내로 동작" + (why.isEmpty() ? "" : ": " + why) + ")";
        }
        if ("on".equals(k)) return "on".equals(get("kor_tbt_log")) ? "켜짐 (진단 기록 켬)" : "켜짐";
        return "-";
    }

    /** 무선 연결용 Wi-Fi 칸(HMG-API가 띄우는 프로젝션 AP) */
    private String apCell() {
        if (yes("ap")) {
            String m = get("ap_mode");
            if ("hotspot".equals(m)) return "켜짐 (일반 핫스팟)";
            if ("projection".equals(m)) return "켜짐";
            if ("other".equals(m)) return "켜짐 (다른 SSID)";
            // unknown(설정을 못 읽음 등)·빈 값·모르는 값: 영문 코드를 보이지 않는다(PR #50 리뷰 6)
            return "켜짐 (SSID 확인 못 함)";
        }
        if ("no".equals(get("proj"))) return "꺼짐 (HMG-API에 요청 없음)";
        if (yes("ap_boot")) return "꺼짐 (이번 부팅에 켰다가 꺼짐)";
        if (yes("ap_fail")) return "꺼짐 (켜지 못함, 다시 시도 중)";
        return get("ap").isEmpty() ? "-" : "꺼짐";
    }

    /** 화면 표: {제목, 값}. 필요한 것(버전·모드·훅)을 위에 둔다 */
    List<String[]> rows() {
        List<String[]> out = new ArrayList<String[]>();
        if (nobb()) {
            out.add(new String[] { "내비 소프트웨어", get("product") });
            out.add(new String[] { "내비 종류(플랫폼)", get("platform") });
            out.add(new String[] { "NX4 KOR", get("pkgver") });
            out.add(new String[] { "지원", "안 됨 (busybox를 실행하지 못함)" });
            out.add(new String[] { "무선 설정", "하지 않았습니다 (차의 파일을 바꾸지 않음)" });
            return out;
        }
        out.add(new String[] { "내비 소프트웨어", get("product") });
        out.add(new String[] { "지원 차종", yn("tested") });
        out.add(new String[] { "NX4 KOR", get("pkgver") });
        out.add(new String[] { "HMG-API", ver(hmgapiVer(), MIN_HMGAPI) });
        out.add(new String[] { "공식 무선 모드", wmCell() });
        String h = get("hooks");
        out.add(new String[] { "HMG-API 훅", "on".equals(h) ? "켜짐" : "off".equals(h) ? "꺼짐 (" + (get("hookmap").isEmpty() ? "?" : get("hookmap")) + ", 마지막 부팅 기록)" : "-" });
        out.add(new String[] { "한국 카플레이 길안내", korCell() });
        out.add(new String[] { "무선 카플레이 기능", yn("feat_carplay") });
        out.add(new String[] { "무선 안드로이드 오토 기능", yn("feat_aa") });
        out.add(new String[] { "순정 핫스팟 기능 (Wi-Fi 칩 전원)", yn("feat_hotspot") });
        out.add(new String[] { "Wi-Fi 칩", yes("chip") ? "보임" : "no".equals(get("chip")) ? "안 보임" : "-" });
        out.add(new String[] { "Wi-Fi 장치", yn("wlan0") });
        if (yes("dongle_drivers")) out.add(new String[] { "USB Wi-Fi 동글", dongleCell() });
        out.add(new String[] { "무선 연결용 Wi-Fi (HMG-API)", apCell() });
        if (yes("other_ap")) out.add(new String[] { "다른 패키지의 Wi-Fi", "있음 (지워야 함)" });
        out.add(new String[] { "카플레이 연결", get("cp_conn").isEmpty() ? "-" : get("cp_conn") + "개" });
        if (!get("verdict").isEmpty()) out.add(new String[] { "판정 코드", get("verdict") });
        return out;
    }

    private String yn(String k) {
        String s = v.get(k);
        if ("yes".equals(s)) return "예";
        if ("no".equals(s)) return "아니요";
        return s == null || s.isEmpty() ? "-" : s;
    }
}
