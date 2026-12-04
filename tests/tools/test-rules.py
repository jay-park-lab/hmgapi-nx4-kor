#!/usr/bin/env python3
# 테스트 규칙의 정적 검사(#124, docs/development.md "테스트"). static 영역이 돌린다:
#   python3 -I tests/tools/test-rules.py <저장소 맨 위>
# 어긴 곳마다 "R<규칙>\t<파일>:<줄>\t<내용>" 한 줄, 끝에 "exceptions <수>"(예외 표시 "# test-rule-ok: <까닭>"이 붙은 줄 수).
# 어긴 곳이 있으면 종료 코드 1. 규칙 번호는 docs/development.md "테스트" 규칙의 번호와 같다(2·4·5·6·8·9. 3과 이름 중복은 입구가 실행
# 중에 봄, x는 까닭 없는 예외 표시)
import os, re, sys

root = sys.argv[1]
runner = os.path.join(root, 'tests', 'mod-test.sh')
lib = os.path.join(root, 'tests', 'lib.sh')
moddir = os.path.join(root, 'tests', 'mod')
devdoc = os.path.join(root, 'docs', 'development.md')
out = []
exceptions = 0

def rel(p):
    return os.path.relpath(p, root)

def bad(rule, path, n, msg):
    out.append(f'R{rule}\t{rel(path)}:{n}\t{msg}')

def read(p):
    return open(p, encoding='utf-8').read().split('\n')

# 셸 줄에서 볼 부분: 주석 줄은 빼고, 예외 표시가 있으면 센 뒤 뺀다(까닭이 없으면 그것도 어김)
MARK = re.compile(r"(^|\s)# test-rule-ok:([^'\"]*)$")
_cache = {}
def code_lines(path):
    if path not in _cache:
        _cache[path] = _code_lines(path)
    return _cache[path]

def _code_lines(path):
    global exceptions
    lines, here = [], None
    for n, l in enumerate(read(path), 1):
        s = l.strip()
        # heredoc(가짜 도구 본문 등)도 셸이라 보되, 끝 낱말 줄에서 닫는다(check의 따옴표 안 heredoc은 "PY'"처럼 닫힘)
        if here is not None:
            if re.match(r'^' + re.escape(here) + r"($|'|\s|\))", s):
                here = None
            lines.append((n, l, True))
            continue
        m = re.search(r"<<-?\s*'?\"?([A-Za-z_]+)'?\"?\s*$", l)
        if m:
            here = m.group(1)
        if s.startswith('#'):
            continue
        # 예외 표시는 줄 끝의 셸 주석으로만(앞에 빈칸, 뒤에 따옴표 없음): 테스트 이름 안에 적은 글자는 표시가 아니다
        m = MARK.search(l)
        if m:
            exceptions += 1
            if not m.group(2).strip():
                bad('x', path, n, '예외 표시에 까닭이 없음')
            continue
        lines.append((n, l, False))
    return lines

# 2. 영역 목록: 입구의 AREAS, tests/mod/*.sh, docs/development.md "코드 경로와 영역" 표의 영역 칸이 같아야 한다
areas = []
for l in read(runner):
    m = re.match(r'^AREAS="([^"]*)"', l)
    if m:
        areas = m.group(1).split()
if not areas:
    bad(2, runner, 0, 'AREAS="…" 줄이 없음')
files = sorted(f[:-3] for f in os.listdir(moddir) if f.endswith('.sh')) if os.path.isdir(moddir) else []
for a in areas:
    if a not in files:
        bad(2, runner, 0, f'목록의 영역 {a}에 tests/mod/{a}.sh가 없음')
for f in files:
    if f not in areas:
        bad(2, os.path.join(moddir, f + '.sh'), 0, f'영역 목록(AREAS)에 없는 영역 파일')
doc_areas, intable = set(), False
for l in read(devdoc):
    if l.startswith('### 코드 경로와 영역'):
        intable = True
    elif intable and l.startswith('#'):
        intable = False
    elif intable and l.startswith('|') and not l.startswith('|---') and not l.startswith('| 영역'):
        m = re.match(r'^\|\s*`([a-z0-9]+)`\s*\|', l)
        if m:
            doc_areas.add(m.group(1))
for a in areas:
    if a not in doc_areas:
        bad(2, devdoc, 0, f'"코드 경로와 영역" 표에 영역 {a}이 없음')
for a in sorted(doc_areas - set(areas)):
    bad(2, devdoc, 0, f'"코드 경로와 영역" 표의 영역 {a}이 목록(AREAS)에 없음')

# 2. 영역 파일의 머리·끝: B를 정하고 tests/lib.sh를 읽은 뒤 area_begin <자기 이름>, 마지막 줄은 area_end. 둘째 줄은 --list가 읽는
# 하는 일("# tests/mod/<영역>.sh: <하는 일>(#124 영역 파일)"). tests/lib.sh가 쓰는 이름(T, AREA, oks·fails·skips, _lib_…)은 바꾸지 않는다
LIBVAR = re.compile(r'(^|[;&|(\s])(T|AREA|oks|fails|skips|_lib_\w*)=')
HEAD = ['B=$(cd "$(dirname "$0")/../.." && pwd)', '. "$B/tests/lib.sh"']
for f in files:
    p = os.path.join(moddir, f + '.sh')
    ls = read(p)
    code = [(n, l) for n, l in enumerate(ls, 1) if l.strip() and not l.lstrip().startswith('#')]
    first = [l for _, l in code[:3]]
    if first != HEAD + [f'area_begin {f}']:
        bad(2, p, code[0][0] if code else 0, f'처음 세 줄이 B 정하기·tests/lib.sh 읽기·area_begin {f}가 아님')
    if not code or code[-1][1] != 'area_end':
        bad(2, p, code[-1][0] if code else 0, '마지막 줄이 area_end가 아님')
    for n, l in code[3:-1]:
        if re.match(r'^\s*(area_begin|area_end)\b', l):
            bad(2, p, n, 'area_begin·area_end는 머리와 끝에 한 번씩만')
    if len(ls) < 2 or not re.match(r'^# tests/mod/' + re.escape(f) + r'\.sh: .+\(#124 영역 파일\)', ls[1]):
        bad(2, p, 2, f'둘째 줄이 "# tests/mod/{f}.sh: <하는 일>(#124 영역 파일)"이 아님(--list가 읽음)')
    for n, l, inhere in code_lines(p):
        if not inhere and LIBVAR.search(l):
            bad(2, p, n, 'tests/lib.sh가 쓰는 이름(T, AREA, oks·fails·skips, _lib_…)을 바꿈')

# 2. 입구와 tests/lib.sh에는 테스트를 두지 않는다(결과 함수를 부르지 않음. lib의 정의 줄은 됨)
CALL = re.compile(r'(^|[;&|({]\s*|\b(then|else|do)\s+)(check|ok|bad|skip)\s')
for p in (runner, lib):
    for n, l, _ in code_lines(p):
        if re.match(r'^\s*(check|ok|bad|skip)\(\)', l):
            continue
        if CALL.search(l):
            bad(2, p, n, '테스트(check·ok·bad·skip)를 부름: 테스트는 영역 파일에 둔다')

# 4·5·6·8. 영역 파일(과 lib)의 금지된 꼴
TMP = re.compile(r'(^|[^A-Za-z0-9_.}/$-])/tmp/')
# 명령 자리(줄 처음, ; & | ( 뒤, $( 뒤, then·else·do 뒤)
CMD = r'(^\s*|[;&|(]\s*|\$\(\s*|\b(then|else|do)\s+)'
WRITE_B = [re.compile(r'>>?\s*"?\$\{?B\}?/'),
           re.compile(CMD + r'(touch|mkdir|rm|ln|chmod)\s[^;&|]*\s"?\$\{?B\}?/'),
           re.compile(CMD + r'sed\s+-i\b[^;&|]*\s"?\$\{?B\}?/'),
           re.compile(CMD + r'(cp|mv)\s[^;&|]*\s"?\$\{?B\}?/[^\s;&|)"]*"?\s*($|[;&|)])')]
PS = [re.compile(r'\bps\s+(-[A-Za-z]*[Ae][A-Za-z]*|a?ux|ax)\b'), re.compile(CMD + r'(pkill|killall)\b')]
NET = [re.compile(CMD + r'(curl|wget)\s'), re.compile(r'\bgit\s+clone\b[^;&|]*\s(https?://|git@|ssh://)')]
BUILD = re.compile(r'\bsh\s+"?\$\{?B\}?/scripts/build\.sh\b')
for p in [lib] + [os.path.join(moddir, f + '.sh') for f in files]:
    func = []  # 지금 줄을 감싼 함수 이름(여러 줄 함수만)
    for n, l, inhere in code_lines(p):
        m = re.match(r'^(\s*)([A-Za-z_]\w*)\(\)\s*\{(.*)$', l)
        oneline = m and re.search(r'\}\s*$', m.group(3) or '')
        if m and not oneline:
            func.append((m.group(1), m.group(2)))
        elif func and re.match(r'^' + re.escape(func[-1][0]) + r'\}\s*$', l):
            func.pop()
        cur = m.group(2) if m else (func[-1][1] if func else None)
        if TMP.search(l):
            bad(4, p, n, '고정 /tmp/ 경로: 영역의 $T 안에 쓴다')
        if not inhere and any(r.search(l) for r in WRITE_B):
            bad(4, p, n, '저장소($B) 아래에 씀: 영역의 $T 안에 쓴다')
        if not inhere and any(r.search(l) for r in PS):
            bad(5, p, n, '기계 전체의 프로세스를 봄(ps -A·ps ax·pkill·killall): 띄운 것을 pid 파일로 따라간다')
        if not inhere and BUILD.search(l) and cur != 'bld':
            bad(6, p, n, 'scripts/build.sh를 bld 밖에서 부름(HMGAPI_SRC/out은 build.sh의 잠금 안에서만 씀)')
        if not inhere and any(r.search(l) for r in NET):
            bad(8, p, n, '인터넷에서 받음(curl·wget·원격 git clone): 가짜 도구나 file://로 대신한다')

# 9. 테스트 이름은 실행마다 같아야 한다(--each·나누기 전후 대조의 열쇠): 이름에 테스트 폴더($T)나 그 아래 경로를 담은 변수, $$를 넣지
# 않는다. 그런 변수는 T에서 시작해 "이름=$변수…" 대입을 따라가며 모은다(tests/lib.sh와 모든 영역 파일)
# 셸 변수 대입만 센다(문장 처음, 값 뒤가 줄 끝이나 ; & | ) }). env W=…·awk -v f=…·명령 앞 대입(W=… cmd)은 셸 변수가 아니다
ASSIGN = re.compile(r'(?:^\s*|[;&|({]\s*|\b(?:then|else|do)\s+)([A-Za-z_]\w*)="?\$\{?([A-Za-z_]\w*)[^\s;&|)]*"?(?=\s*(?:$|[;&|)}]))')
srcs = [lib] + [os.path.join(moddir, f + '.sh') for f in files]
pathvars, grew = {'T'}, True
while grew:
    grew = False
    for p in srcs:
        for n, l, inhere in code_lines(p):
            for m in ASSIGN.finditer(l):
                if not inhere and m.group(2) in pathvars and m.group(1) not in pathvars:
                    pathvars.add(m.group(1))
                    grew = True
NAME = re.compile(r'(?:^|[;&|({]\s*|\b(?:then|else|do)\s+)(?:check|ok|bad|skip)\s+"((?:[^"\\]|\\.)*)"')
NVAR = re.compile(r'(?<!\\)\$(\$|\{?([A-Za-z_]\w*))')
for p in [os.path.join(moddir, f + '.sh') for f in files]:
    for n, l, inhere in code_lines(p):
        if inhere:
            continue
        for m in NAME.finditer(l):
            for v in NVAR.finditer(m.group(1)):
                if v.group(1) == '$' or v.group(2) in pathvars:
                    bad(9, p, n, '테스트 이름에 실행마다 바뀌는 값($' + (v.group(2) or '$') + ')이 들어감: 이름은 실행마다 같아야 한다')

print('\n'.join(out + [f'exceptions {exceptions}']))
sys.exit(1 if out else 0)
