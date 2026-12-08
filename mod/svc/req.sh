#!/system/bin/sh
# HMG-API 서비스 "req"(mod.json, start=manual, restart=false, #82). 관리 앱(StatusActivity)이 [지금 재부팅]·[무선 다시 붙이기]를
# 누르거나 뒷좌석 버클 테스트 값을 고르면(#127) 앱 개인 폴더에 요청 파일(reboot.req·reconnect.req·belt.req)을 쓴 뒤 `hmgapid service-start req`로 부른다(hmgapid는 이 모드의
# 앱일 때만 받는다). bin/status.sh --take를 root로 한 번 돌리고 끝난다: 있는 요청을 받아 재부팅하거나 svc/dongle.sh --now·
# svc/reconnect.sh --now를 따로 띄우거나 뒷좌석 버클 테스트 값을 공개 파일에 쓴다.
# 버튼을 누르지 않으면 돌지 않는다(#82 전에는 화면을 열 때마다 감시자 status.sh --watch가 10분 동안 1초마다 깼다).
. ${NX4_APP:-${HMGAPI_MOD_DIR:-/data/hmgapi/mods/nx4-kor}}/svc/env.sh
umask 077
mkdir -p ${APLOG%/*}
exec sh $NX4_APP/bin/status.sh --take
