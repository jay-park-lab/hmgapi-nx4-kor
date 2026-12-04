#!/bin/sh
# tests/mod/drivers.sh: 동글 드라이버(정적 검사, driver-source.sh, QEMU 테스트, drivers/lib.sh)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh drivers
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin drivers
part "p 드라이버 정적 검사"
# --- drivers/(USB Wi-Fi 동글 드라이버, #48) --- Docker 빌드는 scripts/build-driver.sh가 한다(오래 걸리고 인터넷이 필요해 여기서는
# 돌리지 않음). 여기서는 Docker 없이 볼 수 있는 것만: 구문, 바깥 자료 고정 값, 패치 차례와 꼴, 문서와 값이 같은지
DI=$B/drivers/inputs.sh
# inputs.sh의 꼴: 주소는 https, sha256은 64자리, 커밋은 40자리. 커널 소스 자산은 이 저장소 릴리스(v가 아닌 태그)의 파일
drv_inputs_ok() (
  . $DI
  for u in "$KERNEL_URL" "$MOBIS_ZIP_URL" "$MOBIS_SRC_URL" "$RTL88X2BU_GIT" "$RTL8831BU_GIT"; do case "$u" in https://*) ;; *) exit 1 ;; esac; done
  for h in "$KERNEL_SHA256" "$MOBIS_ZIP_SHA256" "$MOBIS_SRC_SHA256" "$MOBIS_TREE_SHA256" "$KCONFIG_SUM" "$TOOLCHAIN_SHA256" "$EXPECTED_CFLAGS_SHA256" "$EXPECTED_CFLAGS_SHA256_8831BU"; do
    echo "$h" | grep -qx '[0-9a-f]\{64\}' || exit 1
  done
  echo "$RTL88X2BU_COMMIT" | grep -qx '[0-9a-f]\{40\}' || exit 1
  echo "$RTL8831BU_COMMIT" | grep -qx '[0-9a-f]\{40\}' || exit 1
  [ "$MOBIS_SRC_URL" = "https://github.com/jay-park-lab/hmgapi-nx4-kor/releases/download/$MOBIS_SRC_TAG/$MOBIS_SRC_FILE" ] || exit 1
  # 커널 뼈대 사본(#102)은 같은 릴리스에 kernel.org와 같은 파일 이름으로
  [ "$KERNEL_COPY_URL" = "https://github.com/jay-park-lab/hmgapi-nx4-kor/releases/download/$MOBIS_SRC_TAG/${KERNEL_URL##*/}" ] || exit 1
  case "$MOBIS_SRC_TAG" in v*) exit 1 ;; esac
  case "$MOBIS_ZIP_URL" in https://www.mobis.com/*) ;; *) exit 1 ;; esac
)
# 앞 8자리
p8() { echo "$1" | cut -c1-8; }
# README·NOTICE에 적은 값이 inputs.sh와 같은가: sha256은 앞 8자리, 드라이버 커밋·defconfig·자산 태그와 파일 이름은 전부
drv_docs_ok() (
  . $DI
  for v in $(p8 $KERNEL_SHA256) $(p8 $MOBIS_ZIP_SHA256) $(p8 $MOBIS_SRC_SHA256) $(p8 $MOBIS_TREE_SHA256) $(p8 $KCONFIG_SUM) \
      $(p8 $TOOLCHAIN_SHA256) $(p8 $EXPECTED_CFLAGS_SHA256) $(p8 $EXPECTED_CFLAGS_SHA256_8831BU) $RTL88X2BU_COMMIT $RTL8831BU_COMMIT \
      $MOBIS_DEFCONFIG $MOBIS_SRC_TAG $MOBIS_SRC_FILE $MOBIS_DIR; do
    grep -q "$v" $B/drivers/README.md || { echo "drivers/README.md에 없음: $v"; exit 1; }
  done
  for v in $RTL88X2BU_COMMIT $RTL8831BU_COMMIT $MOBIS_ZIP_SHA256 $MOBIS_SRC_TAG $MOBIS_DIR $KERNEL_SHA256; do
    grep -q "$v" $B/NOTICE.md || { echo "NOTICE.md에 없음: $v"; exit 1; }
  done
)
# 드라이버 쪽 문서·코드에 다른 프로젝트(Korea Projection, JMK) 언급이 없는가(2026-11-26 사용자 결정: 드라이버는 그 둘과 관계없음)
drv_noref_ok() {
  ! grep -rn -i -E "korea ?projection|(^|[^a-z])kp([^a-z]|$)|kp-(check|protect)|jmk|jongmin" $B/drivers $B/scripts/build-driver.sh $B/.github/workflows/drivers.yml \
    && ! sed -n '/^## USB Wi-Fi 동글 드라이버/,/^## [^U]/p' $B/NOTICE.md | grep -i -E "korea ?projection|(^|[^a-z])kp([^a-z]|$)|jmk"
}
check "drivers: 빌드 스크립트 구문(bash -n·sh -n)" \
  'bash -n $B/drivers/build-in-container.sh && bash -n $B/drivers/lib.sh && bash -n $B/drivers/kernel/prepare.sh && sh -n $B/scripts/build-driver.sh && sh -n $B/drivers/config-sum.sh && bash -n $DI'
check "drivers/inputs.sh: 바깥 자료마다 https 주소와 sha256(또는 커밋), 커널 소스 자산과 커널 뼈대 사본(#102)은 이 저장소의 같은 릴리스(v가 아닌 태그), 원본은 mobis.com" 'drv_inputs_ok'
check "drivers: GPL-2.0 전문(drivers/COPYING), build-driver.sh는 빌드 날짜를 LC_ALL=C·UTC로, drivers/를 바꾼 마지막 커밋 시각에서" \
  'head -2 $B/drivers/COPYING | grep -q "GNU GENERAL PUBLIC LICENSE" && grep -q "Version 2, June 1991" $B/drivers/COPYING && [ "$(grep -o "LC_ALL=C TZ=UTC date" $B/scripts/build-driver.sh | grep -c .)" = 4 ] && [ "$(grep -o "date -[rd]" $B/scripts/build-driver.sh | grep -c .)" = 4 ] && grep -q "log -1 --format=%ct -- drivers scripts/build-driver.sh" $B/scripts/build-driver.sh && grep -q "fetch-depth: 0" $B/.github/workflows/drivers.yml'
check "drivers/rtl88x2bu: 패치는 번호 차례(0001 보호, 0002 HAL 맞춤)이고 -p1 꼴, nx4 빌드는 모듈 이름 bcmdhd·iface_name을 ifname으로 받음" \
  '[ "$(ls $B/drivers/rtl88x2bu/*.diff | xargs -n1 basename | tr "\n" " ")" = "0001-nx4-protect.diff 0002-nx4-hal.diff " ] && ! grep -h "^+++ " $B/drivers/rtl88x2bu/*.diff | grep -v "^+++ b/" | grep -q . && grep -q "build_driver rtl88x2bu \"\$RTL88X2BU_COMMIT\" /work/nx4/rtl88x2bu bcmdhd .*\"\$EXPECTED_CFLAGS_SHA256\" EXTRA_CFLAGS \$P1" $B/drivers/build-in-container.sh && grep -q "module_param_named(iface_name, ifname" $B/drivers/rtl88x2bu/0002-nx4-hal.diff && grep -q "module_param_string(firmware_path" $B/drivers/rtl88x2bu/0002-nx4-hal.diff'
# 3단계: RTL8831BU도 같은 커널 트리로, 모듈 이름 bcmdhd, 자기 지문으로, 패치 여섯(보호·HAL·빌드·역할 정지 진단·비콘 목록·분리 때 역할 정지)
P8=$B/drivers/rtl8831bu
check "drivers/rtl8831bu: 패치는 번호 차례(0001 보호, 0002 HAL 맞춤, 0003 빌드 맞춤, 0004 역할 정지 진단, 0005 비콘 목록, 0006 분리 때 역할 정지)이고 -p1 꼴, nx4 빌드는 모듈 이름 bcmdhd·자기 지문·결과 tcc803x/rtl8831bu" \
  '[ "$(ls $P8/*.diff | xargs -n1 basename | tr "\n" " ")" = "0001-nx4-protect.diff 0002-nx4-hal.diff 0003-nx4-build.diff 0004-nx4-role-stop-diag.diff 0005-nx4-bcn-deinit.diff 0006-nx4-role-stop-removed.diff " ] && ! grep -h "^+++ " $P8/*.diff | grep -v "^+++ b/" | grep -q . && grep -q "build_driver rtl8831bu \"\$RTL8831BU_COMMIT\" /work/nx4/rtl8831bu bcmdhd .*\"\$EXPECTED_CFLAGS_SHA256_8831BU\" USER_EXTRA_CFLAGS \$P2" $B/drivers/build-in-container.sh && grep -q "report_driver rtl8831bu" $B/drivers/build-in-container.sh && grep -q "get_driver rtl8831bu \"\$RTL8831BU_GIT\" \"\$RTL8831BU_COMMIT\"" $B/drivers/build-in-container.sh && grep -q "cat out/drivers/tcc803x/rtl8831bu/bcmdhd.ko.txt" $B/.github/workflows/drivers.yml && grep -q "^+[[:space:]]*printk(KERN_WARNING \"rtl8831bu: role-stop role=%u stage=%s phl=%d \"" $P8/0004-nx4-role-stop-diag.diff'
# #117: 동글을 뽑으면 0001이 PHL에 제거를 먼저 알려 디스패처가 SHALL_STOP이 되고 역할 정지가 제출 단계에서 거절된다(12-03 차 기록
# phl=12·disp=2239). 0006은 그 상태면 명령을 내지 않고 stage=skipped 한 줄만(0004의 nx4_log_role_stop), 0005는 남은 비콘 항목을
# 잠금 안에서 따로 모아 수를 맞춘 뒤 잠금 밖에서 해제하고, 일반 삭제의 빼기·수 줄이기를 잠금 안으로 옮김. 0006은 명령을 실제로 막는
# skip_stop = true를 보고(PR #130 리뷰 1), 디스패처 빌드(CONFIG_CMD_DISP)에서만 건너뜀(리뷰 2)
check "drivers/rtl8831bu #117: 0004 진단 줄은 stage를 받음(실패면 submit·completion), 0005 비콘 항목은 잠금 안에서 빼고 수를 맞춘 뒤 잠금 밖에서 해제, 0006 디스패처 빌드에서 제거 표시면 역할 정지를 내지 않고 stage=skipped 한 줄, 문서에 적힘" \
  'grep -q "^+void nx4_log_role_stop(struct phl_info_t \*phl, u8 band, u8 role,$" $P8/0004-nx4-role-stop-diag.diff && grep -q "^+[[:space:]]*is_cmd_failure(psts) ? \"completion\" : \"submit\", psts);$" $P8/0004-nx4-role-stop-diag.diff && ! grep -q "nx4_log_role_stop_failure" $P8/*.diff && grep -q "^+[[:space:]]*list_add_tail(&tmp_entry->list, &stale);$" $P8/0005-nx4-bcn-deinit.diff && grep -q "^+[[:space:]]*bcn_pool->bcn_num = 0;$" $P8/0005-nx4-bcn-deinit.diff && grep -q "^+[[:space:]]*struct rtw_bcn_entry, &stale, list)$" $P8/0005-nx4-bcn-deinit.diff && [ "$(grep -c "^+[[:space:]]*_os_mem_free(drv_priv, tmp_entry" $P8/0005-nx4-bcn-deinit.diff)" = 1 ] && [ "$(grep -c "^-[[:space:]]*_os_mem_free(drv_priv, tmp_entry" $P8/0005-nx4-bcn-deinit.diff)" = 1 ] && grep -q "^+[[:space:]]*bcn_pool->bcn_num --;$" $P8/0005-nx4-bcn-deinit.diff && grep -q "^-[[:space:]]*bcn_pool->bcn_num --;$" $P8/0005-nx4-bcn-deinit.diff && grep -q "^+#if defined(CONFIG_CMD_DISP) && defined(CONFIG_USB_HCI) && defined(PLATFORM_LINUX) && defined(MODULE)$" $P8/0006-nx4-role-stop-removed.diff && grep -q "^+[[:space:]]*bool skip_stop = false;$" $P8/0006-nx4-role-stop-removed.diff && grep -q "^+[[:space:]]*if (TEST_STATUS_FLAG(phl_com->dev_state, RTW_DEV_SURPRISE_REMOVAL)) {$" $P8/0006-nx4-role-stop-removed.diff && grep -q "^+[[:space:]]*nx4_log_role_stop(phl_info, HW_BAND_0, wrole->id, \"skipped\", -1);$" $P8/0006-nx4-role-stop-removed.diff && grep -q "^+[[:space:]]*skip_stop = true;$" $P8/0006-nx4-role-stop-removed.diff && grep -q "^+[[:space:]]*if (!skip_stop && phl_wifi_role_stop(phl_info, wrole) != RTW_PHL_STATUS_SUCCESS) {$" $P8/0006-nx4-role-stop-removed.diff && grep -q "stage=skipped" $B/drivers/README.md && grep -q "0006-nx4-role-stop-removed.diff" $B/drivers/README.md && grep -q "0005-nx4-bcn-deinit.diff" $B/NOTICE.md && grep -q "stage=skipped" $B/docs/design.md'
check "drivers 두 HAL 패치: 기본 국가 코드를 KR로(원본의 국가 코드 없음 줄을 바꿈, 순정 HAL이 rtw_country_code를 주지 않아 5GHz AP가 막힘, docs/qemu-dongle-test.md). RTL88x2BU는 efuse가 채널 계획을 HW 고정으로 두어도 국가 코드가 이기게 hal_com.c에서 CONFIG_FORCE_SW_CHANNEL_PLAN을 켬(PR #97 리뷰 1)" \
  'grep -q "^-char \*rtw_country_code = rtw_country_unspecified;$" $B/drivers/rtl88x2bu/0002-nx4-hal.diff && grep -q "^+char \*rtw_country_code = \"KR\";$" $B/drivers/rtl88x2bu/0002-nx4-hal.diff && grep -q "^-char \*rtw_country_code = CONFIG_RTW_COUNTRY_CODE;$" $P8/0002-nx4-hal.diff && grep -q "^+char \*rtw_country_code = \"KR\";$" $P8/0002-nx4-hal.diff && grep -q "^+++ b/hal/hal_com.c$" $B/drivers/rtl88x2bu/0002-nx4-hal.diff && grep -q "^+#define CONFIG_FORCE_SW_CHANNEL_PLAN$" $B/drivers/rtl88x2bu/0002-nx4-hal.diff'
check "drivers/rtl8831bu: HAL 인자(iface_name을 ifname으로, firmware_path·nvram_path는 받아 두기만), 빌드 맞춤(디버그 로그 끔, rtw_warn_on_cnt를 ATOMIC_INC에 넘기지 않음)" \
  'grep -q "^+module_param_named(iface_name, ifname, charp, 0644);" $P8/0002-nx4-hal.diff && grep -q "^+module_param_string(firmware_path" $P8/0002-nx4-hal.diff && grep -q "^+module_param_string(nvram_path" $P8/0002-nx4-hal.diff && grep -q "^+CONFIG_RTW_DEBUG = n$" $P8/0003-nx4-build.diff && grep -q "^-CONFIG_RTW_DEBUG = y$" $P8/0003-nx4-build.diff && grep -q "^-		ATOMIC_INC((ATOMIC_T \*)&rtw_warn_on_cnt);" $P8/0003-nx4-build.diff && grep -q "^+		rtw_warn_on_cnt++;" $P8/0003-nx4-build.diff'
# 리뷰 81-1: 3.18에 없는 strscpy를 부르지 않게(drv_conf.h의 strlcpy→strscpy 정의를 빼고 os_intfs.c 다섯 곳을 strlcpy로)
check "drivers/rtl8831bu 빌드 맞춤: strlcpy를 strscpy로 바꾸던 정의를 빼고, rtw_ethtool_get_drvinfo의 strscpy 다섯 곳을 strlcpy로" \
  'grep -q "^-#define strlcpy(a, b, c) strscpy(a, b, c)$" $P8/0003-nx4-build.diff && [ "$(grep -c "^+[[:space:]]*strlcpy(info->" $P8/0003-nx4-build.diff)" = 5 ] && [ "$(grep -c "^-[[:space:]]*strscpy(info->" $P8/0003-nx4-build.diff)" = 5 ] && ! grep -q "^+[[:space:]]*strscpy(" $P8/0003-nx4-build.diff'
check "drivers/rtl8831bu 보호 패치: 뽑힘 때 USB_STATE_NOTATTACHED면 먼저 surprise removed, 열기 거부(-ENODEV), 수신 오류 1초 100번이면 surprise removed·drv stopped, 기록은 printk, 되살리기는 모듈 다시 올리기" \
  '[ "$(grep -c "^+.*interface_to_usbdev(pusb_intf)->state == USB_STATE_NOTATTACHED" $P8/0001-nx4-protect.diff)" = 1 ] && grep -q "^+		dev_set_surprise_removed(dvobj);" $P8/0001-nx4-protect.diff && grep -q "^+		return -ENODEV;" $P8/0001-nx4-protect.diff && grep -q "^+#define NX4_RXERR_LIMIT 100$" $P8/0001-nx4-protect.diff && [ "$(grep -c "^+		nx4_rx_error_flood(dvobj);" $P8/0001-nx4-protect.diff)" = 1 ] && grep -q "^+	dev_set_drv_stopped(d);" $P8/0001-nx4-protect.diff && ! grep -q "^+.*RTW_PRINT" $P8/0001-nx4-protect.diff && [ "$(grep -c "^+.*printk(KERN_[A-Z]* \"nx4-protect: " $P8/0001-nx4-protect.diff)" = 3 ] && grep -q "되살리려면 모듈을 다시 올린다" $P8/0001-nx4-protect.diff && grep -q "두 드라이버와 자리 하나" $B/drivers/README.md'
# 리뷰 81-3: phl은 오류 뒤 다시 걸지 않는다(성공·INVALID_PARAM 뒤에만). 수신이 기록 없이 멈출 수 있다고 적고 차 확인에 둔다
check "drivers/rtl8831bu 보호 패치·README: 수신 설명이 phl 동작(오류 뒤 다시 걸지 않아 요청이 줄어 멈춤)과 맞고, 기록 없이 멈추는지 차 확인에 있음" \
  'grep -q "다시 걸지 않는다(phl_pend_rxbuf_usb는" $P8/0001-nx4-protect.diff && ! grep -q "phl이 수신 요청을 다시 건다" $P8/0001-nx4-protect.diff && grep -q "수신이 기록 없이 멈춥니다" $B/drivers/README.md && grep -q "RTL8831BU: \`nx4-protect:\` 줄 없이 수신만 멈추는지" $B/drivers/README.md'
# 보호 패치의 네 곳(drivers/README.md "보호 패치")과 기록 방식(RTW_PRINT는 CONFIG_RTW_DEBUG=n이면 컴파일되지 않아 printk)
PD=$B/drivers/rtl88x2bu/0001-nx4-protect.diff
check "drivers 보호 패치: 뽑힘 때 USB_STATE_NOTATTACHED면 먼저 surprise removed, 풀기 전 tasklet_kill 둘, 열기 거부(-ENODEV), 수신 오류 1초 100번이면 다시 걸지 않음(두 곳), 기록은 printk" \
  '[ "$(grep -c "^+.*interface_to_usbdev(pusb_intf)->state == USB_STATE_NOTATTACHED" $PD)" = 1 ] && [ "$(grep -c "^+	tasklet_kill(&padapter->\(recvpriv.recv\|xmitpriv.xmit\)_tasklet);" $PD)" = 2 ] && grep -q "^+		return -ENODEV;" $PD && grep -q "^+#define NX4_RXERR_LIMIT 100$" $PD && [ "$(grep -c "^+			if (!nx4_rx_error_flood(padapter))" $PD)" = 2 ] && ! grep -q "^+.*RTW_PRINT" $PD && [ "$(grep -c "^+.*printk(KERN_[A-Z]* \"nx4-protect: " $PD)" = 3 ]'
# 리뷰 21: 수신 오류로 멈춘 뒤 되살리는 길은 모듈 다시 올리기(netdev_close가 rtw_dev_unload를 부르지 않아 down/up으로는 안 됨)
check "drivers 보호 패치·README: 수신 오류로 멈춘 뒤 되살리기는 모듈 다시 올리기(Wi-Fi 끄고 켜기 등), 인터페이스 down/up으로 되살아난다고 적지 않음" \
  'grep -q "^+ \* 수신을 다시 걸지 않는다. 되살리려면 모듈을 다시 올린다" $PD && grep -q "인터페이스를 내렸다 올려서는 되살아나지 않는다" $PD && ! grep -q "다시 열려 되살아난다\|인터페이스를 내렸다 올리거나" $PD $B/drivers/README.md && grep -q "되살리려면 모듈을 다시 올립니다" $B/drivers/README.md'
check "drivers: README·NOTICE의 값(커널 뼈대·모비스 원본·자산·폴더 값, 설정 값, 툴체인, 컴파일 옵션 지문, 드라이버 커밋)이 inputs.sh와 같음" 'drv_docs_ok'
# 리뷰 15·19·20: 판정 두 줄 자체와 끝 알림(nx4 빌드일 때), 정보 파일의 (emulated: …), README 규칙
check "drivers: 차에 넣을 .ko는 CI 것만 — build-driver.sh가 빌드한 CPU를 넘기고 x86_64가 아니면 알림, 정보 파일에 build host, README에 규칙" \
  'grep -q -- "-e HOST_ARCH=\"\$HOST_ARCH\" -e BUILD_EMU=\$EMU" $B/scripts/build-driver.sh && grep -q "docker info --format .{{.Architecture}}." $B/scripts/build-driver.sh && grep -q "^\[ \"\$(sysctl -n hw.optional.arm64 2>/dev/null)\" = 1 \] && EMU=yes" $B/scripts/build-driver.sh && grep -q "^case \"\$DARCH\" in x86_64|amd64) ;; \*) EMU=yes ;; esac" $B/scripts/build-driver.sh && grep -q "^  \"nx4 yes\") echo \"알림: .*이 .ko는 차에 넣지 마세요" $B/scripts/build-driver.sh && grep -q "(emulated: check against CI, do not ship)" $B/drivers/build-in-container.sh && grep -q "차에 넣을 \`.ko\`는 CI에서 만든 것만" $B/drivers/README.md'
check "drivers: 드라이버 쪽 문서·스크립트·CI와 NOTICE 드라이버 절에 Korea Projection·JMK 언급 없음" 'drv_noref_ok'
check "drivers: 커널 소스 자산 — build-driver.sh --src-asset, 원본 zip sha256·폴더 값 확인, 이름 차례·시각·소유자 고정 tar와 한 스레드 xz, 빌드는 받은 자산의 sha256과 푼 폴더 값을 확인" \
  'grep -q "^  --src-asset) MODE=src-asset ;;" $B/scripts/build-driver.sh && grep -q "sha_ok \$MOBIS_ZIP_SHA256" $B/drivers/build-in-container.sh && grep -q "\[ \"\$GOT\" = \"\$MOBIS_TREE_SHA256\" \]" $B/drivers/build-in-container.sh && grep -q -- "--sort=name --mtime=" $B/drivers/build-in-container.sh && grep -q "xz -9 -T1" $B/drivers/build-in-container.sh && grep -q "sha_ok \$MOBIS_SRC_SHA256" $B/drivers/build-in-container.sh && grep -q "tree_sum \$MS/\$MOBIS_DIR)\" = \"\$MOBIS_TREE_SHA256\"" $B/drivers/build-in-container.sh && grep -q "sha_ok \$TOOLCHAIN_SHA256" $B/drivers/build-in-container.sh'
check "drivers/kernel/prepare.sh: kernel.org 뼈대에 모비스 폴더를 tar로 덮고(toolchain 빼고) defconfig → 조정 → olddefconfig, 설정 값이 KCONFIG_SUM과 같아야 함" \
  'grep -q "tar -C \"\$MSRC\" --exclude=./toolchain -cf - . | tar -C \"\$K\" -xf -" $B/drivers/kernel/prepare.sh && grep -q "^M defconfig \"\$MOBIS_DEFCONFIG\"" $B/drivers/kernel/prepare.sh && grep -q -- "--disable USB_NET_CDC_NCM --disable USB_NET_CDC_SUBSET --disable USB_NET_NET1080" $B/drivers/kernel/prepare.sh && grep -q -- "--disable CC_STACKPROTECTOR_STRONG --enable CC_STACKPROTECTOR_REGULAR" $B/drivers/kernel/prepare.sh && grep -q "\[ \"\$GOT\" = \"\$KCONFIG_SUM\" \]" $B/drivers/kernel/prepare.sh'
# lib.sh kconfig_sum, config-sum.sh: 머리말·꺼진 줄·차례와 상관없이 값이 같으면 같음, 차 설정의 STRONG은 REGULAR로 봄
KS=$T/ks; mkdir -p $KS/d
printf '#\n# Linux/arm 3.18.24 Kernel Configuration\n#\nCONFIG_ARM=y\nCONFIG_CC_STACKPROTECTOR=y\nCONFIG_CC_STACKPROTECTOR_STRONG=y\n# CONFIG_CC_STACKPROTECTOR_REGULAR is not set\nCONFIG_LOCALVERSION="-tcc"\nCONFIG_HZ=100\n' > $KS/car.txt
printf 'CONFIG_HZ=100\n# CONFIG_CC_STACKPROTECTOR_STRONG is not set\nCONFIG_CC_STACKPROTECTOR_REGULAR=y\nCONFIG_LOCALVERSION="-tcc"\n\nCONFIG_CC_STACKPROTECTOR=y\nCONFIG_ARM=y\n# CONFIG_USB_NET_NET1080 is not set\n' > $KS/built.config
sed 's/^CONFIG_HZ=100$/CONFIG_HZ=200/' $KS/built.config > $KS/other.config
ksum() { bash -c '. "$1"; kconfig_sum "$2"' x $B/drivers/lib.sh "$1"; }
check "drivers/lib.sh kconfig_sum: 차 설정(STRONG, 머리말)과 빌드 설정(REGULAR, 다른 차례·꺼진 줄)이 같은 값, 값 하나가 다르면 다른 값" \
  '[ "$(ksum $KS/car.txt)" = "$(ksum $KS/built.config)" ] && [ "$(ksum $KS/car.txt)" != "$(ksum $KS/other.config)" ] && ksum $KS/car.txt | grep -qx "[0-9a-f]\{64\}"'
cp $B/drivers/lib.sh $B/drivers/config-sum.sh $KS/d/; sed "s/^KCONFIG_SUM=.*/KCONFIG_SUM=$(ksum $KS/car.txt)/" $DI > $KS/d/inputs.sh
(sh $KS/d/config-sum.sh $KS/built.config) > $KS/same.out 2>&1; echo $? > $KS/same.rc
(sh $KS/d/config-sum.sh $KS/other.config) > $KS/diff.out 2>&1; echo $? > $KS/diff.rc
check "drivers/config-sum.sh: 진단 기록 config.txt가 KCONFIG_SUM과 같으면 \"같음\"(0), 다르면 \"다름\"(3)" \
  '[ "$(cat $KS/same.rc)" = 0 ] && grep -q "^같음: " $KS/same.out && [ "$(cat $KS/diff.rc)" = 3 ] && grep -q "^다름: " $KS/diff.out' || cat $KS/same.out $KS/diff.out
# 리뷰 22: sha256sum이 없는 PC. 스크립트가 쓰는 도구만 둔 PATH로(sha256sum 없이) 돌린다
mkdir -p $KS/nb $KS/nb2
for _t in sed grep sort cut dirname; do ln -sf "$(command -v $_t)" $KS/nb/$_t; ln -sf "$(command -v $_t)" $KS/nb2/$_t; done
command -v shasum >/dev/null 2>&1 && ln -sf "$(command -v shasum)" $KS/nb/shasum
(env PATH=$KS/nb2 /bin/sh $KS/d/config-sum.sh $KS/built.config) > $KS/none.out 2>&1; echo $? > $KS/none.rc
check "drivers/config-sum.sh: sha256sum도 shasum도 없으면 \"다름\" 대신 세지 못한다고 멈춤(1)" \
  '[ "$(cat $KS/none.rc)" = 1 ] && grep -q "sha256sum도 shasum도 없어" $KS/none.out && ! grep -q "^다름" $KS/none.out' || cat $KS/none.out
(sh $KS/d/config-sum.sh $KS/d/inputs.sh) > $KS/nocfg.out 2>&1; echo $? > $KS/nocfg.rc
check "drivers/config-sum.sh: CONFIG_ 줄이 없는 파일은 설정 파일이 아니라고 멈춤(1, \"다름\"이 아님)" \
  '[ "$(cat $KS/nocfg.rc)" = 1 ] && grep -q "커널 설정 파일이 아닙니다" $KS/nocfg.out' || cat $KS/nocfg.out
if [ -e $KS/nb/shasum ]; then
  (env PATH=$KS/nb /bin/sh $KS/d/config-sum.sh $KS/built.config) > $KS/sha.out 2>&1; echo $? > $KS/sha.rc
  check "drivers/config-sum.sh: sha256sum이 없으면 shasum -a 256으로 세어 같은 결과(\"같음\")" \
    '[ "$(cat $KS/sha.rc)" = 0 ] && grep -q "^같음: " $KS/sha.out' || cat $KS/sha.out
fi
# 리뷰 81-2: lib.sh kernel_exports·check_ksyms. 가짜 커널 트리(EXPORT_SYMBOL 여러 꼴, .S, params.c의 STANDARD_PARAM_DEF)로
KX=$T/kx; mkdir -p $KX/k/kernel $KX/k/lib $KX/k/arch
printf 'EXPORT_SYMBOL(foo);\nEXPORT_SYMBOL_GPL( bar );\nint baz; /* EXPORT_SYMBOL(no_such) 같은 주석은 들어가도 됨 */\n' > $KX/k/lib/a.c
printf 'EXPORT_SYMBOL(__aeabi_x)\n' > $KX/k/arch/b.S
# 리뷰 81-5: EXPORT_PER_CPU_SYMBOL(_GPL)도 내보내는 것(SMP), EXPORT_UNUSED_SYMBOL은 이 설정에서 내보내지 않음
printf 'EXPORT_PER_CPU_SYMBOL(softnet_data);\nEXPORT_PER_CPU_SYMBOL_GPL(irq_regs);\nEXPORT_UNUSED_SYMBOL(unused_one);\n' > $KX/k/kernel/percpu.c
printf 'STANDARD_PARAM_DEF(int, int, "%%i", kstrtoint);\nSTANDARD_PARAM_DEF(uint, unsigned int, "%%u", kstrtouint);\n' > $KX/k/kernel/params.c
bash -c '. "$1"; kernel_exports "$2"' x $B/drivers/lib.sh $KX/k > $KX/exports.txt
printf 'foo\nbar\n__aeabi_x\nparam_ops_int\nparam_ops_uint\nfoo\n' > $KX/ok.txt
printf 'foo\nstrscpy\nparam_ops_int\n' > $KX/bad.txt
(bash -c '. "$1"; check_ksyms "$2" "$3"' x $B/drivers/lib.sh $KX/ok.txt $KX/exports.txt) > $KX/ok.out 2>&1; echo $? > $KX/ok.rc
(bash -c '. "$1"; check_ksyms "$2" "$3"' x $B/drivers/lib.sh $KX/bad.txt $KX/exports.txt) > $KX/bad.out 2>&1; echo $? > $KX/bad.rc
check "drivers/lib.sh kernel_exports: EXPORT_SYMBOL·EXPORT_SYMBOL_GPL(빈칸 포함)·.S·EXPORT_PER_CPU_SYMBOL(_GPL)의 이름과 STANDARD_PARAM_DEF의 param_ops_*를 정렬해 냄, EXPORT_UNUSED_SYMBOL은 넣지 않음" \
  'for n in __aeabi_x bar foo param_ops_int param_ops_uint softnet_data irq_regs; do grep -qx "$n" $KX/exports.txt || exit 1; done; ! grep -qx unused_one $KX/exports.txt && [ "$(LC_ALL=C sort -u $KX/exports.txt | cmp -s - $KX/exports.txt; echo $?)" = 0 ]' || cat $KX/exports.txt
check "drivers/lib.sh check_ksyms: 부르는 것이 모두 내보내는 것이면 통과(개수), 하나라도 없으면 그 이름을 보이고 실패" \
  '[ "$(cat $KX/ok.rc)" = 0 ] && grep -q "부르는 것 5개가 모두 커널이 내보내는 것" $KX/ok.out && [ "$(cat $KX/bad.rc)" != 0 ] && grep -q "커널이 내보내지 않는 심볼을 부릅니다.*strscpy" $KX/bad.out' || cat $KX/ok.out $KX/bad.out
check "drivers: 빌드는 드라이버마다 nm -u로 커널 심볼을 확인하고, 내보내는 이름 목록은 준비한 트리마다 한 번 만듦. README·차 확인에 Unknown symbol" \
  '! grep -q "\$K.stamp -nt \$K.exports" $B/drivers/build-in-container.sh && grep -q "check_ksyms /tmp/undef.txt \$K.exports" $B/drivers/build-in-container.sh && grep -q "\$TC/bin/arm-eabi-nm -u \$D/\$MNAME.ko" $B/drivers/build-in-container.sh && grep -q "kernel_exports \$K > \$K.exports.tmp" $B/drivers/build-in-container.sh && grep -q "\*\*커널 심볼 확인\*\*" $B/drivers/README.md && grep -q "dmesg에 \`Unknown symbol\`이 없는지" $B/drivers/README.md'  # test-rule-ok: R4 컨테이너 스크립트에 적힌 /tmp 문구를 찾는 grep 문자열(PC에 쓰지 않음)
# .env.local의 NX4_DRV_DOCKER_CONTEXT: build-driver.sh가 이 빌드의 docker 명령에만 DOCKER_CONTEXT로 준다(명령 앞 값이 앞섬).
# 가짜 docker는 받은 DOCKER_CONTEXT를 적고 docker info에서 실패해, 스크립트가 그 앞에서 멈춘다
DX=$T/dx; mkdir -p $DX/bin
printf '#!/bin/sh\necho "ctx=${DOCKER_CONTEXT:-none}" >> %s/calls\nexit 1\n' $DX > $DX/bin/docker; chmod +x $DX/bin/docker
printf 'NX4_DRV_DOCKER_CONTEXT=ctx-from-file\n' > $DX/env
# 셸에 export된 값을 물려받지 않게 세 변수를 뺀다(리뷰 81-9)
dxrun() { rm -f $DX/calls; (env -u DOCKER_CONTEXT -u NX4_DRV_DOCKER_CONTEXT -u DOCKER_HOST PATH=$DX/bin:$PATH "$@" sh $B/scripts/build-driver.sh) > $DX/out 2>&1; echo $? > $DX/rc; }
dxrun NX4_ENV_FILE=$DX/env; cp $DX/calls $DX/calls.file 2>/dev/null; cp $DX/out $DX/out.file
dxrun NX4_ENV_FILE=$DX/env NX4_DRV_DOCKER_CONTEXT=ctx-cmd; cp $DX/calls $DX/calls.cmd 2>/dev/null
dxrun NX4_ENV_FILE=; cp $DX/calls $DX/calls.none 2>/dev/null
# 리뷰 81-7: DOCKER_HOST가 있으면 docker가 DOCKER_CONTEXT보다 먼저 쓰므로, context를 쓸 때는 알리고 멈춘다(docker를 부르지 않음).
# context가 없으면 DOCKER_HOST를 그대로 둔다
dxrun NX4_ENV_FILE=$DX/env DOCKER_HOST=unix:///nx4-test.sock; cp $DX/rc $DX/rc.host; cp $DX/out $DX/out.host; [ -e $DX/calls ] && cp $DX/calls $DX/calls.host
dxrun NX4_ENV_FILE= DOCKER_HOST=unix:///nx4-test.sock; cp $DX/calls $DX/calls.hostonly 2>/dev/null
check "scripts/build-driver.sh: .env.local의 NX4_DRV_DOCKER_CONTEXT를 이 빌드의 docker에만 DOCKER_CONTEXT로 줌(명령 앞 값이 앞섬, 없으면 셸 기본), 알림에 context, DOCKER_HOST가 있으면 알리고 멈춤" \
  '[ "$(cat $DX/rc.host)" = 1 ] && grep -q "DOCKER_HOST(unix:///nx4-test.sock)가 있어 NX4_DRV_DOCKER_CONTEXT(ctx-from-file)가 무시됩니다" $DX/out.host && [ ! -e $DX/calls.host ] && grep -qx "ctx=none" $DX/calls.hostonly && grep -qx "ctx=ctx-from-file" $DX/calls.file && grep -q "Docker context: ctx-from-file" $DX/out.file && grep -q "context ctx-from-file" $DX/out.file && grep -qx "ctx=ctx-cmd" $DX/calls.cmd && grep -qx "ctx=none" $DX/calls.none && ! grep -q "docker context use" $B/scripts/build-driver.sh && grep -q "^# NX4_DRV_DOCKER_CONTEXT=" $B/.env.example' || cat $DX/out.file $DX/calls.file
part "q driver-source.sh"
# --- scripts/driver-source.sh: 동글 드라이버(GPL-2.0)의 대응 소스 묶음(릴리스 자산). 원본 드라이버는 가짜 로컬 저장소 둘로 ---
DS=$T/dsrc; rm -rf $DS; mkdir -p $DS
for r in a b; do
  git init -q $DS/$r; echo "/* src $r */" > $DS/$r/x.c; echo "first $r" > $DS/$r/old.txt
  git -C $DS/$r add x.c old.txt; git -C $DS/$r -c user.name=t -c user.email=t@example.invalid commit -qm one
  git -C $DS/$r rev-parse HEAD > $DS/$r.c1
  echo "later $r" > $DS/$r/x.c; git -C $DS/$r -c user.name=t -c user.email=t@example.invalid commit -qam two
done
dsrun() { (env NX4_DRVSRC_RTL88X2BU_GIT=$DS/a NX4_DRVSRC_RTL88X2BU_COMMIT=$(cat $DS/a.c1) NX4_DRVSRC_RTL8831BU_GIT=$DS/b NX4_DRVSRC_RTL8831BU_COMMIT=$(cat $DS/b.c1) "$@" sh $B/scripts/driver-source.sh $DS/out/src.tar.gz) > $DS/run.out 2>&1; echo $? > $DS/run.rc; }
dsrun
if [ -z "$(cd $B && git status --porcelain -- drivers scripts/build-driver.sh scripts/local-env.sh)" ]; then
  rm -rf $DS/x; mkdir -p $DS/x; tar -xzf $DS/out/src.tar.gz -C $DS/x 2>/dev/null
  DR=$DS/x/hmgapi-nx4-kor-driver-source
  check "driver-source.sh: 원본 드라이버 둘을 고정 커밋 그대로(그 뒤 커밋이 아님), 이 저장소의 drivers/·build-driver.sh(지금 커밋), SOURCE.txt(원본 주소·커밋, 저장소 커밋, 커널 소스 자산·커널 뼈대 사본(#102)과 원래 출처 kernel.org·툴체인의 sha256, 빌드 방법)" \
    '[ "$(cat $DS/run.rc)" = 0 ] && grep -qx "/\* src a \*/" $DR/rtl88x2bu-$(cat $DS/a.c1)/x.c && grep -qx "/\* src b \*/" $DR/rtl8831bu-$(cat $DS/b.c1)/x.c && cmp -s $DR/nx4-kor/drivers/rtl88x2bu/0002-nx4-hal.diff $B/drivers/rtl88x2bu/0002-nx4-hal.diff && cmp -s $DR/nx4-kor/drivers/COPYING $B/drivers/COPYING && cmp -s $DR/nx4-kor/scripts/build-driver.sh $B/scripts/build-driver.sh && grep -q "커밋 $(cat $DS/a.c1) 그대로" $DR/SOURCE.txt && grep -q "hmgapi-nx4-kor 커밋 $(cd $B && git rev-parse HEAD) 의 drivers/" $DR/SOURCE.txt && grep -q "$(. $B/drivers/inputs.sh; echo $MOBIS_SRC_SHA256)" $DR/SOURCE.txt && grep -q "$(. $B/drivers/inputs.sh; echo $KERNEL_SHA256)" $DR/SOURCE.txt && grep -qF "$(. $B/drivers/inputs.sh; echo $KERNEL_COPY_URL)" $DR/SOURCE.txt && grep -qF "$(. $B/drivers/inputs.sh; echo $KERNEL_URL)" $DR/SOURCE.txt && grep -q "$(. $B/drivers/inputs.sh; echo $TOOLCHAIN_SHA256)" $DR/SOURCE.txt && grep -q "sh scripts/build-driver.sh" $DR/SOURCE.txt' || { cat $DS/run.out; ls -R $DS/x | head -30; }
  # 묶음만으로 빌드할 수 있게: build-driver.sh가 읽는 local-env.sh, .ko에 들어가는 빌드 날짜·시각(build-driver.sh와 같은 값, PR #101 리뷰 2)
  DST=$(cd $B && git log -1 --format=%ct -- drivers scripts/build-driver.sh)
  DSD=$(LC_ALL=C TZ=UTC date -r "$DST" '+%b %e %Y' 2>/dev/null || LC_ALL=C TZ=UTC date -d "@$DST" '+%b %e %Y')
  DSH=$(LC_ALL=C TZ=UTC date -r "$DST" '+%H:%M:%S' 2>/dev/null || LC_ALL=C TZ=UTC date -d "@$DST" '+%H:%M:%S')
  check "  묶음에 build-driver.sh가 읽는 local-env.sh와 .ko의 빌드 날짜·시각(BUILD_DATE·BUILD_TIME, drivers/를 마지막으로 바꾼 커밋 시각 UTC)" \
    'cmp -s $DR/nx4-kor/scripts/local-env.sh $B/scripts/local-env.sh && grep -qF "BUILD_DATE=\"$DSD\" BUILD_TIME=\"$DSH\"" $DR/SOURCE.txt' || grep -n BUILD_ $DR/SOURCE.txt
  # 릴리스 워크플로의 SOURCE.txt 확인 줄을 그대로 꺼내 만든 묶음에 bash -eo pipefail로 돌린다(build job과 같은 셸, PR #101 리뷰 1)
  # 빌드 날짜 맞춰 보기(리뷰 8)까지 꺼내, 같은 날짜의 bcmdhd.ko.txt 둘로는 통과하고 다른 날짜면 멈추는지 본다
  sed -n '/tar -tzf "out\/hmgapi-nx4-kor-\$V-driver-source.tar.gz"/,/^          done$/p' $B/.github/workflows/release.yml > $DS/wfcheck.sh
  rm -rf $DS/wf; mkdir -p $DS/wf/out $DS/wf/tmp $DS/wf/drv/rtl88x2bu $DS/wf/drv/rtl8831bu; cp $DS/out/src.tar.gz $DS/wf/out/hmgapi-nx4-kor-9.9.9-driver-source.tar.gz
  for d in rtl88x2bu rtl8831bu; do printf 'driver %s x\nbuild date %s %s\ncflags y\n' $d "$DSD" "$DSH" > $DS/wf/drv/$d/bcmdhd.ko.txt; done
  (cd $DS/wf && V=9.9.9 RUNNER_TEMP=$DS/wf/tmp NX4_DRIVERS=$DS/wf/drv bash -eo pipefail $DS/wfcheck.sh) > $DS/wf.out 2>&1; echo $? > $DS/wf.rc
  printf 'driver rtl8831bu x\nbuild date Jan  1 2000 00:00:00\n' > $DS/wf/drv/rtl8831bu/bcmdhd.ko.txt
  (cd $DS/wf && V=9.9.9 RUNNER_TEMP=$DS/wf/tmp NX4_DRIVERS=$DS/wf/drv bash -eo pipefail $DS/wfcheck.sh) > $DS/wf2.out 2>&1; echo $? > $DS/wf2.rc
  check "  릴리스 워크플로의 SOURCE.txt 확인 줄(pipefail 셸)이 만든 묶음을 통과시키고, .ko의 build date가 SOURCE.txt와 다르면 멈춤(PR #101 리뷰 8)" \
    'grep -q "bcmdhd.ko.txt" $DS/wfcheck.sh && [ "$(cat $DS/wf.rc)" = 0 ] && [ "$(cat $DS/wf2.rc)" != 0 ] && grep -q "빌드 날짜가 .*rtl8831bu/bcmdhd.ko.txt의 build date(Jan  1 2000 00:00:00)와 다릅니다" $DS/wf2.out' || { cat $DS/wfcheck.sh; cat $DS/wf.out $DS/wf2.out; }
  # 맥에서 만들어도 확장 속성(pax 머리의 LIBARCHIVE.xattr·SCHILY.xattr)과 ._ 파일이 들어가지 않음(리눅스 GNU tar 경고, PR #101 리뷰 9)
  check "  묶음에 확장 속성 머리와 ._ 파일이 없음" \
    '! gzip -dc $DS/out/src.tar.gz | grep -aq "LIBARCHIVE\.xattr\|SCHILY\.xattr" && ! gzip -dc $DS/out/src.tar.gz | grep -aq "/\._" && grep -q "COPYFILE_DISABLE=1 tar \$NOX" $B/scripts/driver-source.sh'
  # 같은 .ko(md5)를 얻을 경로·커널 판: build-in-container.sh의 값 그대로(PR #101 리뷰 7)
  check "  SOURCE.txt의 손 빌드에 build-in-container.sh의 커널 트리·KVER·드라이버 폴더(-g라 .ko에 경로가 들어감)" \
    'grep -qF "KSRC=/work/k/linux-3.18.24 KVER=3.18.24-tcc" $DR/SOURCE.txt && grep -qF "/work/nx4/<드라이버>" $DR/SOURCE.txt && grep -q "^K=/work/k/linux-3.18.24$" $B/drivers/build-in-container.sh && grep -q "^KREL=3.18.24-tcc$" $B/drivers/build-in-container.sh' || grep -n "KSRC\|/work" $DR/SOURCE.txt
else
  check "driver-source.sh: drivers/에 커밋하지 않은 수정이 있으면 만들지 않음(묶음이 커밋과 달라짐)" '[ "$(cat $DS/run.rc)" != 0 ] && grep -q "커밋하지 않은 수정이 있습니다" $DS/run.out && [ ! -f $DS/out/src.tar.gz ]' || cat $DS/run.out
fi
# 얕은 클론에서는 빌드 날짜를 정할 수 없어 멈춤(build-driver.sh와 같게, PR #101 리뷰 8). 이 저장소의 지금 파일을 얕은 클론에 커밋해 돌린다
rm -rf $DS/sh0 $DS/sh; git init -q $DS/sh0; echo a > $DS/sh0/a; git -C $DS/sh0 add a; git -C $DS/sh0 -c user.name=t -c user.email=t@example.invalid commit -qm one
echo b > $DS/sh0/a; git -C $DS/sh0 -c user.name=t -c user.email=t@example.invalid commit -qam two
git clone -q --depth 1 file://$DS/sh0 $DS/sh 2>/dev/null
mkdir -p $DS/sh/scripts; cp -R $B/drivers $DS/sh/drivers; cp $B/scripts/driver-source.sh $B/scripts/build-driver.sh $B/scripts/local-env.sh $DS/sh/scripts/
git -C $DS/sh add -A; git -C $DS/sh -c user.name=t -c user.email=t@example.invalid commit -qm three
(env NX4_DRVSRC_RTL88X2BU_GIT=$DS/a NX4_DRVSRC_RTL88X2BU_COMMIT=$(cat $DS/a.c1) NX4_DRVSRC_RTL8831BU_GIT=$DS/b NX4_DRVSRC_RTL8831BU_COMMIT=$(cat $DS/b.c1) sh $DS/sh/scripts/driver-source.sh $DS/out/sh.tar.gz) > $DS/sh.out 2>&1; echo $? > $DS/sh.rc
check "  얕은 클론에서는 틀린 빌드 날짜를 적지 않고 멈춤" '[ "$(git -C $DS/sh rev-parse --is-shallow-repository)" = true ] && [ "$(cat $DS/sh.rc)" != 0 ] && grep -q "얕은 클론에서는 빌드 날짜를 정할 수 없습니다" $DS/sh.out && [ ! -f $DS/out/sh.tar.gz ]' || cat $DS/sh.out
check "  릴리스 워크플로가 SOURCE.txt의 BUILD_DATE·BUILD_TIME을 빌드한 .ko의 bcmdhd.ko.txt build date와 맞춰 봄" \
  'grep -q "tar -xzOf \"out/hmgapi-nx4-kor-\$V-driver-source.tar.gz\" hmgapi-nx4-kor-driver-source/SOURCE.txt" $B/.github/workflows/release.yml && grep -q "s/^build date //p" $B/.github/workflows/release.yml && grep -q "echo \"build date \$BUILD_DATE \$BUILD_TIME\"" $B/drivers/build-in-container.sh'
# 묶음을 만드는 tar가 실패하면(busybox·옛 GNU tar가 옵션을 모름 등) 빈 묶음을 "만듦"으로 내지 않고 멈춤(PR #101 리뷰 10).
# 가짜 tar: 만들기(-cf)만 실패하고 나머지(받은 원본 풀기, 목록)는 진짜 tar로
mkdir -p $DS/ftar; printf '#!/bin/sh\ncase "$*" in *-cf*) echo "tar: unrecognized option" >&2; exit 1 ;; esac\nexec %s "$@"\n' "$(command -v tar)" > $DS/ftar/tar; chmod +x $DS/ftar/tar
rm -f $DS/out/src.tar.gz; dsrun PATH=$DS/ftar:$PATH
check "  묶음을 만드는 tar가 실패하면 멈추고 빈 묶음을 남기지 않음(tar | gzip 파이프는 gzip의 종료 코드만 보임)" \
  '[ "$(cat $DS/run.rc)" != 0 ] && [ ! -f $DS/out/src.tar.gz ] && [ ! -f $DS/out/src.tar.gz.tmp ] && ! grep -q "^만듦:" $DS/run.out && grep -q "unrecognized option\|커밋하지 않은 수정이 있습니다" $DS/run.out' || cat $DS/run.out
dsrun NX4_DRVSRC_RTL8831BU_COMMIT=0123456789abcdef0123456789abcdef01234567
check "  원본 저장소에 고정 커밋이 없으면 만들지 않음" '[ "$(cat $DS/run.rc)" != 0 ] && grep -q "커밋 0123456789abcdef0123456789abcdef01234567이 없습니다\|커밋하지 않은 수정이 있습니다" $DS/run.out' || cat $DS/run.out
check "  릴리스 워크플로가 이 묶음을 만들어(SOURCE.txt 확인) 넘기고 릴리스 자산으로 올림, 모드의 drivers/SOURCE.txt가 그 자산을 가리킴" \
  'grep -q "sh scripts/driver-source.sh \"out/hmgapi-nx4-kor-\$V-driver-source.tar.gz\"" $B/.github/workflows/release.yml && grep -q "nx4/out/hmgapi-nx4-kor-\${{ needs.check.outputs.version }}-driver-source.tar.gz" $B/.github/workflows/release.yml && grep -q "gh release create \"\$TAG\" \"\$F1\" \"\$F2\" \"\$F3\"" $B/.github/workflows/release.yml && grep -q "hmgapi-nx4-kor-\$V-driver-source.tar.gz" $B/scripts/build.sh'
check "  SOURCE.txt 확인은 목록을 파일로 받은 뒤 찾음(tar | grep -q는 pipefail에서 SIGPIPE로 멈춤, PR #101 리뷰 1), PC 빌드의 SOURCE.txt는 driver-source.sh로 만들어 함께 주라고 적음" \
  '! grep -q "tar -tzf .*| *grep" $B/.github/workflows/release.yml && grep -q "tar -tzf \"out/hmgapi-nx4-kor-\$V-driver-source.tar.gz\" > " $B/.github/workflows/release.yml && grep -q "릴리스가 아닌 PC 빌드면" $B/scripts/build.sh'
# 대응 소스가 먼저 가리키는 커널 뼈대 사본이 릴리스에 있는지(#102, PR #139 리뷰 1): release check job과 drivers 워크플로의 같은 step을
# 그대로 꺼내 가짜 gh로(워크플로와 같은 bash -eo pipefail, 저장소 맨 위에서) 돌린다. 인터넷은 쓰지 않는다
for w in release drivers; do
  awk '/name: 커널 뼈대 사본 확인$/ { f = 1 } f && /run: \|$/ { r = 1; next } r && /^$/ { next } r && !/^          / { exit } r { sub(/^          /, ""); print }' $B/.github/workflows/$w.yml > $DS/kc-$w.sh
done
mkdir -p $DS/kcbin
cat > $DS/kcbin/gh <<'EOF'
#!/bin/sh
echo "$*" > "$KC_ARGS"
[ "$KC_RC" = 0 ] || { echo "gh: HTTP 404" >&2; exit "$KC_RC"; }
[ -z "$KC_OUT" ] || echo "$KC_OUT"
EOF
chmod +x $DS/kcbin/gh
kcrun() { rm -f $DS/kc.args; (cd $B && env PATH=$DS/kcbin:$PATH GH_REPO=o/r KC_ARGS=$DS/kc.args KC_RC="$1" KC_OUT="$2" bash -eo pipefail $DS/kc-release.sh) > $DS/kc.out 2>&1; echo $?; }
KCD=sha256:$(. $DI; echo $KERNEL_SHA256)
# GH_REPO는 일부러 다른 값(o/r)으로 둔다: 워크플로를 돌린 저장소가 아니라 사본 주소의 저장소를 읽어야 함(fork의 push 실행, PR #139 리뷰 5)
check "커널 뼈대 사본 확인(release check job과 drivers 워크플로의 같은 step, #102): 사본 주소의 저장소·태그에서 읽어 그 자산의 digest가 KERNEL_SHA256이면 통과, 자산이 없거나 digest가 다르거나 gh가 실패하면 멈춤" \
  '[ -s $DS/kc-release.sh ] && cmp -s $DS/kc-release.sh $DS/kc-drivers.sh && [ "$(kcrun 0 $KCD)" = 0 ] && grep -qF "api repos/jay-park-lab/hmgapi-nx4-kor/releases/tags/$(. $DI; echo $MOBIS_SRC_TAG) " $DS/kc.args && grep -qF "== \"$(. $DI; echo $KERNEL_COPY_URL)\"" $DS/kc.args && [ "$(kcrun 0 "")" = 1 ] && grep -q "커널 뼈대 사본(.*)이 릴리스에 없거나 sha256이 다릅니다(digest: 없음)" $DS/kc.out && [ "$(kcrun 0 sha256:0000)" = 1 ] && grep -q "(digest: sha256:0000)" $DS/kc.out && [ "$(kcrun 1 $KCD)" = 1 ] && grep -q "(digest: 없음)" $DS/kc.out' || { cat $DS/kc-release.sh; cat $DS/kc.args $DS/kc.out; }
part "r qemu-dongle-test.sh"
# --- scripts/qemu-dongle-test.sh(docs/qemu-dongle-test.md): QEMU에서 동글 테스트. 진짜 빌드·QEMU는 동글과 Docker가 있는 PC에서만
# 돌린다. 여기서는 인자·멈춤, 가짜 docker로 빌드 두 단계(같은 볼륨·이미지, 이 테스트 폴더, 드라이버), 가짜 qemu로 넘기는 인자와 기록을 본다
QX=$T/qx; mkdir -p $QX/bin $QX/noqemu $QX/out
qxrun() { (env -u DOCKER_CONTEXT -u NX4_DRV_DOCKER_CONTEXT -u DOCKER_HOST NX4_QEMU_OUT=$QX/out "$@" sh $B/scripts/qemu-dongle-test.sh $QARGS) > $QX/run.out 2>&1; echo $? > $QX/run.rc; }
QARGS=bogus; qxrun PATH=$QX/noqemu:$P0; cp $QX/run.out $QX/usage.out; cp $QX/run.rc $QX/usage.rc
QARGS=matrix; qxrun PATH=$QX/noqemu:$P0; cp $QX/run.out $QX/noq.out; cp $QX/run.rc $QX/noq.rc
# 가짜 qemu: 받은 인자를 적고, 게스트처럼 libusb 잡음·USB 목록·단계 줄을 찍는다. 가짜 docker: 인자와 context를 적고, 폴더 공유
# 확인(test -f, touch /out/.nx4-visible)은 QX_NOVIS·QX_NOOUT이 없으면 된 것처럼 한다
printf '#!/bin/sh\necho "$*" > %s/qemu.args\necho "qemu-system-arm: libusb_kernel_driver_active: -5 [NOT_FOUND]"\necho "1-1 0bda:b831 speed=480 802.11ax WLAN Adapter"\necho "== HAL 인자만: 차 HAL 인자 그대로"\necho "-- a149 결과: AP로 섬=yes, 가장 많이 붙은 기기 0개, 채널: 149 (5745 MHz)"\necho "== 끝"\n' $QX > $QX/bin/qemu-system-arm
cat > $QX/bin/docker <<'E'
#!/bin/sh
echo "ctx=${DOCKER_CONTEXT:-none} $*" >> @QX@/docker.calls
case "$*" in
  *"test -f /src/qemu/build-guest.sh"*) [ -z "${QX_NOVIS:-}" ]; exit $? ;;
  *"touch /out/.nx4-visible"*)
    if [ -z "${QX_NOOUT:-}" ]; then for a in "$@"; do case "$a" in *:/out) touch "${a%:/out}/.nx4-visible" ;; esac; done; fi ;;
esac
exit 0
E
sed -i.bak "s#@QX@#$QX#" $QX/bin/docker
# 멈춘 게스트 흉내: pidfile에 자기 pid를 쓰고 끝나지 않음(exec라 그 pid를 끝내면 출력도 끝남)
mkdir -p $QX/hang
printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = -pidfile ] && echo $$ > "$2"; shift; done\necho "1-1 0bda:b831 speed=480 802.11ax WLAN Adapter"\necho "== HAL 인자만: 차 HAL 인자 그대로"\nexec sleep 60\n' > $QX/hang/qemu-system-arm
chmod +x $QX/bin/qemu-system-arm $QX/bin/docker $QX/hang/qemu-system-arm
QARGS=matrix; qxrun PATH=$QX/bin:$P0 NX4_QEMU_NOBUILD=1; cp $QX/run.out $QX/nofile.out; cp $QX/run.rc $QX/nofile.rc
: > $QX/out/zImage; for f in zImage rootfs.img bcmdhd.ko; do echo x > $QX/out/$f; done
QARGS=matrix; qxrun PATH=$QX/bin:$P0 NX4_QEMU_NOBUILD=1; cp $QX/run.out $QX/m.out; cp $QX/run.rc $QX/m.rc; cp $QX/qemu.args $QX/m.args
QARGS="interactive rtl88x2bu"; qxrun PATH=$QX/bin:$P0 NX4_QEMU_NOBUILD=1 NX4_QEMU_AP_SECS=45; cp $QX/run.out $QX/i.out; cp $QX/run.rc $QX/i.rc; cp $QX/qemu.args $QX/i.args
QARGS=matrix; qxrun PATH=$QX/bin:$P0 NX4_QEMU_NOBUILD=1 NX4_QEMU_USB=0BDA:B831; cp $QX/run.out $QX/badusb.out; cp $QX/run.rc $QX/badusb.rc
# 리뷰 93-1: 게스트가 멈추면 NX4_QEMU_TIMEOUT초 뒤 QEMU를 끝내고 알림, 게스트는 panic=1
QARGS=matrix; _t0=$(date +%s); qxrun PATH=$QX/hang:$QX/bin:$P0 NX4_QEMU_NOBUILD=1 NX4_QEMU_TIMEOUT=3; _t1=$(date +%s); cp $QX/run.out $QX/hang.out
# 리뷰 93-9: 본 스크립트를 TERM으로 끝내면 지킴이·QEMU가 남지 않음(뒤로 돌린 sh는 SIGINT를 무시하므로 TERM으로 본다).
# 파일 이름은 실행마다 달라(pid) 다른 실행의 QEMU를 건드리지 않는다
# env가 sh를 exec하므로 $!가 본 스크립트의 pid다. 결과 폴더는 따로 둔다(앞 실행의 기록과 섞이지 않게)
mkdir -p $QX/tout; for f in zImage rootfs.img bcmdhd.ko; do echo x > $QX/tout/$f; done
env -u DOCKER_CONTEXT -u NX4_DRV_DOCKER_CONTEXT -u DOCKER_HOST NX4_QEMU_OUT=$QX/tout PATH=$QX/hang:$QX/bin:$P0 NX4_QEMU_NOBUILD=1 NX4_QEMU_TIMEOUT=100 sh $B/scripts/qemu-dongle-test.sh matrix > $QX/term.out 2>&1 &
_qs=$!
_i=0; while [ $_i -lt 20 ] && ! ls $QX/tout/qemu.$_qs.pid >/dev/null 2>&1; do sleep 1; _i=$((_i + 1)); done
_qp=$(cat $QX/tout/qemu.$_qs.pid 2>/dev/null)
# 리뷰 93-10: 가짜 qemu가 줄을 찍고 잠든 동안 그 줄이 벌써 기록에 있어야 한다(grep --line-buffered. 묶이면 QEMU가 끝날 때까지 빔)
sleep 2
_qlive=no; grep -aq "^1-1 0bda:b831" $QX/tout/console-matrix-*.log 2>/dev/null && _qlive=yes
# 리뷰 93-11: 이 실행의 프로세스만 본다(같은 체크아웃에서 동시에 도는 다른 실행은 세지 않음). TERM 전에 자식(지킴이·QEMU 파이프라인)을 적어 둔다
_qkids=$(pgrep -P $_qs | tr '\n' ' ')
kill -TERM $_qs 2>/dev/null; sleep 4
# 끝난 본 스크립트를 거둔다(거두지 않으면 좀비라 kill -0이 성공함)
wait $_qs 2>/dev/null
_qalive=no; [ -n "$_qp" ] && kill -0 "$_qp" 2>/dev/null && _qalive=yes
_qleft=; for _p in $_qs $_qkids; do kill -0 $_p 2>/dev/null && _qleft="$_qleft $_p"; done
_qfiles=$(ls $QX/tout/qemu.* 2>/dev/null | tr '\n' ' ')
[ -n "$_qp" ] && kill "$_qp" 2>/dev/null
printf 'NX4_DRV_DOCKER_CONTEXT=ctx-qemu\n' > $QX/env
rm -f $QX/docker.calls
QARGS="matrix rtl88x2bu"; qxrun PATH=$QX/bin:$P0 NX4_ENV_FILE=$QX/env; cp $QX/run.rc $QX/b.rc; cp $QX/docker.calls $QX/b.calls
# 리뷰 93-7: Docker VM이 저장소·결과 폴더를 못 보면 멈춤, 결과 폴더는 절대 경로로
QARGS=matrix; qxrun PATH=$QX/bin:$P0 NX4_ENV_FILE=$QX/env QX_NOVIS=1; cp $QX/run.out $QX/novis.out; cp $QX/run.rc $QX/novis.rc
QARGS=matrix; qxrun PATH=$QX/bin:$P0 NX4_ENV_FILE=$QX/env QX_NOOUT=1; cp $QX/run.out $QX/noout.out; cp $QX/run.rc $QX/noout.rc
mkdir -p $QX/rel/out; for f in zImage rootfs.img bcmdhd.ko; do echo x > $QX/rel/out/$f; done
rm -f $QX/docker.calls
QARGS=matrix; (cd $QX/rel && env -u DOCKER_CONTEXT -u NX4_DRV_DOCKER_CONTEXT -u DOCKER_HOST PATH=$QX/bin:$P0 NX4_ENV_FILE=$QX/env NX4_QEMU_OUT=out sh $B/scripts/qemu-dongle-test.sh matrix) > $QX/rel.out 2>&1
check "scripts/qemu-dongle-test.sh: 모르는 모드는 쓰는 법, qemu-system-arm이 없으면 설치 안내, VID:PID 꼴 확인, 빌드 결과가 없으면 멈춤" \
  '[ "$(cat $QX/usage.rc)" = 1 ] && grep -q "쓰는 법: sh scripts/qemu-dongle-test.sh" $QX/usage.out && [ "$(cat $QX/noq.rc)" = 1 ] && grep -q "qemu-system-arm이 없습니다(맥: brew install qemu)" $QX/noq.out && [ "$(cat $QX/badusb.rc)" = 1 ] && grep -q "NX4_QEMU_USB는 VID:PID" $QX/badusb.out && [ "$(cat $QX/nofile.rc)" = 1 ] && grep -q "zImage가 없습니다" $QX/nofile.out' || cat $QX/usage.out $QX/noq.out $QX/nofile.out
check "  QEMU: virt(ARMv7)에 EHCI로 동글(드라이버별 기본 VID:PID)을 넘기고, MODE·AP·뽑기 초와 panic=1을 게스트에 줌. 기록에서 libusb 잡음은 거르고 단계 줄을 모아 보임" \
  '[ "$(cat $QX/m.rc)" = 0 ] && grep -q -- "-M virt,highmem=off -cpu cortex-a15" $QX/m.args && grep -q "device usb-ehci,id=ehci -device usb-host,bus=ehci.0,vendorid=0x0bda,productid=0xb831" $QX/m.args && grep -q "panic=1 init=/sbin/nx4init MODE=matrix AP_SECS=30 UNPLUG_SECS=90" $QX/m.args && grep -q -- "-pidfile $QX/out/qemu\.[0-9]*\.pid" $QX/m.args && [ "$(cat $QX/i.rc)" = 0 ] && ! ls $QX/out/qemu.* >/dev/null 2>&1 && grep -q "vendorid=0x0bda,productid=0xb812" $QX/i.args && grep -q "MODE=interactive AP_SECS=45" $QX/i.args && grep -q "폰에서 NX4-QEMU-TEST" $QX/i.out && ! grep -q libusb_kernel_driver_active $QX/out/console-matrix-*.log && grep -q "^-- a149 결과: AP로 섬=yes" $QX/m.out && ! grep -q "VM에 동글(0bda:b831)이 보이지 않았습니다" $QX/m.out && grep -q "VM에 동글(0bda:b812)이 보이지 않았습니다" $QX/i.out && ! grep -q "끝까지 돌지 못했습니다" $QX/m.out' || cat $QX/m.out $QX/m.args
check "  멈춘 게스트: NX4_QEMU_TIMEOUT초 뒤 QEMU를 끝내고 시간 제한과 \"== 끝\" 없음을 알림(리뷰 93-1)" \
  'grep -q "3초가 지나도 끝나지 않아 QEMU를 끝냈습니다" $QX/hang.out && grep -q "게스트가 끝까지 돌지 못했습니다" $QX/hang.out && [ $((_t1 - _t0)) -lt 30 ]' || cat $QX/hang.out
check "  본 스크립트를 TERM으로 끝내면 QEMU·지킴이가 남지 않고 실행마다 다른 이름의 파일도 지움(리뷰 93-9)" \
  '[ -n "$_qp" ] && [ -n "$_qkids" ] && [ "$_qalive" = no ] && [ -z "$_qleft" ] && [ -z "$_qfiles" ] && grep -q "PIDF=\$OUT/qemu.\$RUN.pid" $B/scripts/qemu-dongle-test.sh && grep -q "kill -0 \$RUN" $B/scripts/qemu-dongle-test.sh' || echo "  qemu=$_qp kids=$_qkids alive=$_qalive left=$_qleft files=$_qfiles"
check "  QEMU 콘솔은 줄마다 바로 화면·기록에 나옴(grep --line-buffered, 리뷰 93-10): interactive의 뽑기 안내가 제때 보임" \
  '[ "$_qlive" = yes ] && grep -q "grep --line-buffered -av" $B/scripts/qemu-dongle-test.sh' || cat $QX/tout/console-matrix-*.log
check "  빌드: 드라이버 빌드와 같은 이미지·볼륨·context(.env.local NX4_DRV_DOCKER_CONTEXT)로 게스트 커널·드라이버(DRIVER, make 다시 돌리기 횟수), 루트 파일 시스템을 차례로. 게스트 쪽 파일은 drivers/ 밖(tests/qemu/)" \
  '[ "$(cat $QX/b.rc)" = 0 ] && grep -q "^ctx=ctx-qemu run .*-v nx4kor-drivers:/work .*/tests/qemu:/src/qemu:ro .*-e DRIVER=rtl88x2bu .*-e MAKE_TRIES=30 nx4kor-drvbuild bash /src/qemu/build-guest.sh" $QX/b.calls && grep -q "^ctx=ctx-qemu run .*/tests/qemu:/src/qemu:ro .*nx4kor-drvbuild sh /src/qemu/build-rootfs.sh" $QX/b.calls && [ "$(grep -n build-guest.sh$ $QX/b.calls | tail -1 | cut -d: -f1)" -lt "$(grep -n build-rootfs.sh $QX/b.calls | cut -d: -f1)" ] && [ ! -e $B/drivers/qemu ] && grep -q "^QEMU_APK_STATIC_SHA256=[0-9a-f]\{64\}$" $B/tests/qemu/inputs.sh && grep -q "^QEMU_ALPINE_KEYS_SHA256=[0-9a-f]\{64\}$" $B/tests/qemu/inputs.sh && grep -q "make_retry \$Q/zImage.log" $B/tests/qemu/build-guest.sh && grep -q "make_retry \$Q/\$DRIVER.log" $B/tests/qemu/build-guest.sh' || cat $QX/b.calls
check "  Docker VM이 저장소나 결과 폴더를 못 보면 멈추고, 상대 경로 결과 폴더는 절대 경로로 넘김(리뷰 93-7)" \
  '[ "$(cat $QX/novis.rc)" = 1 ] && grep -q "Docker가 이 저장소 폴더를 보지 못합니다" $QX/novis.out && [ "$(cat $QX/noout.rc)" = 1 ] && grep -q "결과 폴더(.*)에 쓴 파일이 이 PC에 보이지 않습니다" $QX/noout.out && grep -q -- "-v $QX/rel/out:/out" $QX/docker.calls && ! grep -q -- "-v out:/out" $QX/docker.calls' || cat $QX/novis.out $QX/noout.out $QX/rel.out
# 리뷰 93-4: 게스트의 AP 판정(ap_ok)을 가짜 pidof로 직접 본다: hostapd가 끝났으면 마지막이 AP여도 섬이 아님
sed -n '/^ap_ok() {/,/^}/p' $B/tests/qemu/nx4init > $QX/apok.sh
mkdir -p $QX/pyes $QX/pno
printf '#!/bin/sh\nexit 0\n' > $QX/pyes/pidof; printf '#!/bin/sh\nexit 1\n' > $QX/pno/pidof; chmod +x $QX/pyes/pidof $QX/pno/pidof
apok() { PATH=$1:$P0 sh -c '. "$1"; ap_ok "$2" && echo yes || echo no' x $QX/apok.sh "$2"; }
_ap="$(apok $QX/pyes ' type AP channel 149 (5745 MHz)')$(apok $QX/pno ' type AP channel 149 (5745 MHz)')$(apok $QX/pyes ' type managed channel 36 (5180 MHz)')$(apok $QX/pno '')"
check "  게스트 init: AP 판정은 끝까지 hostapd가 살아 있고 마지막 정보가 AP일 때만 섬(가짜 pidof로 넷: 살아 있음·AP=섬, 끝남·AP, 살아 있음·managed, 끝남·없음=아님)" \
  '[ "$_ap" = yesnonono ] && grep -q "if ap_ok \"\$t\"; then ok=yes; else ok=no; fi" $B/tests/qemu/nx4init' || echo "  $_ap"
# interactive의 AP는 DHCP 서버(dnsmasq)도 띄워 폰이 IP를 받게 한다. ap·dhcp_on을 꺼내(/tmp는 테스트 폴더로 바꿔) 가짜 hostapd·iw·ip·
# dnsmasq로 돌린다: IP 받은 기기 수, 기록에는 종류와 IP 모양일 때만 IP(숫자로 시작하는 MAC이 IP 자리에 남지 않음), hostapd 줄의 MAC은
# 가림, dnsmasq 자신의 시작 줄은 보임(PR #103 리뷰 1~3), dhcp를 주지 않은 AP(matrix)에는 DHCP 줄이 없음
mkdir -p $QX/fk $QX/gt
sed -n '/^ap_ok() {/,/^}/p; /^nomac() /p; /^dhcp_on() {/,/^}/p; /^ap() {/,/^}/p' $B/tests/qemu/nx4init | sed "s#/tmp/#$QX/gt/#g" > $QX/apdhcp.sh  # test-rule-ok: R4 QEMU 게스트의 /tmp를 ${QX}로 바꾸는 sed 식(PC에 쓰지 않음)
for c in ip pkill pidof; do printf '#!/bin/sh\nexit 0\n' > $QX/fk/$c; done
# 가짜 hostapd: 폰이 붙은 줄(MAC 포함)을 표준 출력에. 콘솔로 낼 때 가려져야 함(PR #103 리뷰 2)
printf '#!/bin/sh\necho "wlan0: AP-STA-CONNECTED 02:1a:2b:3c:4d:5e"\n' > $QX/fk/hostapd
printf '#!/bin/sh\nexec %s 0.3\n' "$(command -v sleep)" > $QX/fk/sleep
printf '#!/bin/sh\ncase "$*" in *"station dump"*) echo "Station aa:bb:cc:dd:ee:01 (on wlan0)" ;; *info*) printf "\\ttype AP\\n\\tchannel 149 (5745 MHz)\\n" ;; esac\n' > $QX/fk/iw
cat > $QX/fk/dnsmasq <<EOF
#!/bin/sh
echo "\$*" > $QX/dnsmasq.args
for a; do case \$a in --dhcp-leasefile=*) L=\${a#*=} ;; esac; done
echo "1800000000 aa:bb:cc:dd:ee:01 192.168.43.23 Jay-iPhone 01:aa:bb:cc:dd:ee:01" > "\$L"
echo "dnsmasq: started, version 2.90 DNS disabled" >&2
echo "dnsmasq-dhcp[9]: 1 DHCPDISCOVER(wlan0) aa:bb:cc:dd:ee:01" >&2
echo "dnsmasq-dhcp[9]: 2 DHCPDISCOVER(wlan0) 02:1a:2b:3c:4d:5e" >&2
echo "dnsmasq-dhcp[9]: 1 DHCPACK(wlan0) 192.168.43.23 aa:bb:cc:dd:ee:01 Jay-iPhone" >&2
EOF
chmod +x $QX/fk/*
PATH=$QX/fk:$P0 AP_SECS=10 sh -c '. "$1"; ap phone a 149 "" dhcp; ap g6 g 6 ""' x $QX/apdhcp.sh > $QX/apdhcp.out 2>&1
check "  게스트 init: interactive AP는 wlan0에 192.168.43.1/24를 주고 dnsmasq(게이트웨이·DNS 없음)로 IP를 빌려줌, 결과 줄에 IP 받은 기기 수, 기록은 종류와 IP만(MAC·폰 이름 없음), matrix AP에는 DHCP 없음" \
  'grep -q "^-- phone 결과: AP로 섬=yes, 가장 많이 붙은 기기 1개, IP 받은 기기 1개(DHCP 돎), 채널:" $QX/apdhcp.out && grep -qx "DHCPACK 192.168.43.23" $QX/apdhcp.out && grep -qx "DHCPDISCOVER" $QX/apdhcp.out && ! grep -q "DHCPDISCOVER [0-9]" $QX/apdhcp.out && ! grep -q "Jay-iPhone\|aa:bb:cc\|02:1a" $QX/apdhcp.out && grep -q "wlan0: AP-STA-CONNECTED <MAC>" $QX/apdhcp.out && grep -qx "dnsmasq: started, version 2.90 DNS disabled" $QX/apdhcp.out && grep -q "^-- g6 결과: AP로 섬=yes, 가장 많이 붙은 기기 1개, 채널:" $QX/apdhcp.out && grep -q -- "--log-facility=- .*--interface=wlan0 --bind-interfaces .*--dhcp-range=192.168.43.10,192.168.43.50,255.255.255.0,1h --dhcp-option=3 --dhcp-option=6" $QX/dnsmasq.args && grep -q "ip addr add 192.168.43.1/24 dev wlan0" $B/tests/qemu/nx4init && grep -q "^  ap phone a 149 \"\" dhcp$" $B/tests/qemu/nx4init && grep -q "usr/sbin/dnsmasq" $B/tests/qemu/build-rootfs.sh && grep -q "^QEMU_ALPINE_PKGS=\".* dnsmasq\"$" $B/tests/qemu/inputs.sh' || cat $QX/apdhcp.out
part "t make_retry·check_cflags"
# lib.sh make_retry: 가짜 make. $MR/plan의 줄마다 한 번씩: segv(에뮬레이션 충돌 꼴, 실패 대상 둘: 상대 경로 호스트 도구와
# 절대 경로 .ko), err(다른 오류), ok. 부른 횟수는 $MR/calls
MR=$T/mr; mkdir -p $MR/bin $MR/k/scripts/dtc
cat > $MR/bin/make <<E
#!/bin/sh
n=\$(( \$(cat $MR/calls 2>/dev/null || echo 0) + 1 )); echo \$n > $MR/calls
case "\$(sed -n "\${n}p" $MR/plan)" in
  segv) echo "Segmentation fault (core dumped)"; echo "make[2]: *** [scripts/Makefile.host:108: scripts/dtc/flattree.o] Error 139"
        echo "make[2]: *** [scripts/Makefile.modpost:90: $MR/out/bcmdhd.ko] Error 4"; exit 2 ;;
  err) echo "foo.c:1: error: something"; exit 2 ;;
  *) echo built; exit 0 ;;
esac
E
chmod +x $MR/bin/make
mr() { rm -f $MR/calls; printf '%s\n' "$@" > $MR/plan; mkdir -p $MR/out; : > $MR/k/scripts/dtc/flattree.o; : > $MR/out/bcmdhd.ko
  (env PATH=$MR/bin:$PATH $MRX bash -c '. "$1"; make_retry "$2" "$3" -j2' x $B/drivers/lib.sh $MR/log $MR/k) > $MR/out.txt 2>&1; echo $? > $MR/rc; }
mr segv ok
check "drivers/lib.sh make_retry: 에뮬레이션 충돌(Segmentation fault)이면 실패한 대상(make 폴더 기준 상대 경로, 절대 경로 .ko)을 지우고 이어서 다시 돌려 성공" \
  '[ "$(cat $MR/rc)" = 0 ] && [ "$(cat $MR/calls)" = 2 ] && [ ! -e $MR/k/scripts/dtc/flattree.o ] && [ ! -e $MR/out/bcmdhd.ko ] && grep -q "다시 돌림(1번째 실패" $MR/out.txt && grep -q built $MR/log && grep -q "Segmentation fault" $MR/log' || cat $MR/out.txt
mr $(i=0; while [ $i -lt 30 ]; do printf 'segv '; i=$((i+1)); done) ok
check "drivers/lib.sh make_retry: 기본은 모두 30번까지(서른 번째도 충돌이면 실패)" '[ "$(cat $MR/rc)" = 1 ] && [ "$(cat $MR/calls)" = 30 ] && grep -q "모두 30번까지" $MR/out.txt' || cat $MR/out.txt
MRX=MAKE_TRIES=4; mr segv segv segv ok; MRX=
check "drivers/lib.sh make_retry: MAKE_TRIES(build-driver.sh NX4_DRV_TRIES, 기본 30)로 횟수를 바꿈" \
  '[ "$(cat $MR/rc)" = 0 ] && [ "$(cat $MR/calls)" = 4 ] && grep -q "모두 4번까지" $MR/out.txt && grep -q "MAKE_TRIES=\"\${NX4_DRV_TRIES:-30}\"" $B/scripts/build-driver.sh' || cat $MR/out.txt
mr err ok
check "drivers/lib.sh make_retry: 다른 오류는 다시 돌리지 않고 바로 실패, 대상은 지우지 않음" \
  '[ "$(cat $MR/rc)" = 1 ] && [ "$(cat $MR/calls)" = 1 ] && [ -e $MR/k/scripts/dtc/flattree.o ] && grep -q "error: something" $MR/out.txt' || cat $MR/out.txt
check "drivers/kernel/prepare.sh: 커널 준비의 make(defconfig, olddefconfig, modules_prepare)는 모두 make_retry로(리뷰 10·17)" \
  'grep -q "^M() { make_retry " $B/drivers/kernel/prepare.sh && grep -q "^M defconfig " $B/drivers/kernel/prepare.sh && grep -q "^M olddefconfig olddefconfig" $B/drivers/kernel/prepare.sh && grep -q "^M modules_prepare .*modules_prepare" $B/drivers/kernel/prepare.sh && ! grep -q "^ *make " $B/drivers/kernel/prepare.sh'
# lib.sh check_cflags(리뷰 14): 가짜 .cmd(첫 줄이 컴파일 명령)로
CF=$T/cf
cfrun() { (env $CFX bash -c '. "$1"; check_cflags "$2"' x $B/drivers/lib.sh $CF) > $CF.out 2>&1; echo $? > $CF.rc; }
cfobj() { mkdir -p $CF/$1; printf 'cmd_%s/x.o := /work/tc/bin/arm-eabi-gcc -Wp,-MD,%s/.x.o.d -O2 %s -fno-common -Wall -c -o %s/x.o %s/x.c\n' $CF/$1 $CF/$1 "$2" $CF/$1 $CF/$1 > $CF/$1/.x.o.cmd; }
rm -rf $CF; cfobj a "-march=armv7-a -mabi=aapcs-linux"; cfobj b "-march=armv7-a -mabi=aapcs-linux"
printf 'cmd_%s/built-in.o := arm-eabi-ld -EL -r -o built-in.o a.o\n' $CF > $CF/.built-in.o.cmd
cfrun
check "drivers/lib.sh check_cflags: 모든 오브젝트의 옵션이 같고 -march=armv7-a면 통과(링크 .cmd·-Wp 경로는 보지 않음)" \
  '[ "$(cat $CF.rc)" = 0 ] && grep -q "오브젝트 2개가 같음, -march=armv7-a" $CF.out' || cat $CF.out
# 고정한 지문(inputs.sh EXPECTED_CFLAGS_SHA256, 리뷰 18): 같으면 통과, 모든 오브젝트가 똑같이 옵션 하나가 빠져 다르면 실패
CFS=$(sed -n 's/.*(\([0-9a-f]\{64\}\))$/\1/p' $CF.out)
CFX=EXPECTED_CFLAGS_SHA256=$CFS; cfrun
check "drivers/lib.sh check_cflags: 옵션 지문이 EXPECTED_CFLAGS_SHA256과 같으면 통과" '[ "$(cat $CF.rc)" = 0 ] && [ -n "$CFS" ]' || cat $CF.out
cfobj a "-march=armv7-a -mabi=aapcs-linux -fno-strict-overflow"; cfobj b "-march=armv7-a -mabi=aapcs-linux -fno-strict-overflow"; cfrun; CFX=
check "drivers/lib.sh check_cflags: 모든 오브젝트가 똑같이 옵션이 달라(서로는 같음) 지문이 고정 값과 다르면 실패하고 옵션 묶음을 보임" \
  '[ "$(cat $CF.rc)" != 0 ] && grep -q "컴파일 옵션 지문이 고정한 값과 다릅니다" $CF.out && grep -q "옵션 묶음: .*-fno-strict-overflow" $CF.out' || cat $CF.out
cfobj a "-march=armv7-a -mabi=aapcs-linux"; cfobj b "-march=armv7-a -mabi=aapcs-linux"
cfobj b "-march=armv5t -Wa,-march=armv7-a -mabi=aapcs-linux"; cfrun
check "drivers/lib.sh check_cflags: 한 오브젝트라도 옵션이 다르면(cc-option이 armv5t로 넘어감) 실패" \
  '[ "$(cat $CF.rc)" != 0 ] && grep -q "오브젝트마다 컴파일 옵션이 다릅니다" $CF.out' || cat $CF.out
cfobj a "-march=armv5t -Wa,-march=armv7-a -mabi=aapcs-linux"; cfrun
check "drivers/lib.sh check_cflags: 모두 같아도 armv7-a가 아니면 실패" \
  '[ "$(cat $CF.rc)" != 0 ] && grep -q "\-march=armv7-a가 아닙니다" $CF.out' || cat $CF.out
area_end
