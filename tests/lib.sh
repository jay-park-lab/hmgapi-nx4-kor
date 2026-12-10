#!/bin/sh
# tests/lib.sh: 테스트 영역 파일(tests/mod/<영역>.sh)이 함께 쓰는 것(#124). 테스트(check)는 두지 않는다(docs/development.md "테스트").
# 영역 파일은 이렇게 시작하고 area_end로 끝난다:
#   B=$(cd "$(dirname "$0")/../.." && pwd)
#   . "$B/tests/lib.sh"
#   area_begin <영역>
# - 결과: ok·bad·check·skip. 영역 안의 구간: part <이름>(구간마다 걸린 시간과 ok 수)
# - area_begin: 그 영역만의 테스트 폴더 $T(TMPDIR 아래), 가짜 도구 $T/bin, 가짜 모드 폴더 $F
# - 만드는 함수: 다른 영역이 남긴 것에 기대지 않도록, 영역이 필요한 것을 그 영역 안에서 만든다
#     mkstick     USB 설치기 스틱(NX4 폴더: 모드·공식 무선 모드·옛 2.0.x)과 설치기 도우미가 쓰는 계획 파일(install·diag)
#     mkwireless  가짜 공식 무선 모드 폴더 $WM, 판 $WV, zip $WZF, 설치기의 최소 HMG-API 판 $NEEDV(install·diag·fetch·build)
#     mkpkg       맨 윗줄 PATH만 시험용으로 바꾼 모드 사본 $TP(status·dongle·build)
#     mkstatus    status.sh의 가짜 ps·HMG-API 폴더 $SH, 순정 AP 설정(status·dongle)
#     mkengine    HMG-API 소스 ${HS}와 엔진 컴파일 $T/eh(engine·build)
#     mkpc        설치기의 계획 읽기 함수만 꺼낸 $T/pc.sh(install·build)
#     mkapk       가짜 Alpine 패키지(fetch·build)
# 다른 영역에서도 쓰는 도우미 함수(ts·pset·stsh·prun·sha256 등)는 정의만 여기에 둔다(정의는 아무것도 만들지 않음)
# .env.local에서는 HMGAPI_SRC·ANDROID_HOME만 읽는다. 테스트가 부르는 build.sh는 .env.local을 읽지 않게 한다
# (NX4_BUSYBOX 같은 개인 설정이 섞이면 테스트 결과가 PC마다 달라진다)
. "$B/scripts/local-env.sh"
nx4_env "$B" HMGAPI_SRC ANDROID_HOME
NX4_ENV_FILE=
export NX4_ENV_FILE
PKG=$B/mod
V=$(sed -n 's/^ *"version": *"\([^"]*\)".*/\1/p' $PKG/mod.json | head -1)
# 구문 검사에 쓰는 셸(static a)과 설치기 판 비교(install e1)를 차의 셸마다 돌릴 때 쓴다
KSHS=$(for s in mksh ksh dash; do command -v $s; done)
# USB 설치기가 내는 문구(static b의 흔적 검사와 install e3이 함께 씀)
KORPROJ_TEXT="NEMESIS에 Korea Projection이 설치되어 있어 설치하지 않았습니다. NEMESIS에서 Korea Projection을 지우고 내비를 재부팅한 뒤 다시 해 주세요. 아무것도 바꾸지 않았습니다."
NMS_TEXT="NEMESIS가 깔린 차에는 NX4 KOR를 설치하지 않습니다. NEMESIS를 지우기 전에 USB의 README.txt를 꼭 읽어 주세요. 아무것도 바꾸지 않았습니다."
# 칩 없는 차의 커널 줄: 순정 bcmdhd가 이번 부팅에 칩 켜기를 포기함(status h·i, dongle l·l2)
DHDL="<4>[   18.039191] failed to power up DHD generic adapter, max retry reached**"

# --- 결과 ---
# 결과 줄은 화면에 내고, 입구가 NX4_TEST_RUN을 주었으면 그 영역의 결과 파일(<영역>.results)에도 적는다. 입구는 화면 출력이 아니라 이
# 파일로 세고 견준다: 실패한 테스트 뒤 "|| cat <출력>"으로 내는 다른 출력(JVM 테스트의 ok·FAIL 줄 등)이 섞이지 않게(PR #142 리뷰 1).
# 결과마다 파일에 한 줄 덧붙이기(셸 안 리디렉션, 프로세스 없음)라 비용은 없다시피 하다
_lib_res() { echo "$1"; [ -z "$NX4_TEST_RUN" ] || echo "$1" >> "$NX4_TEST_RUN/$AREA.results"; }
ok() { _lib_res "ok   $1"; oks=$((oks+1)); }
# bad는 1을 돌려준다: check "…" '…' || cat <출력> 의 cat이 실패할 때만 돈다(PR #74 리뷰 7. 전에는 늘 0이라 돌지 않았음)
bad() { _lib_res "FAIL $1"; fails=$((fails+1)); return 1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# 건너뛴 테스트: 까닭과 함께 "skip <무엇>(<까닭>)". 끝 줄에 수를 낸다
skip() { _lib_res "skip $1"; skips=$((skips+1)); }
# 구간별 걸린 시간과 ok·FAIL 수(#124). part <이름>: 앞 구간을 닫고 새 구간을 연다(area_end가 마지막을 닫음). 입구가 모아
# 끝에 구간마다 한 줄과 영역별 합을 낸다. 구간마다 date 한 번이라 비용은 없다시피 하다
part() {
  _lib_now=$(date +%s)
  [ -z "$_lib_pn" ] || printf '%s\t%s\t%s\t%s\t%s\n' $((_lib_now - _lib_pt)) $((oks - _lib_po)) $((fails - _lib_pf)) "$AREA" "$_lib_pn" >> $T/parts
  _lib_pn=$1; _lib_pt=$_lib_now; _lib_po=$oks; _lib_pf=$fails
}
# area_begin <영역>: 그 영역의 테스트 폴더 ${T}를 TMPDIR 아래에 만들고(#124: 고정 /tmp가 아닌 그 사용자·세션의 임시 폴더, 영역마다 따로라
# 영역끼리 파일을 함께 쓰지 않음) 가짜 도구를 둔다. 맥의 TMPDIR은 /로 끝나므로 떼어 낸다(그대로 두면 경로에 //가 생겨, 경로를
# cd·pwd로 고쳐 쓰는 스크립트(qemu-dongle-test.sh)의 출력과 글자로 견주는 검사가 틀림). KEEP=1: 테스트 폴더를 남긴다(실패 원인 보기).
# 폴더 이름에 영역 이름을 넣지 않는다: 출력·목록에 섞인 경로가 "watch"·"nochip" 같은 낱말 찾기에 걸리지 않게(PR 3, donglewatch의
# ls 검사가 경로의 donglewatch에 걸려 실패함)
area_begin() {
  AREA=$1
  _lib_td=${TMPDIR:-/tmp}; _lib_td=${_lib_td%/}
  T=$(mktemp -d "${_lib_td:-/tmp}/nx4-kor-test.XXXXXX")
  if [ -n "$KEEP" ]; then echo "테스트 폴더($AREA): $T"; else trap 'rm -rf $T' EXIT; fi
  fails=0; oks=0; skips=0; _lib_aT0=$(date +%s); _lib_pn=; : > $T/parts
  fake_bin
}
# area_end: 마지막 구간을 닫고 영역의 한 줄을 낸다. FAIL이 있으면 종료 코드 1. 입구가 준 NX4_TEST_RUN 폴더에 구간 시간(<영역>.parts)과
# 영역의 셈(<영역>.count: ok FAIL skip 수)을 남긴다(입구는 셈이 없으면 영역이 끝까지 돌지 않은 것으로 보고, 셈이 결과 파일의 줄 수와
# 다르면 실패로 봄: 서브셸 안의 결과처럼 영역이 세지 못한 것). 영역 파일을 직접 돌리면 구간 시간을 화면에 낸다
area_end() {
  part ""
  if [ -n "$NX4_TEST_RUN" ]; then cp $T/parts "$NX4_TEST_RUN/$AREA.parts"; echo "$oks $fails $skips" > "$NX4_TEST_RUN/$AREA.count"
  else awk -F'\t' '{ printf "  %4d초  ok %3d%s  %s\n", $1, $2, ($3 > 0 ? "  FAIL " $3 : ""), $5 }' $T/parts
  fi
  echo "영역 $AREA 끝: ok ${oks}개, FAIL ${fails}개, skip ${skips}개, $(( $(date +%s) - _lib_aT0 ))초"
  if [ $fails = 0 ]; then exit 0; else exit 1; fi
}

# --- 가짜 도구(area_begin이 부름) ---
# hmgapid, pm, am, getprop, settings, svc, bb, 진단의 mv·sync·sleep($T/tb). 서비스 래퍼는 가짜 스크립트를 부르게 해서 넘기는
# 값을 보고, preun.sh·status.sh(svc/lib.sh)는 진짜를 돌린다
fake_bin() {
# --- 가짜 도구 ---
mkdir -p $T/bin
HD=$T/root/data/hmgapi
cat > $T/bin/hmgapid <<E
#!/bin/sh
echo "hmgapid \$*" >> $T/calls
H=\${HMGDATA:-$HD}
case "\$1 \$2" in
  # ping.fails: 남은 실패 횟수(부를 때마다 1 줄임, always면 늘 실패). 없으면 답함
  "ping "*)
    f=\$(cat $T/ping.fails 2>/dev/null)
    [ "\$f" = always ] && { echo "hmgapid: not running" >&2; exit 1; }
    case "\$f" in ''|0) exit 0 ;; esac
    echo \$((f - 1)) > $T/ping.fails; echo "hmgapid: not running" >&2; exit 1 ;;
  "engine install")
    # zip의 mod.json id 폴더에 푼다(꺼 둔 표시 .disabled는 남김). install-fail은 모든 설치를, install-fail-<id>는 그 모드만 거절
    [ -f $T/install-fail ] && { echo "refused: test"; exit 1; }
    rm -rf $T/inst.tmp; mkdir -p $T/inst.tmp
    (cd $T/inst.tmp && unzip -q "\$3") || exit 1
    id=\$(sed -n 's/^ *"id": *"\([^"]*\)".*/\1/p' $T/inst.tmp/mod.json | head -1)
    [ -f $T/install-fail-\$id ] && { echo "refused: test \$id"; exit 3; }
    dis=; [ -f \$H/mods/\$id/.disabled ] && dis=1
    rm -rf \$H/mods/\$id; mkdir -p \$H/mods; mv $T/inst.tmp \$H/mods/\$id
    [ -n "\$dis" ] && : > \$H/mods/\$id/.disabled
    [ "\$id" = nx4-kor ] && : > $T/app-ready
    echo "installed \$id"; exit 0 ;;
  "engine remove") rm -rf \$H/mods/\$3; [ "\$3" = nx4-kor ] && rm -f $T/app-ready; echo "removed \$3"; exit 0 ;;
  # 계획: n번째 부름에 plan.out.<n>이 있으면 그것을, 없으면 plan.out을 보인다(부른 횟수는 plan.n)
  "engine plan")
    n=\$((\$(cat $T/plan.n 2>/dev/null || echo 0) + 1)); echo \$n > $T/plan.n
    if [ -f $T/plan.out.\$n ]; then cat $T/plan.out.\$n; else cat $T/plan.out 2>/dev/null; fi
    exit \$(cat $T/plan.rc.\$n 2>/dev/null || cat $T/plan.rc 2>/dev/null || echo 0) ;;
  "engine apply") exit \$(cat $T/apply.rc 2>/dev/null || echo 0) ;;
  "engine map-car")
    case "\$3" in
      --forget) rm -f \$H/state/local-map.json; echo "forgotten: /data/hmgapi/state/local-map.json"; exit 0 ;;
      --write)
        cat $T/mapcar.out 2>/dev/null
        [ -f $T/mapcar.writes ] && { mkdir -p \$H/state; echo '{"whole": true}' > \$H/state/local-map.json; }
        exit \$(cat $T/mapcar.rc 2>/dev/null || echo 0) ;;
    esac ;;
  # 통과하면 HMG-API처럼 state/map-check.json에 ok를 남긴다
  "engine verify-map")
    r=\$(cat $T/verify.rc 2>/dev/null || echo 0)
    [ "\$r" = 0 ] && { mkdir -p \$H/state; echo '{"ok": true}' > \$H/state/map-check.json; }
    exit \$r ;;
  "enable "*) rm -f \$H/mods/\$2/.disabled; echo "enabled (apply to change files)"; exit 0 ;;
  "engine status") cat $T/status.out 2>/dev/null || echo "nothing"; exit 0 ;;
  "engine report")
    # 진단(diag.sh)의 걸린 시간 테스트: dguptime.next가 있으면 Car Report를 만드는 동안 시간이 흐른 것처럼 부팅 뒤 초를 바꾼다
    [ ! -f $T/dguptime.next ] || mv $T/dguptime.next $T/dguptime
    mkdir -p \$H/public/reports; echo '{"report": "test"}' > \$H/public/reports/car-report-test.json; echo "# test" > \$H/public/reports/car-report-test.md
    echo "report: car-report-test"; echo "saved: /data/hmgapi/public/reports/car-report-test.json"; exit 0 ;;
  "service-stop "*) rm -f $T/ap-running; echo "stop: asked"; exit 0 ;;
  "service-start "*) echo "start: asked"; exit 0 ;;
  "services "*) [ -f $T/ap-running ] && echo "nx4-kor ap running 123 0"; echo "nx4-kor launch stopped 0 0"; exit 0 ;;
esac
exit 0
E
# pm list features: $T/features(한 줄에 feature:<이름>)가 지금 켜진 순정 기능. 없으면 아무것도 없음
cat > $T/bin/pm <<E
#!/bin/sh
echo "pm \$*" >> $T/calls
[ "\$1" = path ] && [ -f $T/app-ready ] && echo "package:/data/app/io.github.jayparklab.nx4kor-1.apk"
[ "\$1 \$2" = "list features" ] && cat $T/features 2>/dev/null
exit 0
E
cat > $T/bin/am <<E
#!/bin/sh
echo "am \$*" >> $T/calls
case "\$*" in
  # 관리 앱이 열릴 때의 설치 진행 기록을 남긴다(USB 설치기가 쓰는 중인 기록의 꼴을 본다)
  *StatusActivity*) cp $T/root/data/local/tmp/nx4-kor-progress.txt $T/prog-at-open 2>/dev/null ;;

esac
exit 0
E
cat > $T/bin/getprop <<E
#!/bin/sh
case "\$1" in
  ro.build.product) echo \${FAKE_PROD:-NX4.KOR.0000.V039.001.260902} ;;
  sys.boot_completed) echo 1 ;;
  persist.sys.iap2.wifi) [ -f $T/iap2 ] && echo t ;;
  *) echo ;;
esac
E
cat > $T/bin/settings <<E
#!/bin/sh
echo "settings \$*" >> $T/calls
[ "\$1" = get ] && echo 1
exit 0
E
cat > $T/bin/svc <<E
#!/bin/sh
echo "svc \$*" >> $T/calls
E
# busybox 대신: 받은 명령을 그대로 실행
printf '#!/bin/sh\ncommand -v "$1" >/dev/null 2>&1 || exit 127\nexec "$@"\n' > $T/bin/bb
chmod +x $T/bin/*
P0=$T/bin:/usr/bin:/bin:/usr/sbin:/sbin
# The car's toolbox mv takes no options: "mv -f a b" fails with "failed on '-f' - No such file or directory" and moves nothing
# (2.2.0-beta.5, #121). diag.sh runs in front of this shim, so a bare mv with an option fails the test the way it fails on the car.
# 진단 결과 파일(nx4-kor-diag.txt)로 옮길 때마다 그 내용을 $T/pubs에 남긴다(블록 끝 ---). 관리 앱이 1초마다 읽는 진행(단계·%)이
# 차례대로 오르는지 본다(2026-12-03 진행 화면)
# 결과 파일 쓰기(PUB 상태 %), 임시 사본 이름 바꾸기(REN), sync(SYNC)의 차례도 $T/order에 남긴다. 완료(done)가 마지막 sync 뒤에만
# 오는지 본다: 관리 앱은 완료를 보면 "이제 USB를 빼도 됩니다"를 보인다(PR #134 리뷰 3)
mkdir -p $T/tb
cat > $T/tb/mv <<E
#!/bin/sh
case "\$1" in -*) echo "failed on '\$1' - No such file or directory" >&2; exit 1 ;; esac
case "\$2" in */nx4-kor-diag.txt)
  { cat "\$1"; echo ---; } >> $T/pubs 2>/dev/null
  read -r _i _s _r < "\$1"; echo "PUB \$_s \$(sed -n 's/^pct=//p' "\$1")" >> $T/order ;;
esac
case "\$1" in .*.partial) echo REN >> $T/order ;; esac
exec /bin/mv "\$@"
E
cat > $T/tb/sync <<E
#!/bin/sh
echo SYNC >> $T/order
E
# sleep: 진짜 sleep 그대로(exec라 pid가 같음). 띄울 때 "<pid> <인자>"를 $T/tb-sleep.pids에 남긴다. 진단이 멈춘 덤프(가짜 dumpsys의
# sleep 37·38)를 죽였는지를 기계 전체의 ps 대신 이 테스트가 띄운 pid로만 본다(#124: 같은 기계에서 함께 도는 다른 테스트의 sleep과
# 섞이지 않게). tbsleep_ran <초>: 그 인자로 띄운 적이 있으면 참(검사가 헛돌지 않게: 가짜 sleep을 거치지 않으면 아무것도 남지 않음).
# tbsleep_alive <초>…: 그 인자로 띄운 것 중 아직 살아 있는 것이 있으면 참
cat > $T/tb/sleep <<E
#!/bin/sh
echo "\$\$ \$*" >> $T/tb-sleep.pids
exec $(command -v sleep) "\$@"
E
chmod +x $T/tb/mv $T/tb/sync $T/tb/sleep; : > $T/tb-sleep.pids
tbsleep_ran() { grep -qx "[0-9]* $1" $T/tb-sleep.pids; }
tbsleep_alive() {
  while read -r _sp _sa; do
    case " $* " in *" $_sa "*) ! kill -0 "$_sp" 2>/dev/null || return 0 ;; esac
  done < $T/tb-sleep.pids
  return 1
}
echo test-boot-id > $T/bootid
echo "100.00 50.00" > $T/uptime

# 가짜 모드 폴더: 래퍼(svc/launch.sh·env.sh, bin/uninstall.sh)는 진짜, 나머지 스크립트 자리에는 받은 환경을 적는 가짜.
# 가짜 preun.sh는 진짜처럼 삭제 때 HMG-API에서 이 모드를 뺀다
mkfix() {
  rm -rf $1; mkdir -p $1; cp -R $PKG/. $1/
  for s in bin/status.sh; do
    printf '#!/bin/sh\necho "%s NX4_APP=$NX4_APP APP=$APP BK=$BK APLOG=$APLOG NX4_UPDATE=$NX4_UPDATE NX4_APLOG=$NX4_APLOG" >> %s/stublog\necho "out of %s"\n' $s $T $s > $1/$s
  done
  printf '#!/bin/sh\necho "scripts/preun.sh NX4_APP=$NX4_APP APP=$APP BK=$BK APLOG=$APLOG NX4_UPDATE=$NX4_UPDATE NX4_APLOG=$NX4_APLOG" >> %s/stublog\n[ "$NX4_UPDATE" = 1 ] || { command -v hmgapid >/dev/null 2>&1 && hmgapid engine remove nx4-kor >/dev/null; }\nexit 0\n' $T > $1/scripts/preun.sh
  mkdir -p $1/app; echo apk > $1/app/NX4KOR.apk
}

F=$T/mod; mkfix $F
}

# --- USB 설치기(install·diag) ---
# mod.json 고치기: 키=값(값이 -면 뺌, conflicts=<id>는 그 id 하나의 목록)
modset() { python3 -I - "$@" <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p))
for kv in sys.argv[2:]:
    k, _, v = kv.partition("=")
    if v == "-": m.pop(k, None)
    elif k == "conflicts": m[k] = [v]
    else: m[k] = v
json.dump(m, open(p, "w"), indent=2)
PY
}
# 가짜 공식 무선 모드: 폴더 $WM(mod.json), 판 $WV(fetch-wireless.sh의 WV), zip $WZF. $NEEDV: 설치기의 최소 HMG-API 판
mkwireless() {
  NEEDV=$(sed -n 's/^HMG_MIN=//p' $B/usb/troubleShooter)
  WV=$(sed -n 's/^WV=//p' $B/scripts/fetch-wireless.sh)
  WM=$T/wmod; mkdir -p $WM
  printf '{\n  "id": "wireless-carplay-aa",\n  "name": "Wireless CarPlay + Android Auto",\n  "version": "%s",\n  "hmgapi": ">=%s",\n  "authors": ["VysseCodes"]\n}\n' $WV $NEEDV > $WM/mod.json
  WZF=$T/fw-wireless.zip; rm -f $WZF; (cd $WM && zip -q -r $WZF .)
}
# 스틱: $U(=$T/usb0)의 NX4 폴더 $K, 가짜 차의 루트 $R, 진행 기록 $PG. 계획 파일 plan-same·plan-new를 둔다
mkstick() {
R=$T/root; U=$T/usb0; K=$U/NX4; PG=$R/data/local/tmp/nx4-kor-progress.txt
mkwireless
# 차에는 HMG-API가 있다($HD: 설치기가 HMGDATA로 봄. HMG-API가 없는 차는 테스트가 mv로 치워 흉내냄)
# 스틱: nx4-kor payload는 2.1.0 꼴(공식 무선 모드와 충돌을 선언하지 않음), 공식 무선 모드는 고정한 판(가짜 zip과 그 mod.json)
mkdir -p $R/data/local/tmp $HD/mods $K/install/payload $K/wireless
cp -R $F/. $K/install/payload/; modset $K/install/payload/mod.json conflicts=-
(cd $K/install/payload && zip -q -r $K/install/hmgapi-nx4-kor.zip .)
(cd $WM && zip -q -r $K/wireless/wireless-carplay-aa.zip .); cp $WM/mod.json $K/wireless/mod.json
# 옛 2.0.x 되돌리기(build.sh가 태그 v2.0.4-beta.1에서 꺼내 넣는 NX4/legacy-2.0)를 흉내: 부른 위치·인자와 busybox를 받았는지 적고
# 기록 폴더를 지우는 가짜 uninstall.sh. 없는 스틱은 mv로 치워 흉내낸다(legoff·legon)
mkdir -p $K/legacy-2.0/bin
printf '{\n  "id": "nx4-kor",\n  "version": "2.0.4-beta.1",\n  "conflicts": [\n    "wireless-carplay-aa"\n  ]\n}\n' > $K/legacy-2.0/mod.json
printf '#!/bin/sh\nbb=; [ -f "$NX4_APP/bin/busybox" ] && bb=yes\necho "legacy-uninstall NX4_APP=$NX4_APP bb=$bb $*" >> %s/stublog\nrm -rf $NX4_ROOT\nexit 0\n' $T > $K/legacy-2.0/bin/uninstall.sh
echo "v2.0.4-beta.1 0000000" > $K/legacy-2.0/SOURCE
# HMG-API rc.8 계획: 늘 나오는 설명 줄(설치기가 변경으로 보지 않음)과 same뿐이라 적용할 것이 없다
cat > $T/plan-same <<'P'
same     /system/etc/permissions/com.hkmc.software.connectivity.carplay_wireless.xml [wireless-carplay-aa]
same     setting prop/persist.sys.iap2.wifi = t [wireless-carplay-aa]
WARNING: wireless-carplay-aa: this head unit isn't in its system list; overrides.ignore_system is set, going on at your own risk
app      io.github.jayparklab.nx4kor (app/NX4KOR.apk) [nx4-kor]
service  nx4-kor/ap as root, at android, restarted if it stops [nx4-kor]
home Wi-Fi  off
wifi     the projection AP up from boot, once each boot, unless a Wi-Fi client is on [wireless-carplay-aa]
network  no cellular [wireless-carplay-aa]
projection Android Auto density 160 [wireless-carplay-aa]
hooks    framework.context_impl.start_service: wireless-carplay-aa (replace), nx4-kor (observe) share it
P
# 처음 설치: 우리 두 모드의 변경(한 파일을 두 모드가 함께 바꾸는 줄 포함)과 설명 줄
{ echo 'change   /system/lib/libCarPlayCore.so [wireless-carplay-aa] -> 0123   [restart the head unit]'
  echo 'change   /system/onebin/nx4hev_kr/featurexml.cfg [nx4-kor, wireless-carplay-aa] -> 4567   [restart the head unit]'
  echo 'setting  prop/persist.sys.iap2.wifi = t [wireless-carplay-aa]'
  cat $T/plan-same; } > $T/plan-new
}
legoff() { mv $K/legacy-2.0 $T/legacy.away; }
legon() { mv $T/legacy.away $K/legacy-2.0; }
# 설치된 공식 무선 모드를 흉내: $1 판, $2 이름(기본 공식)
wmod() { mkdir -p $HD/mods/wireless-carplay-aa; printf '{\n  "id": "wireless-carplay-aa",\n  "name": "%s",\n  "version": "%s"\n}\n' "${2:-Wireless CarPlay + Android Auto}" $1 > $HD/mods/wireless-carplay-aa/mod.json; }
# 설치된 옛 NX4 KOR 2.0.x를 흉내(공식 무선 모드와 충돌 선언): $1 판. 그 판 자신의 bin/uninstall.sh는 부른 위치·인자를 적고
# 기록 폴더를 지우는 가짜(2.0.x는 Wi-Fi 잠금 등을 되돌린 뒤 지운다). 저장소의 uninstall.sh(2.1.0)와 상관없이 설치기의 차례만 본다
oldmod() {
  rm -rf $HD/mods/nx4-kor; mkdir -p $HD/mods; cp -R $F $HD/mods/nx4-kor; modset $HD/mods/nx4-kor/mod.json conflicts=wireless-carplay-aa version=$1
  printf '#!/bin/sh\necho "old-uninstall NX4_APP=$NX4_APP $*" >> %s/stublog\nrm -rf $NX4_ROOT\nexit 0\n' $T > $HD/mods/nx4-kor/bin/uninstall.sh
}
# 설치된 nx4-kor가 공식 무선 모드와 충돌을 선언하는가(옛 2.0.x 꼴)
old_conf() { grep -q '"conflicts"' $HD/mods/nx4-kor/mod.json; }
# 설치기는 스틱의 NX4/install.log에 이어 쓴다. 테스트마다 그 회의 기록만 보도록 지우고 돌린다(KEEPLOG=1이면 남김)
# TSX: 그 회에만 더 줄 환경(예: HMG-API 기다리기의 짧은 시간)
ts() { : > $T/calls; rm -f $PG $T/prog-at-open; [ -n "$KEEPLOG" ] || rm -f $K/install.log; (env -u NX4_APP $TSX PATH=$P0 ROOT=$R HMGAPID=$T/bin/hmgapid NX4_USB_DIRS="$1" NX4_APP_WAIT=4 BOOT_ID=$T/bootid UPTIME=$T/uptime sh $B/usb/troubleShooter) > $T/ts.out 2>&1; echo $? > $T/ts.rc; }
pg() { sed -n "s/^$1=//p" $PG; }
# 호출 기록에서 그 줄이 처음 나온 위치(없으면 99999)
at() { _n=$(grep -n -- "$1" $T/calls | head -1 | cut -d: -f1); echo ${_n:-99999}; }
# 계획을 정한다: $1은 늘, 그 뒤는 2번째·3번째… 부름(plan.out.<n>)
pset() { rm -f $T/plan.out.* $T/plan.rc.* $T/plan.n; cp $T/$1 $T/plan.out; shift; _n=2; for _p in "$@"; do cp $T/$_p $T/plan.out.$_n; _n=$((_n+1)); done; return 0; }
# 처음 설치처럼: map 없음, map-car --write가 map을 씀, verify-map 통과
mapnew() { rm -rf $HD/state $T/verify.rc; echo "written: /data/hmgapi/state/local-map.json (this car's own map, status probed): run \`hmgapid engine verify-map\`, then restart, for its hooks" > $T/mapcar.out; : > $T/mapcar.writes; rm -f $T/mapcar.rc; }
# 진단 기록(diag)은 읽기만 하는 engine status·report를 부른다. "엔진을 부르지 않음"은 그 둘을 빼고 본다
engcalls() { grep -v -E "^hmgapid engine (status|report)$" $T/calls | grep -q "engine"; }
# 진단 기록 폴더(NX4/diag/<시각>) 하나: 테스트 전에 rm -rf $K/diag 해 두고 그 회의 것만 본다
dg() { echo $K/diag/*; }
# 처음 설치처럼(같은 판의 nx4-kor·공식 무선 모드 없음, 계획 plan-new, map 없음)
gfresh() { rm -rf $HD/mods/nx4-kor $HD/mods/wireless-carplay-aa; pset plan-new; mapnew; }
# 설치기의 계획 읽기 함수(plan_ours·plan_check)만 꺼낸다(install e1이 차의 셸마다, build u4가 HMG-API 엔진의 실제 계획으로 돌림)
mkpc() { sed -n '/^plan_ours() {/,/^}/p;/^plan_check() {/,/^}/p' $B/usb/troubleShooter > $T/pc.sh; }

# --- preun.sh·status.sh(status·dongle·build) ---
mkpkg() {
# 차의 PATH로 바꾸는 맨 윗줄만 시험용 PATH로 바꾼 사본으로 돌린다. 나머지는 그대로
TP=$T/pkg; rm -rf $TP; cp -R $PKG $TP
for f in svc/lib.sh scripts/preun.sh bin/status.sh; do
  sed "s#^export PATH=.*#export PATH=$P0#" $PKG/$f > $TP/$f
done
}
# preun.sh: 업데이트 갈래. 작업 폴더·관리 앱 파일만 지우고, 진행 기록(USB 설치기가 씀)·알림은 둔다
prun() { (env PATH=${PP:-$P0} BB_SYS=$T/bin/bb NX4_APP=$TP W=$T/uw HINT=$T/uhint PROG=$T/uprog NOTICE=$T/unotice RBRES=$T/urbres NOCHIP=$T/unochip HMGDATA=$T/uh BOOT_ID=$T/bootid "$@" sh $TP/scripts/preun.sh) > $T/pu.out 2>&1; echo $? > $T/pu.rc; }
pureset() {
  rm -rf $T/uw $T/uh; mkdir -p $T/uw $T/uh/mods/nx4-kor; : > $T/uw/watch.until
  for f in uhint uprog unotice urbres unochip; do echo x > $T/$f; done
  echo '{"id": "nx4-kor"}' > $T/uh/mods/nx4-kor/mod.json; : > $T/uh/installed.txt; : > $T/calls
}
mkstatus() {
# 가짜 ps: $T/ps.out이 있으면 그 줄(PID … 명령), 없으면 이 PC의 ps. hostapd·wpa_supplicant가 도는지만 본다
printf '#!/bin/sh\nif [ -f %s/ps.out ]; then echo "PID USER TIME COMMAND"; cat %s/ps.out; else exec /bin/ps "$@"; fi\n' $T $T > $T/bin/ps; chmod +x $T/bin/ps
SH=$T/sh
# 순정 AP 설정(softap.conf 형식 3: int, writeUTF 문자열 S1 일반 핫스팟 SSID, S2 카플레이 SSID, S3, S4 비밀번호)
python3 - $T/softap.conf <<'PY'
import struct, sys
d = struct.pack(">i", 3)
for s in (b"NX4 Hotspot", b"CarPlayNX4", b"x", b"SECRETPW123"):
    d += struct.pack(">H", len(s)) + s
open(sys.argv[1], "wb").write(d)
PY
}
stsh() {
  (env PATH=$P0 BB=$T/bin/bb APP=$TP W=$T/sw HMGDATA=$SH PROG=$T/sprog BOOT_ID=$T/bootid UPTIME=$T/suptime \
     WIFI_SEEN=$T/wifiseen SDIO=$T/nosdio SYSNET=$T/sysnet PROCNET=$T/procnet PROC=$T/sproc STATUS=$T/status.txt SRC=$T/softap.conf \
     HMGINST=$T/sinst HMGLOG=$T/shlog HOOKSTARTS=$T/shook/starts NX4_DMESG=$T/sdmesg NOCHIP=$T/snochip USBDEV=$T/susb DONGLE=$T/sdongle "$@" sh $TP/bin/status.sh) > $T/st.out 2>&1
}
sv() { sed -n "s/^$1=//p" $T/status.txt; }
# 준비된 차: HMG-API 1.1.0(훅 켜짐, map 확인됨), 공식 모드 2.2.0이 켜지고 훅이 켜짐, 무선 기능·순정 핫스팟 기능 켜짐,
# 프로젝션 AP 요청이 있고 이번 부팅에 떠서 netd(99)가 띄운 hostapd(1234)가 카플레이 SSID(S2)로 돎, Wi-Fi 칩을 본 기록
streset() {
  rm -rf $SH $T/sw $T/sproc $T/sysnet $T/procnet $T/shlog $T/sprog $T/status.txt $T/ps.out $T/wifiseen $T/shook $T/snochip $T/susb $T/sdongle
  mkdir -p $SH/mods/wireless-carplay-aa $SH/state $SH/wifi $SH/settings $T/sw $T/sproc/1234 $T/sproc/99 $T/sysnet/wlan0 $T/procnet $T/shlog $T/shook
  printf '{\n  "id": "wireless-carplay-aa",\n  "version": "2.2.0"\n}\n' > $SH/mods/wireless-carplay-aa/mod.json
  printf 'version 1.1.0\nbuild x\n' > $T/sinst
  printf '%s\n' feature:com.hkmc.software.connectivity.carplay_wireless feature:com.hkmc.software.connectivity.androidauto_wireless \
    feature:com.hkmc.software.wifihotspot > $T/features
  printf '%s\n' "11-23 06:00:01.000 I/HMG-API: hook map: verified for hyundai/nx4/kor/260902, hooks on" \
    "11-23 06:00:02.000 I/HMG-API: mods: wireless-carplay-aa: this mod is for other cars; overrides.ignore_system is set, loading it at the owner's risk" \
    "11-23 06:00:02.000 I/HMG-API: mods: loaded wireless-carplay-aa 2.2.0" \
    "11-23 06:00:02.000 I/HMG-API: mods: loaded nx4-kor $V" > $T/shlog/log.log
  echo "projection wireless-carplay-aa" > $SH/state/wifi.txt
  cat $T/bootid > $SH/wifi/ap.boot
  : > $T/wifiseen; : > $T/sdmesg
  echo "100.00 50.00" > $T/suptime
  echo "1234 root 0:00 hostapd -e /data/misc/wifi/entropy.bin $T/hapd.conf" > $T/ps.out
  echo "1234 (hostapd) S 99 1234" > $T/sproc/1234/stat; echo "99 (netd) S 1 99" > $T/sproc/99/stat
  printf 'hostapd\0-e\0/data/misc/wifi/entropy.bin\0%s\0' $T/hapd.conf > $T/sproc/1234/cmdline
  printf 'interface=wlan0\nssid=CarPlayNX4\nwpa_passphrase=SECRETPW123\n' > $T/hapd.conf
}
# 지금 Wi-Fi AP가 없는 차(hostapd·wlan0 없음)
noap() { : > $T/ps.out; rm -rf $T/sysnet/wlan0; }
# usbdev <폴더> <이름> <vendor> <product> [devnum]: 가짜 /sys/bus/usb/devices의 장치 하나. 옆 숨은 폴더(.new-<이름>, 서비스의
# $USBDEV/* 글롭에 걸리지 않음)에 다 만든 뒤 mv로 한 번에 놓는다(sysfs처럼 장치와 그 파일이 함께 보임). 서비스가 도는 중에 뒤에서
# 꽂을 때 반쯤 만든 장치(devnum 없음)를 읽지 않게(규칙 7). 이미 있으면 옛 것도 한 번에 뺀 뒤(usbgone) 바꿔 놓는다(PR #147 리뷰 14:
# rm -rf는 반쯤 지운 장치를 남김). devnum 없이 부르면 번호 없는 장치를 놓는다
# (빠지는 순간의 장치를 일부러 만들 때, dgnonum)
usbdev() {
  rm -rf $1/.new-$2; mkdir -p $1/.new-$2; echo $3 > $1/.new-$2/idVendor; echo $4 > $1/.new-$2/idProduct
  [ -z "$5" ] || echo $5 > $1/.new-$2/devnum
  usbgone $1 $2; mv $1/.new-$2 $1/$2
}
# usbgone <폴더> <이름>: 그 장치를 한 번에 뺀다(mv로 숨긴 뒤 지움). rm -rf는 파일을 하나씩 지워 devnum만 없는 장치가 한동안
# 남는다. 한 번에 빼도 서비스가 장치의 파일을 하나씩 읽는 사이에 빠지면 devnum만 못 읽는 일은 남는다(차의 sysfs도 같음). 그것은
# 서비스 쪽에서 막는다(svc/dongle.sh 5의 기다림, #149). 테스트 쪽은 그 순간을 늘리지 않을 뿐이다
usbgone() { rm -rf $1/.gone-$2; mv $1/$2 $1/.gone-$2 2>/dev/null; rm -rf $1/.gone-$2; }

# --- 동글(dongle·donglestock·donglewatch·donglenow): mkpkg·mkstatus 뒤에 부른다 ---
# svc/dongle.sh를 가짜 /sys·/proc·mountinfo로 돌린다. ${DA}는 이 모드가 차에 놓인 자리(묶음 사본 ${TP}를 dgreset이 복사)
mkdongle() {
# 가짜 mount·umount: 받은 명령을 $T/mcalls에 적고, 가짜 mountinfo($MOUNTINFO)에 줄을 더하거나 뺀다. mountinfo의 4번째 칸은
# 원본 파일 시스템 안의 경로처럼 앞의 ${FAKEDATA}를 뗀다(차: /data의 /hmgapi/mods/nx4-kor/drivers/<드라이버>/bcmdhd.ko)
cat > $T/bin/mount <<E
#!/bin/sh
echo "mount \$*" >> $T/mcalls
[ -n "\$MOUNT_FAIL" ] && exit 1
[ "\$1" = -o ] && [ "\$2" = bind ] || exit 1
echo "99 20 179:13 \${3#\$FAKEDATA} \$4 rw,relatime shared:20 - ext4 /dev/block/data rw" >> "\$MOUNTINFO"
E
cat > $T/bin/umount <<E
#!/bin/sh
echo "umount \$*" >> $T/mcalls
[ -n "\$UMOUNT_FAIL" ] && exit 1
awk -v p="\$1" '\$5 == p { last = NR } { l[NR] = \$0 } END { for (i = 1; i <= NR; i++) if (i != last) print l[i] }' "\$MOUNTINFO" > "\$MOUNTINFO.t"
mv "\$MOUNTINFO.t" "\$MOUNTINFO"
E
# 가짜 AP 도구(hooks.jar ApTool 자리): 받은 인자를 적고 Android처럼 두 줄을 낸다
# APTOOL_UP: 껐다 켜기가 HAL에 우리 드라이버를 올려 AP가 뜬 것처럼 wlan0(올라옴)과 hostapd를 만든다
cat > $T/bin/fakeaptool <<E
#!/bin/sh
echo "aptool \$*" >> $T/mcalls
[ -n "\$APTOOL_FAIL" ] && { echo "projection AP didn't come on (state 14)"; exit 1; }
[ -n "\$APTOOL_UP" ] && { mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags; echo "1234 root 0:00 hostapd x.conf" > $T/ps.out; }
echo "projection AP on"
echo "(it was 13)"
E
# 가짜 rmmod: 받은 명령과 그때의 initstate를 적고, 가짜 /proc/modules($PROCMOD)에서 그 줄을 뺀다(RMMOD_FAIL이면 실패)
cat > $T/bin/rmmod <<E
#!/bin/sh
echo "rmmod \$* \$(cat \$SYSMOD/\$1/initstate 2>/dev/null)" >> $T/mcalls
[ -n "\$RMMOD_FAIL" ] && exit 1
grep -v "^\$1 " "\$PROCMOD" > "\$PROCMOD.t"; mv "\$PROCMOD.t" "\$PROCMOD"
E
chmod +x $T/bin/mount $T/bin/umount $T/bin/fakeaptool $T/bin/rmmod
DM=$T/dm; DA=$DM/data/hmgapi/mods/nx4-kor
}
dgreset() {
  rm -rf $DM $T/dusb $T/dnet $T/dh $T/dsysmod $T/dslot $T/ddongle $T/mcalls $T/ps.out $T/dprocnet $T/dsdio $T/ddgres $T/dw $T/dproc $T/dnochip
  mkdir -p $DM/data/hmgapi/mods $T/dnet $T/dh/state $T/dh/wifi $T/dsysmod $T/dslot $T/dprocnet $T/dsdio
  echo "$DHDL" > $T/ddmesg   # 칩 없는 차: 순정 bcmdhd가 이번 부팅에 칩 켜기를 포기함
  cp -R $TP $DA
  for d in rtl88x2bu rtl8831bu; do mkdir -p $DA/drivers/$d; echo "fake $d" > $DA/drivers/$d/bcmdhd.ko; chmod 600 $DA/drivers/$d/bcmdhd.ko; done
  printf '0bda:b812 rtl88x2bu\n2357:012d rtl88x2bu\n0bda:b831 rtl8831bu\n0bda:b851 rtl8831bu\n' > $DA/drivers/usb-ids.txt
  echo stock > $T/dslot/bcmdhd.ko
  printf '%s\n' "20 1 179:12 / /system ro,relatime shared:20 - ext4 /dev/block/system ro" "21 1 179:13 / /data rw shared:21 - ext4 /dev/block/data rw" > $T/dmountinfo
  usbdev $T/dusb 1-1 1d74 3104; usbdev $T/dusb 4-1 0bda b831; echo 2 > $T/dusb/4-1/devnum   # 순정 LG 모뎀, 사용자 동글
  echo "projection wireless-carplay-aa" > $T/dh/state/wifi.txt
  : > $T/dmodules; : > $T/mcalls; : > $T/ps.out
  echo "3.00 1.00" > $T/duptime
}
dgrun() {
  (env PATH=$P0 BB=$T/bin/bb NX4_APP=$DA NX4_ROOT=$T/droot W=$T/dw BOOT_ID=$T/bootid UPTIME=$T/duptime WIFI_SEEN=$T/dseen SDIO=$T/dsdio NX4_DMESG=$T/ddmesg \
     SYSNET=$T/dnet HMGDATA=$T/dh USBDEV=$T/dusb KO_SLOT=$T/dslot/bcmdhd.ko MOUNTINFO=$T/dmountinfo FAKEDATA=$DM/data PROCMOD=$T/dmodules \
     SYSMOD=$T/dsysmod PROCNET=$T/dprocnet DONGLE=$T/ddongle DGRES=$T/ddgres NOCHIP=$T/dnochip NX4_APTOOL=$T/bin/fakeaptool NX4_DONGLE_POLL=0.1 NX4_DONGLE_SPOLL=0.1 \
     NX4_DONGLE_FTRIES=100 NX4_DONGLE_STRIES=200 NX4_DONGLE_LIVE=3 NX4_DONGLE_WLAN=1 NX4_DONGLE_AP=1 NX4_DONGLE_WATCH=0 \
     "$@" sh $DA/svc/dongle.sh) > $T/dg.out 2>&1; echo $? > $T/dg.rc
}
# dgours: HAL이 이 자리의 우리 드라이버를 올린 것처럼 /sys/module/bcmdhd/parameters/rtw_country_code를 만든다(lib.sh ours_loaded)
dgours() { mkdir -p $T/dsysmod/bcmdhd/parameters; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; }
# dgcycle: 서비스가 동글을 건 뒤(기록이 생긴 뒤, 최대 10초) HAL이 우리 드라이버를 올리고(dgours), 포트 전원을 껐다 켠 것처럼 동글이
# 떨어졌다(0.3초) 장치 번호 3으로 다시 붙고, 그 뒤 wlan0이 생김($1: flags, 기본 0x1003 올라옴). 우리 것이 올라 있어야 다시 붙은
# 동글에 wlan0이 생기므로 서비스는 wlan0을 기다린다. 기록을 기다리는 것은 바쁜 PC에서 서비스가 늦게 시작해 이미 바뀐 장치 번호를
# 처음 값으로 읽지 않게 하려는 것(PR #99 리뷰 중 그렇게 멈춤)
dgcycle() { ( _w=0; until [ -s $T/ddongle ] || [ $_w -ge 200 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; dgours; /bin/sleep 0.2; usbgone $T/dusb 4-1; /bin/sleep 0.3; usbdev $T/dusb 4-1 0bda b831 3; mkdir -p $T/dnet/wlan0; echo ${1:-0x1003} > $T/dnet/wlan0/flags ) & }
# dgnonum <새 번호>: dgcycle과 같되, 떨어질 때 장치 번호(devnum)만 없는 동글이 0.6초 보인다(빠지는 순간에 서비스가 devnum만 못 읽은
# 것과 같음, #149). 서비스는 0.1초마다 보므로 그 동글을 여러 번 읽고, 바로 뒤 다시 찾기도 번호 없이 읽는다. 다시 붙음으로 보지 않고
# 새 번호가 보일 때까지 기다려야 다시 붙음 줄이 "장치 번호 <처음> → <새 번호>"가 된다(고치기 전에는 번호가 빈 줄). 0.6초는 결과를
# 정하지 않는다: 서비스가 그 동안을 못 보고 지나가도 다시 붙음 줄은 같다(규칙 7). 서비스가 동글을 건 뒤에(기록이 생긴 뒤, 최대
# 20초: donglewatch에서는 지켜보기가 동글을 보고 --auto가 걸기까지 기다림) 한다
dgnonum() { ( _w=0; until [ -s $T/ddongle ] || [ $_w -ge 400 ]; do /bin/sleep 0.05; _w=$((_w+1)); done; dgours; /bin/sleep 0.2; usbdev $T/dusb 4-1 0bda b831; /bin/sleep 0.6; usbdev $T/dusb 4-1 0bda b831 $1; mkdir -p $T/dnet/wlan0; echo 0x1003 > $T/dnet/wlan0/flags ) & }
mounted() { awk -v p=$T/dslot/bcmdhd.ko '$5 == p { r = $4 } END { print r }' $T/dmountinfo; }
# --- 받기(fetch·build) ---
sha256() { python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$1"; }
# 가짜 Alpine 패키지(gzip tar): $1 파일, $2 그 안의 busybox 이름
mkapk() { python3 - "$@" <<'PY'
import io, sys, tarfile
out, name = sys.argv[1], sys.argv[2]
with tarfile.open(out, "w:gz") as t:
    for n, data in ((".PKGINFO", b"pkgname = busybox-static\n"), (name, b"\177ELF fake busybox\n")):
        i = tarfile.TarInfo(n); i.size = len(data); i.mode = 0o755
        t.addfile(i, io.BytesIO(data))
PY
}

# --- HMG-API 엔진(engine·build): HMGAPI_SRC가 있을 때만 부른다 ---
mkengine() {
HS=$(cd "$HMGAPI_SRC" && pwd)
mkdir -p $T/eh && javac --release 8 -Xlint:-options -nowarn -d $T/eh $HS/core/runtime/java/hmgapi/engine/*.java 2>/dev/null
}
