#!/bin/sh
# tests/mod/donglestock.sh: svc/dongle.sh 부팅: 먼저 올라 있는 bcmdhd(순정·이 모드의 다른 드라이버) 내리기(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh donglestock
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin donglestock
part "l1 dongle.sh 부팅(먼저 올라 있는 bcmdhd)"
mkpkg; mkstatus; mkdongle
# 순정 bcmdhd가 먼저 올라 칩을 찾는 중(initstate coming, 차: 9.8~18초) → 끝난 뒤(live) 내림. HAL은 올라 있는 모듈을 다시 올리지 않으므로
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 1.2; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
check "  순정 bcmdhd(rtw_country_code 매개변수 없음)가 먼저 올라 칩을 찾는 중이면 끝나기(initstate live)를 기다려 rmmod 한 번(다음 Wi-Fi 요청에 HAL이 우리 것을 올림, PR #99 리뷰 1)" \
  '[ "$(grep -c "^rmmod" $T/mcalls)" = 1 ] && grep -qx "rmmod bcmdhd live" $T/mcalls && ! grep -q "^bcmdhd " $T/dmodules && grep -q "먼저 올라 있던 bcmdhd(stock)를 내림" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters $T/dprocnet/rtl88x2bu; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; echo live > $T/dsysmod/bcmdhd/initstate; dgrun NX4_DONGLE_SETTLE=0
check "  이 모드의 다른 드라이버(rtl88x2bu, /proc/net/rtl88x2bu)가 올라 있고 꽂힌 동글은 rtl8831bu면 내림" 'grep -qx "rmmod bcmdhd live" $T/mcalls && grep -q "먼저 올라 있던 bcmdhd(rtl88x2bu)를 내림" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters $T/dprocnet/rtl8851bu; : > $T/dsysmod/bcmdhd/parameters/rtw_country_code; dgrun NX4_DONGLE_SETTLE=0
check "  올라 있는 것이 꽂힌 동글의 드라이버(rtl8831bu, /proc/net/rtl8851bu)면 내리지 않음" '! grep -q "^rmmod" $T/mcalls && ! grep -q "먼저 올라 있던" $T/dg.out' || cat $T/dg.out
dgreset; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate; dgrun RMMOD_FAIL=1 NX4_DONGLE_SETTLE=0
check "  내리지 못하면 이번 부팅에는 우리 것이 올라가지 않을 수 있다고 알리고 이어 감" '[ "$(cat $T/dg.rc)" = 0 ] && grep -q "먼저 올라 있던 bcmdhd(stock)를 내리지 못함(live): HAL이 그것을 둔 채라" $T/dg.out' || cat $T/dg.out
# 칩이 있는 내비인데 HMG-API 표시 파일이 아직 없음: 서비스가 볼 때는 SDIO가 비었다가, 순정이 칩 찾기를 하는 동안(coming) 칩이 보임(PR #99 리뷰 8)
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 0.8; mkdir -p $T/dsdio/mmc1:0001:1; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun NX4_DONGLE_SETTLE=0; wait $_dc
check "  칩 찾기가 끝날 때 Wi-Fi 칩(SDIO)이 보이면 순정 bcmdhd를 내리지 않고 건 것을 풀고 기록을 지움(표시 파일이 아직 없는 칩 차, PR #99 리뷰 8)" \
  '! grep -q "^rmmod" $T/mcalls && grep -qx "umount $T/dslot/bcmdhd.ko" $T/mcalls && [ -z "$(mounted)" ] && [ ! -e $T/ddongle ] && grep -q "Wi-Fi 칩이 보임" $T/dg.out' || cat $T/dg.out $T/mcalls
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo coming > $T/dsysmod/bcmdhd/initstate
( /bin/sleep 0.8; mkdir -p $T/dsdio/mmc1:0001:1; echo live > $T/dsysmod/bcmdhd/initstate ) & _dc=$!; dgrun UMOUNT_FAIL=1 NX4_DONGLE_SETTLE=0; wait $_dc
check "  그때 건 것을 풀지 못하면 그렇다고 남김(재부팅하면 풀림, PR #99 리뷰 12)" '! grep -q "^rmmod" $T/mcalls && grep -q "두었지만 건 것을 풀지 못함(재부팅하면 풀림)" $T/dg.out && [ ! -e $T/ddongle ]' || cat $T/dg.out
dgreset; : > $T/ddmesg; echo "bcmdhd 1234567 0 - Live 0xbf000000" > $T/dmodules; mkdir -p $T/dsysmod/bcmdhd/parameters; echo live > $T/dsysmod/bcmdhd/initstate; dgrun NX4_DONGLE_SETTLE=0
check "  순정 bcmdhd가 이번 부팅에 칩 켜기를 포기한 줄이 없으면 내리지 않음(동작 중일 수 있음)" '! grep -q "^rmmod" $T/mcalls && grep -q "칩 켜기를 포기한 줄이 없음: 내리지 않음" $T/dg.out' || cat $T/dg.out
area_end
