#!/bin/sh
# tests/mod/fit.sh: hooks.jar 빌드와 곧 회전 그림(NearFitTest), 길안내 출력 지문(FitSameTest)(#124 영역 파일). 입구 tests/mod-test.sh가 부른다: sh tests/mod-test.sh fit
# 규칙은 docs/development.md "테스트": 이 영역에 필요한 것은 이 영역 안에서 만든다(tests/lib.sh의 만드는 함수), 파일은 ${T} 안에만 쓴다
B=$(cd "$(dirname "$0")/../.." && pwd)
. "$B/tests/lib.sh"
area_begin fit
part "u2 build-hooks.sh·곧 회전(NearFitTest)·길안내 출력 지문(FitSameTest)"
if [ -n "$HMGAPI_SRC" ]; then
  HS=$(cd "$HMGAPI_SRC" && pwd)
  # hooks.jar(#67): ANDROID_HOME이 있으면 scripts/build-hooks.sh로 진짜로 만든다. 없으면 빌드 시험은 자리만 채운 파일로 본다
  if [ -n "$ANDROID_HOME" ]; then
    (HMGAPI_SRC=$HS ANDROID_HOME=$ANDROID_HOME sh $B/scripts/build-hooks.sh $T/hooks.jar) > $T/hooks.out 2>&1; echo $? > $T/hooks.rc
    check "build-hooks: hooks.jar를 만듦(hooks/src를 HMG-API 런타임에 대고 컴파일, d8)" '[ "$(cat $T/hooks.rc)" = 0 ] && [ -s $T/hooks.jar ]' || cat $T/hooks.out
    DD=$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -t/ -k1 -V | tail -n 1)dexdump
    if [ -x "$DD" ]; then
      "$DD" $T/hooks.jar 2>/dev/null | sed -n "s/^ *Class descriptor *: '\(.*\)'$/\1/p" > $T/hooks.classes
      check "  hooks.jar 덱스에는 우리 클래스만(HMG-API 런타임·iAP2 스텁 없음), 진입 클래스와 DiPO 부분, 동글 서비스의 AP 도구(ApTool), 뒷좌석 벨트 조회 기록(RearBelt·BeltLog, #126), 넘기기 다시 부르기(Iap2Handover, #131), 키 프레임 요청(CpKeyFrame·KeyFrameGate, #122), 차선 들이기(Iap2Lanes·dipo/LaneBytes, #90), 길안내 출력의 새로 쓴 부분(dipo/TurnArrow·LaneArrows·HudList·TbtResend, #146)이 있음" \
        '[ -s $T/hooks.classes ] && ! grep -v "^Lio/github/jayparklab/nx4kor/hook/" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/Nx4KorHooks;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/KorTbt;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/CpTurnsFit;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/ApTool;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/RearBelt;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/BeltLog;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/CpKeyFrame;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/KeyFrameGate;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/Iap2Handover;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/Iap2Lanes;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/LaneBytes;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/TurnArrow;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/LaneArrows;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/HudList;" $T/hooks.classes && grep -qx "Lio/github/jayparklab/nx4kor/hook/dipo/TbtResend;" $T/hooks.classes' || cat $T/hooks.classes
      check "  hooks.jar 덱스에 [무선 다시 붙이기]의 도구(ReconnectTool, #122)가 있음(app_process로 hooks.jar에서 부름)" 'grep -qx "Lio/github/jayparklab/nx4kor/hook/ReconnectTool;" $T/hooks.classes' || cat $T/hooks.classes
    fi
    # KP 2.4.10에서 더해진 곧 회전 그림 판단(회전교차로 32, 각도 없는 진입 램프, 지하차도·고가)과 CpIcons를 PC에서 돌린다(PR #74 리뷰 6).
    # hooks/src를 build-hooks.sh와 같은 클래스 경로(android.jar, HMG-API 런타임·스텁, iAP2 스텁)로 컴파일한다
    AJ=$(ls "$ANDROID_HOME"/platforms/*/android.jar 2>/dev/null | head -n 1)
    F=$T/fit
    mkdir -p $F/rtstubs $F/rt $F/stubs $F/classes
    ( set -e
      J="javac --release 8 -Xlint:-options -nowarn -encoding UTF-8"
      $J -cp "$AJ" -d $F/rtstubs $(find "$HS/core/runtime/stubs" -name '*.java')
      $J -cp "$AJ:$F/rtstubs" -d $F/rt $(find "$HS/core/runtime/java" -name '*.java')
      $J -cp "$AJ" -d $F/stubs $(find "$B/hooks/stubs" -name '*.java')
      $J -cp "$AJ:$F/rt:$F/rtstubs:$F/stubs" -d $F/classes $(find "$B/hooks/src" -name '*.java') $B/tests/tools/NearFitTest.java
      java -cp "$AJ:$F/rt:$F/rtstubs:$F/stubs:$F/classes" io.github.jayparklab.nx4kor.hook.dipo.NearFitTest ) > $T/fit.out 2>&1
    check "  곧 회전 그림(KP 2.4.10)과 곧 회전 거리 $(grep -c '^ok ' $T/fit.out)개: 회전교차로 32는 오른쪽 통행·출구 각도 있을 때만(들어가기 6은 그대로), 각도 없는 진입 램프는 오른쪽 진입 모양, 지하차도 46(좌·우)·고가 44(왼쪽만)는 시설 낱말이 있고 부정·옆길 낱말이 없을 때만, CpIcons, 곧 회전 거리(near() 직접: 일반 600m, 나갈 때 650m, 고속도로 출구 1050m, 막대 60m마다), 먼 회전도 큰 그림(#89: D 밖 막대 90, 미루기는 계기판 그대로, 묵은 거리는 새 회전 그림, 목적지는 아이콘, 끄면 KP), 거리 없음·첫 미루기도 그림(#109), 종류만 바뀐 같은 회전은 처음 거리·D를 이어 감(#108), 같은 출구를 번호만 바꿔 다시 보내도(54 → 57, 620 → 620) 같은 자리로 이어 감(#108, 허용 거리 경계 포함), 회전 없음(0)에 나가는 길 각도가 오면 그 각도의 그림(157도부터 유턴 그림)이고 각도가 없으면 아이콘(#136), 출발(11·18)은 각도·통행 방향·회전교차로와 관계없이 직진 그림이고 출발 뒤 첫 안내는 그 안내의 그림, 처음 받은 출발의 거리 0은 거리 없음이고 세어 내려간 0·같은 번호에서 종류만 바뀐 0은 0 m(#150, Apple 지도의 출발 3 m), 바이트로 온 차선(#90: LaneBytes가 크기·id 하위 항목을 읽고 맞지 않으면 null, laneFrame이 번호·8차로까지·못 읽은 차선이면 메시지를 버리고 한 줄, 묶인 차선(13)은 그대로, 경로 각도의 방향이 차선 화살표에 없으면 경로 위 화살표로 앞에 둠, 경로 각도가 화살표 중에 있으면 그대로, itemsLine은 항목마다 48바이트까지)" \
      'tail -n 1 $T/fit.out | grep -qx ok && ! grep -q "^FAIL" $T/fit.out' || cat $T/fit.out
    # #146: CpTurnsFit의 회전 아이콘·차선 그림·HUD 목록·다시 보내기가 #146에서 다시 쓰기 전과 똑같은 출력을 내는지(FitSameTest).
    # 그 뒤 일부러 바꾼 출력(#150 출발의 직진 그림)은 그 부분의 값을 새로 적었다(FitSameTest.WANT의 주석)
    # 부분마다 정해 둔 입력 전체의 출력을 SHA-256으로 견준다. 계기판·로그·시계는 가짜(tests/tools/fitsame/shadow)를 android.jar·HMG-API
    # 런타임보다 앞에 두어 바꾼다(hooks/src는 위에서 진짜 런타임에 대고 컴파일한 그대로)
    mkdir -p $F/shadow $F/same
    ( set -e
      J="javac --release 8 -Xlint:-options -nowarn -encoding UTF-8"
      $J -d $F/shadow $(find "$B/tests/tools/fitsame/shadow" -name '*.java')
      $J -cp "$F/shadow:$AJ:$F/rt:$F/rtstubs:$F/stubs:$F/classes" -d $F/same $B/tests/tools/fitsame/FitSameTest.java
      java -cp "$F/shadow:$F/same:$AJ:$F/rt:$F/rtstubs:$F/stubs:$F/classes" io.github.jayparklab.nx4kor.hook.dipo.FitSameTest ) > $T/fitsame.out 2>&1
    check "  길안내 출력 지문(#146, FitSameTest): 회전 아이콘(종류 -1~60 x 통행 방향 -1~2 x 교차로 -1~2 x 각도 -400~400, 회전교차로 출구), 차선 각도의 방향(-1000~1000), 차선 하나의 색·그림(약 900만 개), 계기판까지 간 회전 1.5만 경우(HUD 목록·다음 회전 목록·0.95초·2.05초 다시 보내기), 무작위 60줄기의 다시 보내기(0.9초·2초·5분 경계, 끝, 출처 바뀜, 연결 끊김), 차선 메시지 3000개, HUD 목록의 장면 7가지(차선·회전·경로 찾기 뒤 출발, 출발 먼저, 길안내 앱이 돌아온 뒤 같은 회전·출발·회전 없음)가 다시 쓰기 전과 같은 SHA-256(출발의 직진 그림(#150)으로 바뀐 부분은 새로 적은 값)" \
      'tail -n 1 $T/fitsame.out | grep -qx ok && ! grep -q "^FAIL" $T/fitsame.out' || cat $T/fitsame.out
  else
    skip "hooks.jar 빌드·곧 회전 그림 테스트(NearFitTest)·길안내 출력 지문(FitSameTest)(ANDROID_HOME 없음): 빌드 시험은 자리만 채운 hooks.jar로 봄"
  fi
else
  skip "hooks.jar 빌드·곧 회전 그림 테스트(NearFitTest)·길안내 출력 지문(FitSameTest)(HMGAPI_SRC 없음)"
fi
area_end
