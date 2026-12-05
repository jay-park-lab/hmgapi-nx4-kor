#!/bin/sh
# PC(맥)에서 NX4 KOR 모드의 스크립트를 가짜 헤드유닛으로 돌린다(입구). 테스트는 영역 파일 tests/mod/<영역>.sh에 있고,
# 이 입구는 영역을 한 번에 여러 개씩(영역마다 따로 프로세스·따로 테스트 폴더) 돌려 결과를 모은다(#124). 규칙은 docs/development.md "테스트".
#   sh tests/mod-test.sh                 모든 영역(실패하면 FAIL 줄과 종료 코드 1)
#   sh tests/mod-test.sh status dongle   고른 영역만(고치는 중에 빨리 볼 때. 리뷰·합치기 전에는 모든 영역)
#   sh tests/mod-test.sh --list          영역 목록(영역 이름과 하는 일)
#   sh tests/mod-test.sh --each          모든 영역을 목록 차례로, 그다음 거꾸로 띄워 두 번의 결과 줄이 같은지 견줌(영역이 다른 영역에
#                                        기대지 않는지 보는 것. 두 번 도므로 오래 걸림)
#   NX4_TEST_JOBS=<수>                   한 번에 돌리는 영역 수(기본: CPU 수와 6 중 작은 값). 1이면 하나씩 차례로
#   NX4_TEST_ORDER=shuffle               영역을 띄우는 차례를 섞음(NX4_TEST_SEED=<수>로 같은 차례를 다시 냄. 같은 awk에서만 같음)
#   HMGAPI_SRC=<HMG-API 저장소>         engine·build·fit 영역: 임시 키로 scripts/build.sh를 끝까지 돌리고, 만든 모드를 HMG-API 엔진
#                                        (PC JVM)에 설치해 서비스·앱 등록과 차종 제한(NX4.KOR 260902만)을 본다(.env.local에 적어도 됨).
#                                        없으면 그 영역은 skip
#   ANDROID_HOME                         fit 영역: hooks.jar를 진짜로 만들고 곧 회전 그림 테스트(NearFitTest, #67)와 길안내 출력 지문(FitSameTest, #146)을 돌린다. 없으면 skip
# 화면에는 영역이 끝날 때마다 한 줄(통과·실패, 수, 걸린 초)을 내고, 실패한 영역은 그 영역의 출력 전체를 낸다(영역의 출력을 줄마다 보려면
# 영역 파일을 직접 돌린다: sh tests/mod/<영역>.sh). 끝에 구간별 걸린 시간과 ok 수, 영역별 합, 끝 줄 "모두 통과(ok N개)" 또는 "실패 N개
# (ok M개)". 같은 HMGAPI_SRC로 함께 도는 다른 테스트·손 빌드와는 scripts/build.sh가 빌드 한 번씩 잠근다(build.sh "HMGAPI_SRC 잠금").
# KEEP=1: 영역마다 테스트 폴더와 입구의 기록 폴더(영역마다 출력·결과 파일)를 남김
#
# 입구가 실행 중에 보는 것(docs/development.md "테스트" 지키게 하는 장치):
# - 영역이 끝까지 돌았는지(area_end), 종료 코드와 FAIL 줄이 맞는지, 영역의 셈과 결과 파일의 줄 수가 같은지, 이름이 하나뿐인지
# - 저장소 체크아웃: 영역이 끝날 때마다 git의 HEAD·상태 줄·HEAD와 다른 파일마다의 내용 체크섬, git이 무시하는 빌드 결과의 이름과
#   시작 뒤 바뀌었는지를 앞 것과 견준다. 바뀌었으면 그사이 돈 영역들과 바뀐 줄을 적어 실패(규칙 4)
# - 남은 프로세스: 영역마다 따로 프로세스 그룹으로 띄우고(setsid, 없으면 set -m), 영역이 끝난 뒤 그 그룹에 남은 프로세스가 있으면
#   거두고 실패(규칙 5). 그룹을 따로 둘 수 없으면(setsid가 없고 작업 제어를 켜지 못함) 이 검사만 건너뛰고 그렇다고 적는다
B=$(cd "$(dirname "$0")/.." && pwd)
# 영역 목록. 오래 걸리는 것부터 적는다(이 차례로 띄우므로 긴 영역이 먼저 돈다. 시간은 끝에 내는 "영역별 합"으로 본다). 새 영역은
# 여기, tests/mod/<영역>.sh, docs/development.md "테스트"의 코드 경로·영역 표에 함께 더한다(static 영역의 테스트 규칙 검사가 셋이
# 맞는지 봄)
AREAS="install diag drivers status build dongle donglewatch statustake nochip donglestock donglenow reconnect statusguard fit static engine fetch"

usage() { echo "쓰는 법: sh tests/mod-test.sh [--list | --each | <영역>...]  영역: $AREAS" >&2; exit 2; }
EACH=
case "$1" in
  --list)
    for a in $AREAS; do printf '%-11s %s\n' $a "$(sed -n '2s/^# tests\/mod\/[a-z]*\.sh: \(.*\)(#124 영역 파일).*/\1/p' $B/tests/mod/$a.sh)"; done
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

# 한 번에 돌리는 영역 수. 상한 6: 14코어 맥에서 전체 시간이 5개 99초, 6개 87초, 7개 93초, 10개 92초(PR 3에서 잰 값). 더 많이 띄우면
# 영역마다 느려져(디스크·프로세스 띄우기) 가장 긴 영역이 늘어난다
_nc=$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null)
case "$_nc" in ''|*[!0-9]*|0) _nc=1 ;; esac
JOBS=${NX4_TEST_JOBS:-$_nc}
[ -n "$NX4_TEST_JOBS" ] || [ $JOBS -le 6 ] || JOBS=6
case "$JOBS" in ''|*[!0-9]*|0*) echo "NX4_TEST_JOBS는 1 이상의 수여야 합니다: $JOBS" >&2; exit 2 ;; esac
# 띄우는 차례
case "$NX4_TEST_ORDER" in
  '') ;;
  shuffle)
    _seed=${NX4_TEST_SEED:-$(( ($(date +%s) + $$) % 100000 ))}
    SEL=$(for a in $SEL; do echo $a; done | awk -v s=$_seed 'BEGIN { srand(s) } { printf "%.9f\t%s\n", rand(), $0 }' | sort | cut -f2 | tr '\n' ' ')
    echo "차례를 섞음(NX4_TEST_SEED=$_seed)" ;;
  *) echo "NX4_TEST_ORDER는 shuffle만 받습니다: $NX4_TEST_ORDER" >&2; exit 2 ;;
esac

_td=${TMPDIR:-/tmp}; _td=${_td%/}
RUN=$(mktemp -d "${_td:-/tmp}/nx4-kor-run.XXXXXX")
if [ -n "$KEEP" ]; then echo "실행 기록 폴더: $RUN"; fi
_t0=$(date +%s)

# 영역마다 따로 프로세스 그룹: setsid(리눅스)가 있으면 그것으로 띄우고, 없으면(맥) set -m(작업 제어)으로 백그라운드 작업마다 그룹을
# 만든다. setsid를 먼저 쓰는 까닭: dash의 set -m은 터미널이 있으면 자기가 앞 그룹이 될 때까지 SIGTTIN을 보내, 터미널 뒤(sh … &)에서
# 돌리면 입구가 멈춘다(PR #147 리뷰 1). 같은 까닭으로 bash(맥 sh)가 아니면 set -m은 터미널 뒤에서 돌 때(ps의 pgid와 tpgid가 다름.
# 터미널이 없으면 tpgid가 0 이하)는 켜지 않는다. 둘 다 안 되면 남은 프로세스 검사를 건너뛴다(입구 자신의 그룹을 거두지 않게).
# 작업 제어는 영역을 띄울 때만 켠다(켜 두면 입구의 sleep·git도 따로 그룹이 되어 터미널의 Ctrl-C가 입구에 오지 않음)
if command -v setsid >/dev/null 2>&1; then PG=setsid
else
  PG=none
  if [ -n "$BASH_VERSION" ]; then _fg=yes
  else _fg=$(ps -o pgid= -o tpgid= -p $$ 2>/dev/null | awk '{ print ($2 <= 0 || $1 == $2) ? "yes" : "no" }')
  fi
  if [ "$_fg" = yes ]; then
    set -m 2>/dev/null
    case $- in *m*) PG=m; set +m ;; esac
  fi
fi
[ $PG != none ] || echo "참고: 영역을 따로 프로세스 그룹으로 띄울 수 없어(setsid 없음, 작업 제어를 못 켬 또는 터미널 뒤에서 돎) 남은 프로세스 검사를 건너뜁니다"

# 저장소 체크아웃의 모습: HEAD, 상태 줄, HEAD와 다른 파일(고친 것·새 것)마다 내용 체크섬. 바뀌면 어느 줄이 바뀌었는지로 무엇이
# 바뀌었는지 보인다(이미 고친 파일을 더 고친 것은 그 파일의 내용 줄). git이 아니면 비교를 건너뛴다. --no-optional-locks: 같은
# 체크아웃의 git 명령(사용자의 커밋 등)과 index 잠금으로 부딪치지 않게. 영역이 끝날 때마다 한 번(git 다섯·cksum·find, 0.1초 안)
snap() {
  echo "HEAD $(git --no-optional-locks -C "$B" rev-parse HEAD)"
  git --no-optional-locks -C "$B" status --porcelain --untracked-files=all | sed 's/^/상태 /'
  _fs=$({ git --no-optional-locks -C "$B" diff HEAD --name-only; git --no-optional-locks -C "$B" ls-files --others --exclude-standard; } |
    while IFS= read -r _f; do [ ! -f "$B/$_f" ] || printf '%s\n' "$_f"; done)
  [ -z "$_fs" ] || printf '%s\n' "$_fs" | (cd "$B" && tr '\n' '\0' | xargs -0 cksum) | sed 's/^/내용 /'
  # git이 무시하는 빌드 결과(out/·mod/app/·mod/bin/busybox): 영역이 저장소에 만들거나 바꾸면 손 빌드·배포가 그것을 쓴다(PR #147
  # 리뷰 2). 묶음·차 기록이라 클 수 있어 내용 체크섬 대신 이름과, 입구가 시작한 뒤 바뀌었는지(find -newer)만 본다
  git --no-optional-locks -C "$B" ls-files --others --ignored --exclude-standard -- out mod/app mod/bin | sed 's/^/무시 /'
  (cd "$B" && find out mod/app mod/bin -type f -newer $RUN/stamp 2>/dev/null) | sed 's/^/시작 뒤 바뀜 /'
}
: > $RUN/stamp
if git -C "$B" rev-parse --is-inside-work-tree >/dev/null 2>&1; then GIT=1; snap > $RUN/snap 2>&1
else GIT=; echo "참고: $B 가 git 체크아웃이 아니어서 체크아웃 비교를 건너뜁니다"
fi

# 실행 중에 찾은 문제(체크아웃이 바뀜, 남은 프로세스): 화면에 내고 $RUN/problems에 한 줄씩 적는다(끝에 실패로 셈)
problem() { echo "영역 실패: $1"; echo "$1" >> $RUN/problems; }

# 지금 도는 영역(띄운 차례)과 그 수, 영역마다 pid·띄운 시각(pid_<영역>·t0_<영역>)
RUNNING=; NRUN=0
# start <기록 폴더> <영역>: 영역을 백그라운드로 띄운다. 감싸는 sh가 영역의 종료 코드를 <영역>.rc에 쓰고 끝난다(입구는 이 파일로
# 끝난 것을 안다). 표준 입력은 /dev/null(작업 제어 아래 백그라운드가 터미널을 읽으면 멈춤)
start() {
  if [ $PG = setsid ]; then _s=setsid; else _s=; fi
  [ $PG != m ] || set -m
  NX4_TEST_RUN=$1 $_s sh -c 'sh "$1" < /dev/null; echo $? > "$2"' area $B/tests/mod/$2.sh $1/$2.rc > $1/$2.log 2>&1 &
  eval "pid_$2=$!; t0_$2=$(date +%s)"
  [ $PG != m ] || set +m
  RUNNING="$RUNNING $2"; NRUN=$((NRUN + 1))
}
# left <그룹>: 그 프로세스 그룹에 남은 프로세스("pid 명령"). 입구가 띄운 그룹만 보므로 기계의 다른 프로세스와 섞이지 않는다
left() { ps -A -o pid= -o pgid= -o command= | awk -v g=$1 '$2 == g { $2 = ""; print }'; }
# finish <기록 폴더> <영역>: 끝난 영역을 거두고, 남은 프로세스·체크아웃을 보고, 한 줄을 낸다(실패면 영역의 출력 전체)
finish() {
  eval "_p=\$pid_$2; _s=\$t0_$2"
  wait $_p 2>/dev/null
  _el=$(( $(date +%s) - _s )); _lp=
  _new=; for _x in $RUNNING; do [ $_x = $2 ] || _new="$_new $_x"; done; RUNNING=$_new; NRUN=$((NRUN - 1))
  if [ $PG != none ]; then
    # 영역이 거둔 프로세스가 막 끝나는 중일 수 있어 2초까지 기다린다
    _k=0; _left=$(left $_p)
    while [ -n "$_left" ] && [ $_k -lt 10 ]; do sleep 0.2; _k=$((_k + 1)); _left=$(left $_p); done
    if [ -n "$_left" ]; then
      problem "$2 가 끝난 뒤 그 영역이 띄운 프로세스가 남았습니다(거둠, 규칙 5): $(echo "$_left" | sed 's/^ *//' | tr '\n' ';' | cut -c1-300)"
      kill -TERM -$_p 2>/dev/null; _lp=", 남은 프로세스"
    fi
  fi
  if [ -n "$GIT" ]; then
    snap > $RUN/snap.new 2>&1
    if ! cmp -s $RUN/snap $RUN/snap.new; then
      problem "저장소 체크아웃이 바뀌었습니다(규칙 4. $2 가 끝날 때 봄, 그사이 돈 영역:$2$RUNNING. 테스트 중에 손으로 고쳤다면 다시 돌림. < 앞, > 뒤): $(diff $RUN/snap $RUN/snap.new | grep '^[<>]' | tr '\n' ';' | cut -c1-400)"
      mv $RUN/snap.new $RUN/snap
    fi
  fi
  _rc=$(cat $1/$2.rc 2>/dev/null)
  _c=$(cat $1/$2.count 2>/dev/null)
  set -- "$1" "$2" $_c
  # 영역의 한 줄은 "통과·실패"로 시작한다(테스트 결과 줄 ok·FAIL·skip과 섞이지 않게)
  # 테스트는 모두 통과했어도 남은 프로세스가 있으면 실패 줄(위의 "영역 실패" 줄, PR #147 리뷰 3. 출력은 다시 내지 않음)
  if [ "$_rc" = 0 ] && [ -n "$3" ] && [ "$4" = 0 ] && [ -n "$_lp" ]; then
    printf '실패 %-11s ok %3s개%s  %3d초\n' $2 $3 "$_lp" $_el
  elif [ "$_rc" = 0 ] && [ -n "$3" ] && [ "$4" = 0 ]; then
    printf '통과 %-11s ok %3s개%s  %3d초\n' $2 $3 "$([ "$5" = 0 ] || echo ", skip $5개")" $_el
  else
    printf '실패 %-11s ok %s개, FAIL %s개, 종료 코드 %s%s  %3d초\n' $2 "${3:-?}" "${4:-?}" "${_rc:-?}" "$_lp" $_el
    echo "---- $2 출력 ----"; cat $1/$2.log; echo "---- $2 출력 끝 ----"
  fi
}
# runall <기록 폴더> <영역>...: 영역을 적은 차례로 띄우되 한 번에 JOBS개까지 돌린다. 끝난 영역은 0.2초마다 <영역>.rc로 찾는다.
# 기록 폴더에 영역마다 <영역>.log(출력)·<영역>.rc(종료 코드), 영역이 남기는 <영역>.results(결과 줄, tests/lib.sh의 ok·bad·skip)·
# <영역>.parts(구간 시간)·<영역>.count(영역의 셈, area_end)를 둔다
runall() {
  _rd=$1; shift; mkdir -p $_rd
  _queue="$*"
  while [ -n "$_queue" ] || [ $NRUN -gt 0 ]; do
    while [ -n "$_queue" ] && [ $NRUN -lt $JOBS ]; do
      set -- $_queue; _a=$1; shift; _queue="$*"
      start $_rd $_a
    done
    _done=; for _a in $RUNNING; do [ ! -f $_rd/$_a.rc ] || _done="$_done $_a"; done
    if [ -z "$_done" ]; then sleep 0.2; continue; fi
    for _a in $_done; do finish $_rd $_a; done
  done
}
# 멈추게 하면(Ctrl-C, TERM) 도는 영역의 그룹을 거두고 나간다(작업 제어 아래 영역은 터미널의 Ctrl-C를 받지 않음)
stopall() {
  for _a in $RUNNING; do
    eval "_p=\$pid_$_a"
    if [ $PG != none ]; then kill -TERM -$_p 2>/dev/null; else kill -TERM $_p 2>/dev/null; fi
  done
}
trap 'stopall; exit 130' INT
trap 'stopall; exit 143' TERM
if [ -z "$KEEP" ]; then trap 'rm -rf $RUN' EXIT; fi
# 결과 줄(ok·FAIL·skip)을 모아 정렬한다. 화면 출력이 아니라 영역의 결과 파일에서 읽는다(실패 뒤 덤프한 출력이 섞이지 않게)
results() { for a in $2; do cat $1/$a.results 2>/dev/null; done | LC_ALL=C sort; }
# rcount <기록 폴더> <영역> <ok|FAIL|skip>: 그 영역의 결과 파일에서 그 결과의 줄 수. 결과 파일이 없으면(첫 결과 전에 멈춘 영역) 0
rcount() { if [ -f $1/$2.results ]; then grep -c "^$3 " $1/$2.results; else echo 0; fi; }

_n=0; for a in $SEL; do _n=$((_n + 1)); done
echo "영역 ${_n}개를 한 번에 ${JOBS}개씩 돌립니다(띄우는 차례:$(for a in $SEL; do printf ' %s' $a; done))"
runall $RUN/1 $SEL
if [ -n "$EACH" ]; then
  _rev=; for a in $SEL; do _rev="$a $_rev"; done
  echo; echo "== --each: 거꾸로 차례($_rev)로 다시 돌림"
  runall $RUN/2 $_rev
fi

# 영역이 끝까지 돌지 않았으면(area_end에 닿지 않음: 영역의 셈이 없음) 결과 줄과 상관없이 실패로 센다. FAIL 없이 종료 코드가 0이
# 아닌 것(영역 파일의 셸 오류 등), 영역의 셈과 결과 파일의 줄 수가 다른 것(서브셸 안의 결과 등 영역이 세지 못한 결과)도 같다
echo
broken=0
for a in $SEL; do
  _rc=$(cat $RUN/1/$a.rc 2>/dev/null)
  _cnt="$(rcount $RUN/1 $a ok) $(rcount $RUN/1 $a FAIL) $(rcount $RUN/1 $a skip)"
  if [ ! -f $RUN/1/$a.count ]; then echo "영역 실패: $a 가 끝까지 돌지 않았습니다(종료 코드 ${_rc:-?})"; broken=$((broken + 1))
  elif [ "$_rc" != 0 ] && [ "$(rcount $RUN/1 $a FAIL)" = 0 ]; then echo "영역 실패: $a 가 FAIL 줄 없이 종료 코드 ${_rc}로 끝났습니다"; broken=$((broken + 1))
  elif [ "$(cat $RUN/1/$a.count)" != "$_cnt" ]; then echo "영역 실패: $a 의 결과 줄 수(ok·FAIL·skip $_cnt)가 영역의 셈($(cat $RUN/1/$a.count))과 다릅니다"; broken=$((broken + 1))
  fi
done
# 실행 중에 찾은 문제(위에 이미 냄)
[ ! -f $RUN/problems ] || broken=$((broken + $(grep -c . $RUN/problems)))
# 테스트 이름은 모든 영역을 통틀어 하나뿐이어야 한다(나누기 전후 대조·실패 찾기의 열쇠, docs/development.md "테스트" 규칙 9)
_dup=$(results $RUN/1 "$SEL" | uniq -d)
[ -z "$_dup" ] || { echo "영역 실패: 같은 이름의 테스트 줄이 둘 이상입니다:"; echo "$_dup" | sed 's/^/  /'; broken=$((broken + 1)); }
if [ -n "$EACH" ]; then
  results $RUN/1 "$SEL" > $RUN/r1; results $RUN/2 "$SEL" > $RUN/r2
  if cmp -s $RUN/r1 $RUN/r2; then echo "--each: 목록 차례와 거꾸로의 결과 줄이 같음($(grep -c . $RUN/r1)줄)"
  else echo "영역 실패: --each 목록 차례와 거꾸로의 결과 줄이 다릅니다(< 목록 차례, > 거꾸로):"; diff $RUN/r1 $RUN/r2 | grep '^[<>]' | sed 's/^/  /'; broken=$((broken + 1))
  fi
fi

# 걸린 시간(#124): 구간마다 "초 ok (FAIL) 영역 구간", 그 아래 영역별 합(긴 차례). 끝 줄은 그 뒤에 둔다
echo "걸린 시간(구간별, 초):"
for a in $SEL; do cat $RUN/1/$a.parts 2>/dev/null; done > $RUN/parts
awk -F'\t' '{ printf "  %4d초  ok %3d%s  %-11s %s\n", $1, $2, ($3 > 0 ? "  FAIL " $3 : ""), $4, $5 }' $RUN/parts
echo "영역별 합(긴 차례):"
awk -F'\t' '{ t[$4] += $1; o[$4] += $2 } END { for (g in t) printf "  %4d초  ok %3d  %s\n", t[g], o[g], g }' $RUN/parts | sort -rn
echo "전체 $(( $(date +%s) - _t0 ))초(영역 합 $(awk -F'\t' '{ s += $1 } END { print s + 0 }' $RUN/parts)초, 한 번에 ${JOBS}개)"
echo
# 끝 줄: "모두 통과(ok N개)" 또는 "실패 N개(ok M개)". skip이 있으면 그 수도. --each면 첫 번(목록 차례)의 수. 영역의 결과 파일로 센다
oks=0; fails=0; skips=0
for a in $SEL; do
  oks=$((oks + $(rcount $RUN/1 $a ok))); fails=$((fails + $(rcount $RUN/1 $a FAIL))); skips=$((skips + $(rcount $RUN/1 $a skip)))
done
fails=$((fails + broken))
_sum="ok ${oks}개"; [ $skips = 0 ] || _sum="$_sum, skip ${skips}개"
if [ $fails = 0 ]; then echo "모두 통과($_sum)"; else echo "실패 ${fails}개($_sum)"; exit 1; fi
