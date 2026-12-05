#!/system/bin/sh
# HMG-API 서비스 "launch"(mod.json, start=manual, restart=false). 이 모드의 다른 서비스는 버튼 요청의 "req"(svc/req.sh),
# USB 진단의 "diag", 칩 없는 차의 "nochip"(svc/nochip.sh), USB Wi-Fi 동글의 "dongle"이다.
# 관리 앱(StatusActivity)이 열릴 때 `hmgapid service-start launch`로 부른다(hmgapid는 이 모드의 앱일 때만 받는다).
# bin/status.sh를 root로 한 번 돌리고 끝난다: 상태 파일을 새로 쓴다(설치 중이면 끝난 뒤 한 번 더 쓰는 --wait를 남김).
# 앱은 상태 파일이 바뀌면 화면을 다시 그린다. [지금 재부팅]·[무선 다시 붙이기]는 누를 때 서비스 req가 받는다(감시자 없음, #82).
# 끝줄(한 줄 요약)은 hmgapid 기록(hmgapid service-log nx4-kor launch)에 남는다.
. ${NX4_APP:-${HMGAPI_MOD_DIR:-/data/hmgapi/mods/nx4-kor}}/svc/env.sh
umask 077
mkdir -p ${APLOG%/*}
exec sh $NX4_APP/bin/status.sh
