#!/bin/sh
# PC(맥)에서 NX4 KOR 모드의 스크립트를 가짜 헤드유닛으로 돌린다(입구). 테스트는 영역 파일 tests/mod/<영역>.sh에 있고,
# 이 입구는 영역을 차례로 하나씩(영역마다 따로 프로세스·따로 테스트 폴더) 돌려 결과를 모은다(#124). 규칙은 docs/development.md "테스트".
#   sh tests/mod-test.sh                 모든 영역(실패하면 FAIL 줄과 종료 코드 1)
#   sh tests/mod-test.sh status dongle   고른 영역만(고치는 중에 빨리 볼 때. 리뷰·합치기 전에는 모든 영역)
#   sh tests/mod-test.sh --list          영역 목록(영역 이름과 하는 일)
#   sh tests/mod-test.sh --each          모든 영역을 차례대로, 그다음 거꾸로 돌려 두 번의 결과 줄이 같은지 견줌(영역이 다른 영역의
#                                        차례에 기대지 않는지 보는 것. 두 번 도므로 오래 걸림)
#   HMGAPI_SRC=<HMG-API 저장소>         engine·build·fit 영역: 임시 키로 scripts/build.sh를 끝까지 돌리고, 만든 모드를 HMG-API 엔진
#                                        (PC JVM)에 설치해 서비스·앱 등록과 차종 제한(NX4.KOR 260902만)을 본다(.env.local에 적어도 됨).
#                                        없으면 그 영역은 skip
#   ANDROID_HOME                         fit 영역: hooks.jar를 진짜로 만들고 곧 회전 그림 테스트(NearFitTest, #67)와 길안내 출력 지문(FitSameTest, #146)을 돌린다. 없으면 skip
# 끝에 구간별 걸린 시간과 ok 수, 영역별 합, 끝 줄 "모두 통과(ok N개)" 또는 "실패 N개(ok M개)". 같은 HMGAPI_SRC로 함께 도는
# 다른 테스트·손 빌드와는 scripts/build.sh가 빌드 한 번씩 잠근다(build.sh "HMGAPI_SRC 잠금"). KEEP=1: 영역마다 테스트 폴더를 남김
B=$(cd "$(dirname "$0")/.." && pwd)
# 영역 목록(차례대로 돈다). 새 영역은 여기, tests/mod/<영역>.sh, docs/development.md "테스트"의 코드 경로·영역 표에 함께 더한다
# (static 영역의 테스트 규칙 검사가 셋이 맞는지 봄)
AREAS="static install diag status dongle fetch drivers engine fit build"

usage() { echo "쓰는 법: sh tests/mod-test.sh [--list | --each | <영역>...]  영역: $AREAS" >&2; exit 2; }
EACH=
case "$1" in
  --list)
    for a in $AREAS; do printf '%-8s %s\n' $a "$(sed -n '2s/^# tests\/mod\/[a-z]*\.sh: \(.*\)(#124 영역 파일).*/\1/p' $B/tests/mod/$a.sh)"; done
    exit 0 ;;
  --each) EACH=1; shift; [ $# = 0 ] || usage ;;
  -*) usage ;;
esac
SEL=
for a in "$@"; do
  case " $AREAS " in *" $a "*) ;; *) echo "모르는 영역: $a" >&2; usage ;; esac
  # 같은 영역을 두 번 주면 한 번만 돈다(두 번 돌면 결과 줄이 겹쳐 "같은 이름"으로 실패함, PR #142 리뷰 3)
  case " $SEL " in *" $a "*) ;; *) SEL="$SEL $a" ;; esac
done
[ -n "$SEL" ] || SEL=$AREAS

_td=${TMPDIR:-/tmp}; _td=${_td%/}
RUN=$(mktemp -d "${_td:-/tmp}/nx4-kor-run.XXXXXX")
if [ -n "$KEEP" ]; then echo "실행 기록 폴더: $RUN"; else trap 'rm -rf $RUN' EXIT; fi
_t0=$(date +%s)

# runall <기록 폴더> <영역>...: 영역을 차례로 하나씩 돌린다. 화면에는 영역의 출력을 그대로 내고, 기록 폴더에 영역마다
# <영역>.log(출력)·<영역>.rc(종료 코드), 영역이 남기는 <영역>.results(결과 줄, tests/lib.sh의 ok·bad·skip)·<영역>.parts(구간 시간)·
# <영역>.count(영역의 셈, area_end)를 둔다
runall() {
  _rd=$1; shift; mkdir -p $_rd
  for a in "$@"; do
    { NX4_TEST_RUN=$_rd sh $B/tests/mod/$a.sh 2>&1; echo $? > $_rd/$a.rc; } | tee $_rd/$a.log
  done
}
# 결과 줄(ok·FAIL·skip)을 모아 정렬한다. 화면 출력이 아니라 영역의 결과 파일에서 읽는다(실패 뒤 덤프한 출력이 섞이지 않게)
results() { for a in $2; do cat $1/$a.results 2>/dev/null; done | LC_ALL=C sort; }
# rcount <기록 폴더> <영역> <ok|FAIL|skip>: 그 영역의 결과 파일에서 그 결과의 줄 수. 결과 파일이 없으면(첫 결과 전에 멈춘 영역) 0
rcount() { if [ -f $1/$2.results ]; then grep -c "^$3 " $1/$2.results; else echo 0; fi; }

runall $RUN/1 $SEL
if [ -n "$EACH" ]; then
  _rev=; for a in $SEL; do _rev="$a $_rev"; done
  echo; echo "== --each: 거꾸로 차례($_rev)로 다시 돌림"
  runall $RUN/2 $_rev
fi

# 영역이 끝까지 돌지 않았으면(area_end에 닿지 않음: 영역의 셈이 없음) 결과 줄과 상관없이 실패로 센다. FAIL 없이 종료 코드가 0이
# 아닌 것(영역 파일의 셸 오류 등), 영역의 셈과 결과 파일의 줄 수가 다른 것(서브셸 안의 결과 등 영역이 세지 못한 결과)도 같다
broken=0
for a in $SEL; do
  _rc=$(cat $RUN/1/$a.rc 2>/dev/null)
  _cnt="$(rcount $RUN/1 $a ok) $(rcount $RUN/1 $a FAIL) $(rcount $RUN/1 $a skip)"
  if [ ! -f $RUN/1/$a.count ]; then echo "영역 실패: $a 가 끝까지 돌지 않았습니다(종료 코드 ${_rc:-?})"; broken=$((broken + 1))
  elif [ "$_rc" != 0 ] && [ "$(rcount $RUN/1 $a FAIL)" = 0 ]; then echo "영역 실패: $a 가 FAIL 줄 없이 종료 코드 ${_rc}로 끝났습니다"; broken=$((broken + 1))
  elif [ "$(cat $RUN/1/$a.count)" != "$_cnt" ]; then echo "영역 실패: $a 의 결과 줄 수(ok·FAIL·skip $_cnt)가 영역의 셈($(cat $RUN/1/$a.count))과 다릅니다"; broken=$((broken + 1))
  fi
done
# 테스트 이름은 모든 영역을 통틀어 하나뿐이어야 한다(나누기 전후 대조·실패 찾기의 열쇠, docs/development.md "테스트" 규칙 9)
_dup=$(results $RUN/1 "$SEL" | uniq -d)
[ -z "$_dup" ] || { echo "영역 실패: 같은 이름의 테스트 줄이 둘 이상입니다:"; echo "$_dup" | sed 's/^/  /'; broken=$((broken + 1)); }
if [ -n "$EACH" ]; then
  results $RUN/1 "$SEL" > $RUN/r1; results $RUN/2 "$SEL" > $RUN/r2
  if cmp -s $RUN/r1 $RUN/r2; then echo "--each: 차례대로와 거꾸로의 결과 줄이 같음($(grep -c . $RUN/r1)줄)"
  else echo "영역 실패: --each 차례대로와 거꾸로의 결과 줄이 다릅니다(< 차례대로, > 거꾸로):"; diff $RUN/r1 $RUN/r2 | grep '^[<>]' | sed 's/^/  /'; broken=$((broken + 1))
  fi
fi

# 걸린 시간(#124): 구간마다 "초 ok (FAIL) 영역 구간", 그 아래 영역별 합(긴 차례). 끝 줄은 그 뒤에 둔다
echo
echo "걸린 시간(구간별, 초):"
for a in $SEL; do cat $RUN/1/$a.parts 2>/dev/null; done > $RUN/parts
awk -F'\t' '{ printf "  %4d초  ok %3d%s  %-8s %s\n", $1, $2, ($3 > 0 ? "  FAIL " $3 : ""), $4, $5 }' $RUN/parts
echo "영역별 합(긴 차례):"
awk -F'\t' '{ t[$4] += $1; o[$4] += $2 } END { for (g in t) printf "  %4d초  ok %3d  %s\n", t[g], o[g], g }' $RUN/parts | sort -rn
echo "전체 $(( $(date +%s) - _t0 ))초"
echo
# 끝 줄: "모두 통과(ok N개)" 또는 "실패 N개(ok M개)". skip이 있으면 그 수도. --each면 첫 번(차례대로)의 수. 영역의 결과 파일로 센다
oks=0; fails=0; skips=0
for a in $SEL; do
  oks=$((oks + $(rcount $RUN/1 $a ok))); fails=$((fails + $(rcount $RUN/1 $a FAIL))); skips=$((skips + $(rcount $RUN/1 $a skip)))
done
fails=$((fails + broken))
_sum="ok ${oks}개"; [ $skips = 0 ] || _sum="$_sum, skip ${skips}개"
if [ $fails = 0 ]; then echo "모두 통과($_sum)"; else echo "실패 ${fails}개($_sum)"; exit 1; fi
