#!/bin/sh
# tests/mod/build.sh: scripts/build.sh와 만든 묶음의 HMG-API 엔진 설치(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh build
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin build
part "u3 scripts/build.sh"
if [ -n "$HMGAPI_SRC" ]; then
  mkengine
  java -cp $T/eh hmgapi.engine.Signing keygen $T/test-mod.key >/dev/null 2>&1
  echo "not a real apk" > $T/test.apk
  printf '\177ELF fake busybox' > $T/test-bb
  # HMG-API USB 묶음 흉내(HMGAPI/install/payload, ota_package.tar 안의 troubleShooter)
  mkdir -p $T/hu/HMGAPI/install/payload $T/hu/HMGAPI/updates; echo "# HMG-API troubleShooter" > $T/hu/troubleShooter; echo 1.1.0 > $T/hu/HMGAPI/install/payload/VERSION
  # HMG-API 릴리스 묶음처럼 HMG-API 앱용 업데이트·공식 모드 묶음(HMGAPI/updates)도 둔다(우리 묶음에서는 빠져야 함)
  echo zip > $T/hu/HMGAPI/updates/wireless-carplay-aa-2.2.0-rc.5.zip
  python3 -c 'import tarfile,sys; t=tarfile.open(sys.argv[1],"w"); t.add(sys.argv[2],"troubleShooter"); t.close()' $T/hu/ota_package.tar $T/hu/troubleShooter
  printf '[nemesis]\n' > $T/hu/NEMESIS.data; echo hmgapi > $T/hu/README.txt; rm $T/hu/troubleShooter
  (cd $T/hu && zip -q -r $T/hmgapi-usb.zip .)
  # hooks.jar: 빌드 테스트는 자리만 채운 파일로 본다(진짜 hooks.jar는 fit 영역이 만들고 dexdump로 봄)
  echo "placeholder hooks.jar" > $T/hooks.jar
  mkwireless; mkapk $T/fb-pkg.apk bin/busybox.static
  # 공식 무선 모드는 위 가짜 zip을 준다(받지 않음). 받는 길은 아래 NX4_WIRELESS_URL 테스트에서 본다
  # scripts/build.sh는 늘 bld로 부른다. 같은 HMGAPI_SRC를 쓰는 다른 빌드(함께 도는 테스트, 손 빌드)와는 build.sh가 잠근다
  # (build.sh "HMGAPI_SRC 잠금", #124). 잠금을 NX4_HMGAPI_LOCK_WAIT초(기본 300) 안에 못 얻어 build.sh가 멈추면 그 잠금은 이 테스트
  # 동안 풀리지 않는 것으로 보고, 남은 bld는 build.sh를 부르지 않고 같은 실패로 바로 남긴다(PR #140 리뷰 2: 빌드마다 다시 기다리지 않게)
  _bldstuck=
  bld() {
    if [ -n "$_bldstuck" ]; then echo "$_bldstuck" > $T/build.out; echo 1 > $T/build.rc; return; fi
    (HMGAPI_SRC=$HS NX4_MOD_KEY=$T/test-mod.key NX4_APK=$T/test.apk NX4_HOOKS_JAR=$T/hooks.jar HMGAPI_USB_ZIP=$T/hmgapi-usb.zip NX4_WIRELESS_ZIP=$WZF "$@" sh $B/scripts/build.sh) > $T/build.out 2>&1; echo $? > $T/build.rc
    _bldstuck=$(grep "^HMGAPI_SRC 잠금: .*멈춥니다" $T/build.out)
  }
  # HMGAPI_SRC 잠금(build.sh, PR #140 리뷰 2·3·4). 가짜 HMGAPI_SRC($FH)로 본다(진짜 HMGAPI_SRC의 잠금은 건드리지 않음). 가짜
  # mkmodpkg.sh는 모드 폴더를 묶어 out/packages에 두고, 부를 때마다 begin·end 줄을 $FH/mk.log에 남긴다(FAKE_MK_GATE를 주면 그
  # 파일이 생길 때까지 begin 뒤에서 멈춤, FAKE_MK_FAIL이면 묶음 없이 끝남). 기다림은 시간이 아니라 줄·파일로 맞춘다(PR #140 리뷰 5:
  # 부하가 커도 잠금이 맞으면 통과하게, #124 규칙 7). waitln <파일> <grep 패턴>: 그 줄이 나올 때까지 기다림(상한 30초)
  waitln() { _wi=0; until grep -q "$2" "$1" 2>/dev/null; do [ $_wi -lt 300 ] || return 1; /bin/sleep 0.1; _wi=$((_wi+1)); done; }
  FH=$T/fhs; FL=$FH/out/.nx4-kor-build.lock; mkdir -p $FH/tools
  cat > $FH/tools/mkmodpkg.sh <<'E'
#!/bin/sh
H=$(cd "$(dirname "$0")/.." && pwd)
echo "begin $$" >> $H/mk.log
[ -z "$FAKE_MK_GATE" ] || { i=0; until [ -e "$FAKE_MK_GATE" ] || [ $i -ge 300 ]; do /bin/sleep 0.1; i=$((i+1)); done; }
mkdir -p $H/out/packages; rm -f $H/out/packages/nx4-kor.zip
[ -n "$FAKE_MK_FAIL" ] || (cd "$1" && zip -q -r $H/out/packages/nx4-kor.zip .)
echo "end $$" >> $H/mk.log
echo $H/out/packages/nx4-kor.zip
E
  fb() { bld env -u HMGAPI_USB_ZIP NX4_BUSYBOX=none HMGAPI_SRC=$FH OUT=$T/out-lk "$@"; }
  mkn() { grep -c . $FH/mk.log 2>/dev/null || echo 0; }
  fb
  check "HMGAPI_SRC 잠금: 다른 빌드가 없으면 기다리지 않고 만들고, 끝나면 잠금(out/.nx4-kor-build.lock)을 남기지 않음" \
    '[ "$(cat $T/build.rc)" = 0 ] && [ -f $T/out-lk/hmgapi-nx4-kor-$V.zip ] && [ "$(mkn)" = 2 ] && ! grep -q "HMGAPI_SRC 잠금" $T/build.out && [ ! -e $FL ]' || cat $T/build.out
  fb FAKE_MK_FAIL=1
  check "  만들다 실패해도 잠금을 남기지 않음(EXIT 트랩)" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "모드 zip을 만들지 못했습니다" $T/build.out && [ ! -e $FL ]' || cat $T/build.out
  # 살아 있는 빌드가 쥔 잠금(그 pid의 명령줄이 적힌 것과 같음. 여기서는 이 테스트 자신을 쥔 빌드로 적고, 빌드가 "기다립니다"를 낸 뒤 풂):
  # 풀릴 때까지 기다린 뒤 만든다
  mkdir -p $FL; ps -ww -p $$ -o args= > $FL/args; echo $$ > $FL/pid; : > $T/build.out
  (waitln $T/build.out "기다립니다"; rm -rf $FL) & _lkh=$!
  fb; wait $_lkh
  check "  살아 있는 다른 빌드가 쥐었으면 치우지 않고 풀릴 때까지 기다린 뒤(어느 빌드인지 알림) 만듦" \
    '[ "$(cat $T/build.rc)" = 0 ] && grep -q "^HMGAPI_SRC 잠금: 같은 HMGAPI_SRC를 쓰는 다른 빌드(pid $$: .*tests/mod/build.sh.*)가 끝나기를 기다립니다(최대 300초)" $T/build.out && ! grep -q "치움" $T/build.out && [ ! -e $FL ]' || cat $T/build.out
  # 끝난 빌드가 남긴 잠금(그 pid가 없음): 기다리지 않고 치우고 만든다
  sh -c : & _lkh=$!; wait $_lkh
  mkdir -p $FL; echo "sh scripts/build.sh (끝난 빌드)" > $FL/args; echo $_lkh > $FL/pid
  fb
  check "  끝난 빌드(pid가 없음)가 남긴 잠금은 기다리지 않고 치우고 만듦" \
    '[ "$(cat $T/build.rc)" = 0 ] && grep -q "^HMGAPI_SRC 잠금: 끝난 빌드(pid $_lkh)가 남긴 잠금을 치움" $T/build.out && ! grep -q "기다립니다" $T/build.out && [ ! -e $FL ]' || cat $T/build.out
  # 다른 사용자의 살아 있는 프로세스(pid 1): kill -0은 권한 없음으로 실패하지만 ps -p는 보므로 치우지 않는다(리뷰 4). 끝나지 않으므로
  # NX4_HMGAPI_LOCK_WAIT초 뒤 멈추고, 그 뒤의 bld는 다시 기다리지 않는다(리뷰 2)
  mkdir -p $FL; ps -ww -p 1 -o args= > $FL/args; echo 1 > $FL/pid; _mk0=$(mkn)
  fb NX4_HMGAPI_LOCK_WAIT=2
  check "  다른 사용자의 살아 있는 빌드(pid 1)가 쥔 잠금은 치우지 않고, NX4_HMGAPI_LOCK_WAIT초 넘게 안 풀리면 만들지 않고 멈춤(그 잠금은 그대로)" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "^HMGAPI_SRC 잠금: 다른 빌드(pid 1: .*)가 2초 넘게 끝나지 않아 멈춥니다" $T/build.out && ! grep -q "치움" $T/build.out && [ "$(cat $FL/pid)" = 1 ] && [ "$(mkn)" = "$_mk0" ] && [ -n "$_bldstuck" ]' || cat $T/build.out
  # 잠금이 그대로라 build.sh를 불렀다면 "기다립니다"가 나온다
  fb
  check "  그 뒤의 bld는 build.sh를 부르지 않고 같은 실패로 바로 남김(빌드마다 다시 기다리지 않음, PR #140 리뷰 2)" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "2초 넘게 끝나지 않아 멈춥니다" $T/build.out && ! grep -q "기다립니다" $T/build.out && [ "$(mkn)" = "$_mk0" ]' || cat $T/build.out
  _bldstuck=
  # 적힌 pid의 지금 명령줄이 적힌 것과 다르면(그 빌드는 끝났고 pid를 다른 프로세스가 받음) 기다리지 않고 치운다
  echo "sh scripts/build.sh (끝난 빌드)" > $FL/args
  fb
  check "  적힌 pid를 다른 프로세스가 받았으면(명령줄이 다름) 기다리지 않고 치우고 만듦" \
    '[ "$(cat $T/build.rc)" = 0 ] && grep -q "^HMGAPI_SRC 잠금: 끝난 빌드(pid 1)가 남긴 잠금을 치움" $T/build.out && ! grep -q "기다립니다" $T/build.out && [ ! -e $FL ]' || cat $T/build.out
  # pid가 아직 없는 잠금은 막 잡은 참으로 보고 치우지 않는다
  mkdir -p $FL
  fb NX4_HMGAPI_LOCK_WAIT=1
  check "  pid를 아직 적지 않은 잠금(막 잡은 참)은 치우지 않고 기다림" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "^HMGAPI_SRC 잠금: 다른 빌드(pid ?: ?)가 1초 넘게 끝나지 않아 멈춥니다" $T/build.out && [ -d $FL ]' || cat $T/build.out
  rm -rf $FL; _bldstuck=
  # 함께 돈 두 빌드: 첫째가 mkmodpkg.sh 안(begin 뒤, 문 파일을 기다림)에 있는 동안 둘째를 띄우고, 둘째가 "기다립니다"를 낸 뒤 문을 연다.
  # 그러면 두 빌드는 늘 잠금에서 만나고, mkmodpkg.sh부터 zip 복사까지가 겹치지 않아야 한다(begin·end가 차례로)
  lkb() { _n=$1; shift; (env NX4_MOD_KEY=$T/test-mod.key NX4_APK=$T/test.apk NX4_HOOKS_JAR=$T/hooks.jar NX4_WIRELESS_ZIP=$WZF NX4_BUSYBOX=none HMGAPI_SRC=$FH OUT=$T/out-lk$_n "$@" sh $B/scripts/build.sh > $T/lk$_n.out 2>&1; echo $? > $T/lk$_n.rc) & }  # test-rule-ok: R6 잠금 테스트는 가짜 HMGAPI_SRC($FH)로 build.sh 둘을 함께 띄워야 해서 bld를 쓰지 않음
  : > $FH/mk.log; rm -f $T/lkgate
  lkb 1 FAKE_MK_GATE=$T/lkgate; _lkp1=$!
  waitln $FH/mk.log "^begin "
  lkb 2; _lkp2=$!
  waitln $T/lk2.out "기다립니다"
  touch $T/lkgate
  wait $_lkp1 $_lkp2
  check "  같은 HMGAPI_SRC로 함께 돈 두 빌드는 하나씩 만듦(뒤의 빌드가 기다림, mkmodpkg.sh가 겹치지 않음)" \
    '[ "$(cat $T/lk1.rc)$(cat $T/lk2.rc)" = 00 ] && [ "$(cut -d" " -f1 $FH/mk.log | tr "\n" " ")" = "begin end begin end " ] && grep -q "^HMGAPI_SRC 잠금: 같은 HMGAPI_SRC를 쓰는 다른 빌드" $T/lk2.out && [ ! -e $FL ]' || { cat $FH/mk.log $T/lk1.out $T/lk2.out; }
  # hooks.jar를 받지 않았고 만들 수도 없으면(ANDROID_HOME 없음) 묶음을 만들지 않는다
  bld env -u NX4_HOOKS_JAR -u ANDROID_HOME NX4_BUSYBOX=$T/test-bb OUT=$T/out-nohooks
  check "빌드: hooks.jar를 만들지 못하면(ANDROID_HOME 없음) 묶음을 만들지 않음" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "hooks.jar를 만들지 못했습니다" $T/build.out && [ ! -f $T/out-nohooks/hmgapi-nx4-kor-$V.zip ]' || cat $T/build.out
  # busybox(GPL-2.0)를 넣는데 그 라이선스 안내가 없으면 만들지 않는다
  bld env NX4_BUSYBOX=$T/test-bb OUT=$T/out-nolic
  check "빌드: busybox를 넣는데 라이선스 안내가 없으면 만들지 않음" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "라이선스 안내" $T/build.out && [ ! -f $T/out-nolic/hmgapi-nx4-kor-$V-usb.zip ]'
  echo "BusyBox GPL-2.0 test notice" > $T/test-bb-LICENSE.txt
  # 동글 드라이버(NX4_DRIVERS): CI 빌드(drivers-tcc803x) 꼴의 가짜 .ko와 빌드 정보. sha256은 그 파일의 값. $2를 주면 build host 줄 꼬리
  mkdrv() {
    rm -rf $1
    for d in rtl88x2bu rtl8831bu; do
      mkdir -p $1/$d; echo "fake $d ko" > $1/$d/bcmdhd.ko
      { echo "driver $d 0123456789abcdef0123456789abcdef0123456$(printf %s $d | wc -c | tr -d ' ')"
        echo "build host x86_64, Linux x86_64$2"; echo "module name bcmdhd"
        case $d in
          rtl88x2bu) echo "alias usb:v0BDApB812d*dc*dsc*dp*icFFiscFFipFFin*"; echo "alias usb:v2357p012Dd*dc*dsc*dp*icFFiscFFipFFin*" ;;
          rtl8831bu) echo "alias usb:v0BDApB851d*dc*dsc*dp*icFFiscFFipFFin*"; echo "alias usb:v0BDApB831d*dc*dsc*dp*icFFiscFFipFFin*" ;;
        esac
        echo "sha256 $(sha256 $1/$d/bcmdhd.ko)"; echo "vermagic 3.18.24-tcc SMP preempt mod_unload ARMv7 p2v8 "; } > $1/$d/bcmdhd.ko.txt
    done
  }
  mkdrv $T/drv
  bld env NX4_BUSYBOX=$T/test-bb NX4_DRIVERS=$T/drv OUT=$T/out
  check "빌드: 모드 zip과 USB 묶음을 만듦, 받은 hooks.jar(NX4_HOOKS_JAR)를 넣었다고 찍음" '[ "$(cat $T/build.rc)" = 0 ] && [ -f $T/out/hmgapi-nx4-kor-$V.zip ] && [ -f $T/out/hmgapi-nx4-kor-$V-usb.zip ] && grep -q "hooks.jar는 NX4_HOOKS_JAR($T/hooks.jar)를 넣었습니다" $T/build.out' || cat $T/build.out
  rm -rf $T/ux; mkdir -p $T/ux; (cd $T/ux && unzip -q $T/out/hmgapi-nx4-kor-$V-usb.zip)
  check "USB 묶음: HMG-API 앱용 업데이트·공식 모드 묶음(HMGAPI/updates)은 넣지 않음, HMGAPI-SOURCE.txt에 뺀 것을 적음" \
    '[ ! -e $T/ux/HMGAPI/updates ] && grep -q "HMGAPI/updates" $T/ux/HMGAPI-SOURCE.txt'
  check "USB 묶음: ota_package.tar = 우리 troubleShooter(0755, root), HMG-API 설치기는 NX4/hmgapi로, NEMESIS.data 뺌, README 판 채움" \
    'python3 -c "import tarfile,sys; t=tarfile.open(sys.argv[1]); m=t.getmembers(); assert [x.name for x in m]==[\"troubleShooter\"] and m[0].mode==0o755 and m[0].uid==0; assert t.extractfile(\"troubleShooter\").read()==open(sys.argv[2],\"rb\").read()" $T/ux/ota_package.tar $B/usb/troubleShooter && grep -q "HMG-API troubleShooter" $T/ux/NX4/hmgapi/troubleShooter && [ ! -f $T/ux/NEMESIS.data ] && [ -d $T/ux/HMGAPI/install/payload ] && grep -q "NX4 KOR $V" $T/ux/README.txt'
  P=$T/ux/NX4/install/payload
  check "USB 묶음: payload = 서명된 모드를 푼 것(mod.json, settings.json, 스크립트, 앱, hooks.jar, busybox, 서명), 훅 소스·한국 포크 무선 부분(레시피·패치)·핫스팟 서비스 없음" \
    '[ -f $P/mod.json ] && cmp -s $P/settings.json $PKG/settings.json && [ -f $P/svc/launch.sh ] && [ -f $P/svc/req.sh ] && [ -f $P/svc/diag.sh ] && [ -f $P/svc/lib.sh ] && [ -f $P/bin/status.sh ] && [ -f $P/bin/uninstall.sh ] && [ -f $P/scripts/preun.sh ] && [ -f $P/app/NX4KOR.apk ] && cmp -s $P/hooks.jar $T/hooks.jar && [ -f $P/bin/busybox ] && [ -d $P/META-HMGAPI ] && [ ! -e $P/src ] && [ ! -e $P/stubs ] && [ ! -e $P/recipes ] && [ ! -e $P/files ] && [ ! -e $P/patches.json ] && [ ! -e $P/svc/ap.sh ] && [ ! -e $P/svc/hotspot.sh ] && [ ! -d $P/hmgapi ] && [ ! -d $P/patches ]'
  check "동글 드라이버(#48·#80): NX4_DRIVERS의 두 .ko·빌드 정보를 drivers/<드라이버>/에(644), 받는 USB ID 목록(alias에서, 소문자), GPL-2.0 전문(drivers/COPYING)과 대응 소스 안내(원본 커밋·우리 drivers/ 커밋·커널 소스)" \
    'cmp -s $P/drivers/rtl88x2bu/bcmdhd.ko $T/drv/rtl88x2bu/bcmdhd.ko && cmp -s $P/drivers/rtl8831bu/bcmdhd.ko.txt $T/drv/rtl8831bu/bcmdhd.ko.txt && [ "$(ls -l $P/drivers/rtl8831bu/bcmdhd.ko | cut -c1-10)" = "-rw-r--r--" ] && [ "$(sort $P/drivers/usb-ids.txt | tr "\n" " ")" = "0bda:b812 rtl88x2bu 0bda:b831 rtl8831bu 0bda:b851 rtl8831bu 2357:012d rtl88x2bu " ] && cmp -s $P/drivers/COPYING $B/drivers/COPYING && grep -q "https://github.com/cilynx/rtl88x2bu/tree/0123456789abcdef0123456789abcdef01234569" $P/drivers/SOURCE.txt && grep -q "https://github.com/hyeondg/rtl8831bu/tree/0123456789abcdef0123456789abcdef01234569" $P/drivers/SOURCE.txt && grep -q "hmgapi-nx4-kor/tree/[0-9a-f]\{40\}/drivers" $P/drivers/SOURCE.txt && grep -q "src-mobis-avnt5w-r9" $P/drivers/SOURCE.txt && grep -q "GPL-2.0" $P/drivers/SOURCE.txt && grep -q "동글 드라이버: rtl88x2bu rtl8831bu, USB ID 4개" $T/build.out' || { ls -R $P/drivers; cat $P/drivers/usb-ids.txt $P/drivers/SOURCE.txt; }
  check "라이선스: 모드에 LICENSE·NOTICE.md·bin/busybox-LICENSE.txt, USB 맨 위에 LICENSE·NOTICE.md·BUSYBOX-LICENSE.txt(저장소와 같은 내용)" \
    'cmp -s $P/LICENSE $B/LICENSE && cmp -s $P/NOTICE.md $B/NOTICE.md && cmp -s $P/bin/busybox-LICENSE.txt $T/test-bb-LICENSE.txt && cmp -s $T/ux/LICENSE $B/LICENSE && cmp -s $T/ux/NOTICE.md $B/NOTICE.md && cmp -s $T/ux/BUSYBOX-LICENSE.txt $T/test-bb-LICENSE.txt'
  check "USB 묶음: 공식 무선 모드 zip 그대로(NX4/wireless/wireless-carplay-aa.zip)와 그 mod.json, WIRELESS-SOURCE.txt(판·SHA-256·대응 소스·AGPL-3.0)" \
    'cmp -s $T/ux/NX4/wireless/wireless-carplay-aa.zip $WZF && cmp -s $T/ux/NX4/wireless/mod.json $WM/mod.json && grep -q "^공식 무선 모드 wireless-carplay-aa $WV:" $T/ux/WIRELESS-SOURCE.txt && grep -q "$(sha256 $WZF)" $T/ux/WIRELESS-SOURCE.txt && grep -q "hmgapi-wireless-cp-aa/tree/v$WV" $T/ux/WIRELESS-SOURCE.txt && grep -q "AGPL-3.0" $T/ux/WIRELESS-SOURCE.txt' || ls -R $T/ux
  # 옛 2.0.x 되돌리기(NX4/legacy-2.0): 태그 v2.0.4-beta.1의 파일 그대로
  legcmp() { for f in bin/uninstall.sh scripts/preun.sh svc/env.sh svc/hotspot.sh mod.json; do (cd $B && git show v2.0.4-beta.1:mod/$f) | cmp -s - $T/ux/NX4/legacy-2.0/$f || return 1; done; grep -q "^v2.0.4-beta.1 [0-9a-f]\{7,\}$" $T/ux/NX4/legacy-2.0/SOURCE; }
  check "USB 묶음: 옛 2.0.x 되돌리기(NX4/legacy-2.0)는 태그 v2.0.4-beta.1의 uninstall.sh·preun.sh·env.sh·hotspot.sh·mod.json 그대로, SOURCE에 태그와 커밋" 'legcmp' || ls -R $T/ux/NX4
  check "라이선스: HMG-API를 함께 넣으면 HMGAPI-SOURCE.txt에 판과 대응 소스(태그), README.txt에 이 묶음의 소스 커밋" \
    'grep -q "^HMG-API 1.1.0:" $T/ux/HMGAPI-SOURCE.txt && grep -q "https://github.com/Open-HMG/HMG-API/tree/v1.1.0" $T/ux/HMGAPI-SOURCE.txt && grep -q "AGPL-3.0" $T/ux/HMGAPI-SOURCE.txt && grep -q "https://github.com/jay-park-lab/hmgapi-nx4-kor (이 묶음: [0-9a-f]\{7,\}" $T/ux/README.txt && ! grep -q "@SOURCE_REV@" $T/ux/README.txt'
  check "모드 zip: 앱 메뉴 타일 그림 넷(icons/)이 저장소의 mod/icons 그대로 들어감" 'python3 - $T/out/hmgapi-nx4-kor-$V.zip $PKG/icons <<PY
import os, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
for n in ("icon.png", "icon_night.png", "icon_disabled.png", "icon_disabled_night.png"):
    assert z.read("icons/" + n) == open(os.path.join(sys.argv[2], n), "rb").read(), n
PY'
  # 옛 2.0.x 되돌리기 스크립트를 꺼낼 태그가 없으면 만들지 않는다
  bld env NX4_BUSYBOX=$T/test-bb NX4_LEGACY_REF=v0.0.0-none OUT=$T/out-noleg
  check "빌드: 옛 2.0.x 되돌리기 스크립트를 꺼낼 git 태그가 없으면 만들지 않음" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "git 태그 v0.0.0-none에서 꺼내지 못했습니다" $T/build.out && [ ! -f $T/out-noleg/hmgapi-nx4-kor-$V-usb.zip ]' || cat $T/build.out
  # 공식 무선 모드가 아닌 zip(다른 id)은 넣지 않는다
  mkdir -p $T/notw; printf '{\n  "id": "other-mod",\n  "version": "1.0.0"\n}\n' > $T/notw/mod.json; (cd $T/notw && zip -q -r $T/notw.zip .)
  bld env NX4_BUSYBOX=$T/test-bb NX4_WIRELESS_ZIP=$T/notw.zip OUT=$T/out-notw
  check "빌드: NX4_WIRELESS_ZIP이 공식 무선 모드(id wireless-carplay-aa)가 아니면 만들지 않음" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "공식 무선 모드 zip이 아닙니다" $T/build.out && [ ! -f $T/out-notw/hmgapi-nx4-kor-$V-usb.zip ]' || cat $T/build.out
  # NX4_WIRELESS_ZIP을 주지 않으면 공식 릴리스에서 받는다: 받은 zip이 NOTICE.md의 SHA-256과 다르면 만들지 않는다(가짜 zip을 file://로)
  bld env -u NX4_WIRELESS_ZIP NX4_BUSYBOX=$T/test-bb NX4_WIRELESS_URL=file://$WZF OUT=$T/out-wfetch
  check "빌드: NX4_WIRELESS_ZIP이 없으면 공식 릴리스에서 받고, SHA-256이 NOTICE.md와 다르면 만들지 않음" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "공식 무선 모드 zip SHA-256.*다릅니다" $T/build.out && [ ! -f $T/out-wfetch/wireless/wireless-carplay-aa-$WV.zip ] && [ ! -f $T/out-wfetch/hmgapi-nx4-kor-$V-usb.zip ]' || cat $T/build.out
  # 동글 드라이버: 맥의 에뮬레이션 빌드, 빌드 정보와 다른 .ko, 두 드라이버가 같은 USB ID를 받으면 만들지 않는다
  mkdrv $T/drv-emu " (emulated: check against CI, do not ship)"
  bld env NX4_BUSYBOX=$T/test-bb NX4_DRIVERS=$T/drv-emu OUT=$T/out-drvemu
  check "빌드: 동글 드라이버가 에뮬레이션 빌드(빌드 정보의 build host에 emulated)면 만들지 않음(차에 넣을 .ko는 CI 것만)" \
    '[ "$(cat $T/build.rc)" != 0 ] && grep -q "에뮬레이션 빌드입니다(차에 넣지 않음)" $T/build.out && [ ! -f $T/out-drvemu/hmgapi-nx4-kor-$V.zip ]' || cat $T/build.out
  mkdrv $T/drv-bad; echo changed >> $T/drv-bad/rtl8831bu/bcmdhd.ko
  bld env NX4_BUSYBOX=$T/test-bb NX4_DRIVERS=$T/drv-bad OUT=$T/out-drvbad
  check "  .ko가 빌드 정보의 sha256과 다르면 만들지 않음" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "빌드 정보.*의 sha256과 다릅니다" $T/build.out && [ ! -f $T/out-drvbad/hmgapi-nx4-kor-$V.zip ]' || cat $T/build.out
  mkdrv $T/drv-dup; echo "alias usb:v0BDApB812d*dc*dsc*dp*icFFiscFFipFFin*" >> $T/drv-dup/rtl8831bu/bcmdhd.ko.txt
  bld env NX4_BUSYBOX=$T/test-bb NX4_DRIVERS=$T/drv-dup OUT=$T/out-drvdup
  check "  두 드라이버가 같은 USB ID를 받으면 만들지 않음" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "두 드라이버가 같은 USB ID를 받습니다: 0bda:b812" $T/build.out' || cat $T/build.out
  mkdrv $T/drv-mv; sed -i.bak "s/^vermagic .*/vermagic 3.18.24 SMP preempt mod_unload ARMv7 p2v8 /" $T/drv-mv/rtl88x2bu/bcmdhd.ko.txt
  bld env NX4_BUSYBOX=$T/test-bb NX4_DRIVERS=$T/drv-mv OUT=$T/out-drvmv
  check "  빌드 정보가 이 차용(vermagic 3.18.24-tcc)이 아니면 만들지 않음(QEMU 게스트 빌드 등)" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "이 차용 rtl88x2bu 빌드 정보가 아닙니다" $T/build.out' || cat $T/build.out
  # NX4_BUSYBOX로 준 파일이 없으면 busybox 없이 만들지 않고 멈춘다
  bld env NX4_BUSYBOX=$T/nobb OUT=$T/out-missing
  check "빌드: NX4_BUSYBOX로 준 파일이 없으면 만들지 않음" '[ "$(cat $T/build.rc)" != 0 ] && grep -q "busybox가 없습니다" $T/build.out && [ ! -f $T/out-missing/hmgapi-nx4-kor-$V-usb.zip ]'
  # NX4_BUSYBOX를 주지 않으면 Alpine에서 받는다: 받은 busybox가 NOTICE.md의 SHA-256과 다르면 만들지 않는다
  # (가짜 패키지를 file://로 준다. 이 PC의 mod/bin/busybox가 있으면 받지 않으므로 건너뛴다)
  if [ ! -f $PKG/bin/busybox ]; then
    bld env -u NX4_BUSYBOX NX4_BUSYBOX_URL=file://$T/fb-pkg.apk OUT=$T/out-fetch
    check "빌드: NX4_BUSYBOX가 없으면 Alpine 패키지를 받고, SHA-256이 NOTICE.md와 다르면 만들지 않음" \
      '[ "$(cat $T/build.rc)" != 0 ] && grep -q "NOTICE.md" $T/build.out && grep -q "다릅니다" $T/build.out && [ ! -f $T/out-fetch/busybox/busybox ] && [ ! -f $T/out-fetch/hmgapi-nx4-kor-$V-usb.zip ]' || cat $T/build.out
  fi
  # NX4_BUSYBOX=none이면 busybox 없이 만들고, 그 안내도 없다(HMG-API도 함께 넣지 않으면 HMGAPI-SOURCE.txt도 없다)
  bld env -u HMGAPI_USB_ZIP NX4_BUSYBOX=none OUT=$T/out-nobb
  rm -rf $T/ux2; mkdir -p $T/ux2; (cd $T/ux2 && unzip -q $T/out-nobb/hmgapi-nx4-kor-$V-usb.zip 2>/dev/null)
  check "빌드: NX4_DRIVERS를 주지 않으면 동글 드라이버 없이 만들고(drivers/ 없음) 그렇다고 알림" \
    '[ "$(cat $T/build.rc)" = 0 ] && [ ! -e $T/ux2/NX4/install/payload/drivers ] && grep -q "동글 드라이버를 넣지 않습니다(NX4_DRIVERS 없음)" $T/build.out' || cat $T/build.out
  check "라이선스: NX4_BUSYBOX=none·HMG-API 없이 만들면 busybox·BUSYBOX-LICENSE.txt·HMGAPI-SOURCE.txt 없음, LICENSE·NOTICE.md는 있음" \
    '[ "$(cat $T/build.rc)" = 0 ] && grep -q "NX4_BUSYBOX=none" $T/build.out && [ ! -f $T/ux2/NX4/install/payload/bin/busybox ] && [ ! -f $T/ux2/BUSYBOX-LICENSE.txt ] && [ ! -f $T/ux2/NX4/install/payload/bin/busybox-LICENSE.txt ] && [ ! -f $T/ux2/HMGAPI-SOURCE.txt ] && [ -f $T/ux2/LICENSE ] && [ -f $T/ux2/NOTICE.md ]' || cat $T/build.out
  part "u4 엔진 설치·계획·적용·지우기"
  mkpkg; mkpc
  # HMG-API 엔진(PC JVM)으로 설치: 가짜 헤드유닛. 이 모드는 HMG-API 1.1.0 이상을 요구한다(mod.json "hmgapi").
  # 엔진은 자기 판(Engine.HMGAPI_VERSION)으로 그것을 보므로, HMGAPI_SRC가 그보다 낮으면 설치 시험을 할 수 없다
  MV=$(sed -n 's/.*"hmgapi": *">=\([^"]*\)".*/\1/p' $PKG/mod.json)
  HSV=$(sed -n 's/.*HMGAPI_VERSION = "\(.*\)";/\1/p' $HS/core/runtime/java/hmgapi/engine/Engine.java)
  eng() { (HMGAPI_ROOT=$1 HMGAPI_HOST=1 HMGAPI_PRODUCT=$2 java -cp $T/eh hmgapi.engine.Engine install $T/out/hmgapi-nx4-kor-$V.zip) > $T/eng.out 2>&1; echo $? > $T/eng.rc; }
  for prod in NX4.KOR.0000.V039.001.260902 CVEV.USA.0000.V015 DEPEHEV.KOR.0000.V039.001.260902 NX4.KOR.0000.V040.001.261101; do
    ER=$T/er-$prod; mkdir -p $ER/system/etc/permissions $ER/data/hmgapi/mods $ER/data/hmgapi/settings
    printf 'ro.build.product=%s\n' $prod > $ER/system/build.prop
    printf 'version %s\n' "$HSV" > $ER/data/hmgapi/installed.txt
  done
  ER=$T/er-NX4.KOR.0000.V039.001.260902; eng $ER NX4.KOR.0000.V039.001.260902
  if env PATH=$P0 BB=$T/bin/bb APP=$TP sh -c '. $APP/svc/lib.sh; ver_lt "$1" "$2"' x "$HSV" "$MV"; then
    check "HMG-API 엔진($HSV): 최소 판($MV)보다 낮은 HMG-API는 이 모드를 거절함" '[ "$(cat $T/eng.rc)" != 0 ] && grep -q "needs HMG-API >=$MV" $T/eng.out' || cat $T/eng.out
    bad "HMG-API 엔진 설치 시험: HMGAPI_SRC의 HMG-API($HSV)가 이 모드의 최소 판($MV)보다 낮아 설치·계획을 볼 수 없음. HMGAPI_SRC를 v$MV 이상으로 올려 주세요"
  else
  # hmgapid는 상대 경로를 /data/hmgapi/mods/<모드>/ 아래로 푼다(svc_start): sh /data/hmgapi/mods/nx4-kor/svc/launch.sh
  check "HMG-API 엔진($HSV): NX4.KOR 260902에 설치됨(서명 확인), 서비스는 launch·req·diag(root, manual)·nochip·dongle(root, boot), 앱이 등록됨, hooks.jar·settings.json이 있음, 무선 파일 없음" \
    '[ "$(cat $T/eng.rc)" = 0 ] && grep -q "installed nx4-kor $V (author key" $T/eng.out && [ "$(grep -c "^nx4-kor " $ER/data/hmgapi/state/services.txt)" = 5 ] && grep -q "^nx4-kor req root manual " $ER/data/hmgapi/state/services.txt && grep -q "^nx4-kor diag root manual " $ER/data/hmgapi/state/services.txt && grep -q "^nx4-kor launch root manual " $ER/data/hmgapi/state/services.txt && grep -q "^nx4-kor nochip root boot no " $ER/data/hmgapi/state/services.txt && grep -q "^nx4-kor dongle root boot no " $ER/data/hmgapi/state/services.txt && ! grep -q "^hmgapi vehicle " $ER/data/hmgapi/state/services.txt && grep -qx "io.github.jayparklab.nx4kor nx4-kor" $ER/data/hmgapi/state/apps.txt && cmp -s $ER/data/hmgapi/mods/nx4-kor/hooks.jar $T/hooks.jar && [ -f $ER/data/hmgapi/mods/nx4-kor/settings.json ] && [ ! -e $ER/data/hmgapi/mods/nx4-kor/recipes ]' || { cat $T/eng.out; cat $ER/data/hmgapi/state/services.txt; }
  engp() { (HMGAPI_ROOT=$ER HMGAPI_HOST=1 HMGAPI_PRODUCT=NX4.KOR.0000.V039.001.260902 java -cp $T/eh hmgapi.engine.Engine $1) > $T/engp.out 2>&1; echo $? > $T/engp.rc; }
  # 참고: $1은 따옴표 없이 넘겨 "remove nx4-kor"처럼 두 낱말도 받는다
  # 계획에는 지금 켜진 것의 설명 줄(app·service, HMG-API 기본 network  no cellular [nx4-kor] 등)만 나오고, 적용하면 할 것이 없다
  engp plan
  check "HMG-API 엔진 계획: 이 모드의 줄은 설명뿐(change·restore·setting 줄 없음), 문제 없음" \
    '[ "$(cat $T/engp.rc)" = 0 ] && ! grep -E "\[nx4-kor\]" $T/engp.out | grep -qvE "^(app|service|network) " && grep -q "^app .*io.github.jayparklab.nx4kor.*\[nx4-kor\]" $T/engp.out && ! grep -qiE "problem|conflict|requires" $T/engp.out' || cat $T/engp.out
  # USB 설치기의 계획 읽기(plan_check)가 이 HMG-API 엔진이 실제로 내는 계획 줄을 아는지: 이 모드만 설치한 계획은 설명 줄뿐이라
  # 할 일 없음, 모르는 줄 없음이어야 한다(PC에는 map이 없어 "hooks are off" 줄이 나오므로 훅 줄을 보지 않는 remove 꼴로 본다)
  pcreal() { sh -c 'MOD=nx4-kor; WMOD=wireless-carplay-aa; REMOVED=0; . "$1"; plan_check "$2" remove; echo "$P_TODO:$P_WHY"' x $T/pc.sh $T/engp.out; }
  check "USB 설치기 계획 읽기: HMG-API 엔진(PC)의 실제 계획(이 모드만 설치)을 할 일 없음으로 읽음(설명 줄뿐, 모르는 줄 없음)" '[ "$(pcreal)" = "0:" ]' || cat $T/engp.out
  engp apply
  check "  적용하면 할 것이 없음(nothing to do): 이 모드는 시스템 파일·설정을 바꾸지 않음" '[ "$(cat $T/engp.rc)" = 0 ] && grep -qx "nothing to do" $T/engp.out' || cat $T/engp.out
  engp "remove nx4-kor"
  check "  engine remove만으로 앱·서비스 목록(state/apps.txt·services.txt)에서 빠짐: hmgapid가 내리므로 지울 때 적용하지 않음(preun.sh)" \
    '[ "$(cat $T/engp.rc)" = 0 ] && ! grep -q "nx4-kor" $ER/data/hmgapi/state/services.txt && ! grep -q "io.github.jayparklab.nx4kor" $ER/data/hmgapi/state/apps.txt && [ ! -d $ER/data/hmgapi/mods/nx4-kor ]' || { cat $T/engp.out; cat $ER/data/hmgapi/state/services.txt $ER/data/hmgapi/state/apps.txt; }
  for prod in CVEV.USA.0000.V015 DEPEHEV.KOR.0000.V039.001.260902 NX4.KOR.0000.V040.001.261101; do
    ER=$T/er-$prod; eng $ER $prod
    check "HMG-API 엔진: $prod 에는 설치하지 않음(NX4.KOR 260902 전용)" '[ "$(cat $T/eng.rc)" != 0 ] && grep -q "refused" $T/eng.out && ! grep -q "needs HMG-API" $T/eng.out && [ ! -d $ER/data/hmgapi/mods/nx4-kor ]' || cat $T/eng.out
  done
  fi
else
  skip "빌드·HMG-API 엔진 설치 테스트(HMGAPI_SRC 없음)"
fi
area_end
