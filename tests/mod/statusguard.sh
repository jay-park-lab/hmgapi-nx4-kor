#!/bin/sh
# tests/mod/statusguard.sh: status.sh 부팅 보호 판정(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh statusguard
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin statusguard
part "j status.sh 부팅 보호 판정"
mkpkg; mkstatus
# HMG-API 부팅 보호(#18, HMG-API rc.6 이후 zygote.c: 올리기 전 값으로 이번 부팅 횟수 ≥ 3이거나 starts ≥ 6이면 그 시작의 훅을 끔).
# 파일 값은 이번 zygote 시작이 올린 뒤 값(hook/starts, hook/boot "<boot_id> <이번 부팅 횟수>"). 이번 부팅 커널 줄(NX4_DMESG)이
# 있으면 그것을 따르고, 없으면 파일로 본다. 다음 시작(재부팅)은 이번 부팅 횟수가 0부터라 starts < 6이면 재부팅만 안내(노랑),
# 아니면 다시 설치(빨강)
HK=$T/shook
# gset <starts, 빈 값이면 파일 없음> [hook/boot 내용, 없으면 파일 없음]. starts는 zygote처럼 줄바꿈 없이 쓴다
gset() { rm -f $HK/starts $HK/boot; [ -n "$1" ] && printf %s "$1" > $HK/starts; [ -n "$2" ] && echo "$2" > $HK/boot; return 0; }
zl() { printf '%s\n' "$@" > $T/sdmesg; }
ZL="hmgapid, exec /system/bin/app_process.hmgapi-stock"
GMSG1="HMG-API가 이번 부팅에만 무선 기능을 껐습니다(부팅 보호). 내비를 재부팅하고 3분 넘게 켜 두세요. 또 생기면 마지막으로 넣거나 바꾼 모드를 HMG-API 앱에서 꺼 주세요."
GMSG2="HMG-API가 재부팅이 너무 잦은 것으로 보고 무선 기능을 껐습니다. HMG-API를 지우지 말고 HMG-API USB로 다시 설치(업데이트)한 뒤 재부팅하고, 3분 넘게 켜 두세요."
# gv 1|2: 판정이 bootguard이고 그 수준·문구
gv() { [ "$(sv verdict)" = bootguard ] && [ "$(sv verdict_lv)" = $1 ] && if [ $1 = 1 ]; then [ "$(sv verdict_msg)" = "$GMSG1" ]; else [ "$(sv verdict_msg)" = "$GMSG2" ]; fi; }
streset; : > $HK/enable; zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=6, this boot 0), $ZL"; gset 7 "test-boot-id 1"; stsh
check "status.sh 부팅 보호: 이번 부팅 커널 줄이 boot guard이고 starts=7(다음 재부팅도 꺼짐) → bootguard 빨강(지우지 말고 다시 설치), 요약 '훅 꺼짐(부팅 보호)'" \
  'gv 2 && [ "$(sv s1)" = "설치: HMG-API 훅 꺼짐(부팅 보호)" ]' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL"; gset 4 "test-boot-id 4"; stsh
check "  한 부팅 안에서 3번 못 떠 꺼짐(this boot 3), starts=4 → 노랑 '이번 부팅에만 … 재부팅'(재부팅하면 이번 부팅 횟수 0부터, starts 4 < 6)" 'gv 1' || cat $T/status.txt
gset 5 "test-boot-id 4"; stsh; _g5=$(sv verdict_lv); gset 6 "test-boot-id 4"; stsh
check "  경계: starts=5면 노랑, 6이면 빨강(다음 시작이 starts 6으로 꺼짐)" '[ "$_g5" = 1 ] && gv 2' || cat $T/status.txt
gset 0; stsh
check "  그 사이 HMG-API를 다시 설치함(starts=0, hook/boot 지움) → 노랑 재부팅 안내" 'gv 1' || cat $T/status.txt
gset; stsh
check "  starts를 못 읽으면 빨강(다시 설치)" 'gv 2' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks on, start 6 (this boot 1), $ZL"; gset 6 "test-boot-id 1"; stsh
check "  커널 줄 'hooks on, start 6 (this boot 1)'이면 starts=6이어도 부팅 보호 아님(ready)" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks on, start 3 (this boot 3), $ZL" "<6>[  200.100000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL"
gset 4 "test-boot-id 4"; stsh; _gz1=$(sv verdict)
zl "<6>[    9.812000] hmgapi-hook: zygote, hooks off (boot guard, starts=3, this boot 3), $ZL" "<6>[  300.100000] hmgapi-hook: zygote, hooks on, start 1 (this boot 1), $ZL"
gset 1 "test-boot-id 1"; stsh
check "  zygote가 같은 부팅에 다시 시작하면 마지막 줄을 따름(on → guard는 부팅 보호, guard → on은 아님)" '[ "$_gz1" = bootguard ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
zl "<6>[    3.000000] hmgapi-hook: zygote, hooks off (disable file), $ZL"; gset 9 "test-boot-id 9"; stsh
check "  커널 줄이 'hooks off (disable file)'이면 횟수가 높아도 부팅 보호 아님" '[ "$(sv verdict)" != bootguard ]' || cat $T/status.txt
# 커널 줄이 없을 때(로그가 밀려남 등): 파일로 본다. 이번 시작이 꺼짐 = 이번 부팅 횟수 ≥ 4, 또는 이번 부팅에 센 기록이 있고 starts ≥ 7
: > $T/sdmesg
gset 4 "test-boot-id 4"; stsh
check "status.sh 부팅 보호(커널 줄 없음): 이번 부팅 4번째 시작(hook/boot), starts=4 → bootguard 노랑" 'gv 1' || cat $T/status.txt
gset 3 "test-boot-id 3"; stsh
check "  이번 부팅 3번째 시작(올리기 전 2라 켜짐)이면 아님" '[ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 7 "test-boot-id 1"; stsh
check "  재부팅을 넘어 7번째(올리기 전 6)이고 이번 부팅 1번째 → bootguard 빨강" 'gv 2' || cat $T/status.txt
gset 6 "test-boot-id 1"; stsh; _gf6=$(sv verdict); gset 5 "test-boot-id 2"; stsh
check "  starts=6·5(올리기 전 5·4라 켜짐)면 아님(rc.4 규칙의 starts≥4로 보지 않음)" '[ "$_gf6" = ready ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 7 "other-boot 5"; stsh; _gfo=$(sv verdict); gset 7; stsh
check "  hook/boot가 다른 부팅 것이거나 없으면(이번 부팅 zygote가 세지 않음·watcher가 지움) starts=7이 남아 있어도 아님" '[ "$_gfo" = ready ] && [ "$(sv verdict)" = ready ]' || cat $T/status.txt
gset 4 "test-boot-id 4"; stsh BOOT_ID=$T/nobootid; _gnb=$(sv verdict); _gnbl=$(sv verdict_lv); gset 3; stsh BOOT_ID=$T/nobootid
check "  boot_id를 못 읽으면 zygote처럼 모든 시작을 한 부팅으로 셈: starts=4면 bootguard 빨강(다음 시작도 꺼짐), 3이면 아님" \
  '[ "$_gnb" = bootguard ] && [ "$_gnbl" = 2 ] && [ "$(sv verdict)" != bootguard ]' || cat $T/status.txt
gset 7 "test-boot-id 4"; : > $HK/disable; stsh; _gd=$(sv verdict); rm -f $HK/disable $HK/enable; stsh; _ge=$(sv verdict); : > $HK/enable
rm -f $T/sinst; stsh
check "  hook/disable이 있거나 hook/enable이 없으면(횟수가 멈춘 옛 값) 아님, HMG-API가 없으면 nohmgapi" '[ "$_gd" = ready ] && [ "$_ge" = ready ] && [ "$(sv verdict)" = nohmgapi ]' || cat $T/status.txt
: > $T/sdmesg
rm -f $T/ps.out $T/features
area_end
