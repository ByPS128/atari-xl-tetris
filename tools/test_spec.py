#!/usr/bin/env python3
"""Check that the specification's data tables match the assembled game.

Compare Appendices A–F, keyboard mappings (section 3), piece colors (section 8),
the title rainbow (section 9) and the score count-up beep (section 11) against
tetris.xex using addresses in tetris.lab. For the title and menu text columns,
read the PUTS calls in tetris.asm. The game screen layout (section 8) and the
acceptance scenarios are outside the scope of this test.

After building tetris.xex and tetris.lab, run python tools/test_spec.py.
"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from emu import Machine

SPEC = open(os.path.join(HERE, '..', 'SPEC.md'), encoding='utf-8').read()
ASM = open(os.path.join(HERE, '..', 'tetris.asm'), encoding='utf-8').read()
m = Machine(); m.load_labels()


def check(c, msg, detail=''):
    if not c: raise SystemExit('FAIL: ' + msg + ('\n      ' + detail if detail else ''))
    print('ok  ', msg)


def lab(name): return m.label(name)
def mem(name, i=0): return m.mem[lab(name) + i]


def diff(spec, code):
    return 'SPEC %s\n      code %s' % (ascii(spec), ascii(code))


def section(start, end=None):
    """Read from the start heading up to (but excluding) the end heading."""
    i = SPEC.index(start)
    return SPEC[i:SPEC.index(end, i)] if end else SPEC[i:]


def table_rows(text):
    """Return Markdown table rows as lists of cells, skipping headers and separators."""
    lines = text.split('\n')
    rows = []
    for i, line in enumerate(lines):
        if not line.startswith('|') or re.fullmatch(r'\|[-|: ]+\|', line):
            continue
        if i + 1 < len(lines) and re.fullmatch(r'\|[-|: ]+\|', lines[i + 1]):
            continue                                  # table header
        rows.append([c.strip() for c in line.strip('|').split('|')])
    return rows


def code_text(addr):
    """Decode a screen-code string (dta d'...') and return the address after its $FF terminator."""
    out = ''
    while m.mem[addr] != 0xFF:
        v = m.mem[addr]
        if v >= 0x40:
            raise AssertionError('unexpected screen code %02X at %04X' % (v, addr))
        out += chr(v + 32)
        addr += 1
    return out, addr + 1


# --- section 3: keyboard mappings ----------------------------------------------------
ACTION = {'Left': 'IN_LEFT', 'Right': 'IN_RIGHT', 'Rotate, up input': 'IN_UP',
          'Rotate, FIRE input': 'IN_FIRE', 'Soft drop': 'IN_DOWN', 'Hard drop': 'IN_HARD',
          'Pause': 'IN_PAUSE', 'Return to menu': 'IN_ESC',
          'Toggle sound': 'KEY_S', 'Next level, DEV only': 'KEY_N', 'Game over, DEV only': 'KEY_G'}
rows = table_rows(section('## 3. Input', '## 4.'))
check(sorted(r[0] for r in rows) == sorted(ACTION), 'section 3: the keyboard table covers every action',
      diff(sorted(r[0] for r in rows), sorted(ACTION)))
pairs = [(mem('KeyMapCode', i), mem('KeyMapBit', i)) for i in range(lab('KEYMAPLEN'))]
bad = []
for r in rows:
    spec = sorted(int(c, 16) for c in re.findall(r'\$([0-9A-F]{2})', r[3]))
    const = ACTION[r[0]]
    code = [lab(const)] if const.startswith('KEY_') else sorted(c for c, b in pairs if b == lab(const))
    if spec != code:
        bad.append((r[0], spec, code))
check(not bad, 'section 3: KBCODE values and actions match KeyMapCode/KeyMapBit, KEY_S, KEY_N and KEY_G', ascii(bad))

# --- section 8: piece colors -------------------------------------------------
rows = [r for r in table_rows(section('## 8. Game screen', '## 9.'))
        if len(r) == 3 and re.fullmatch(r'`\$[0-9A-F]{2}`', r[2])]
spec = [(r[0], int(r[2][2:4], 16)) for r in rows]
code = [(t, mem('PieceCol', i)) for i, t in enumerate('IOTSZJL')]
check(spec == code, 'section 8: colors for I,O,T,S,Z,J,L match PieceCol', diff(spec, code))

# --- section 9: title rainbow ------------------------------------------------
hexes = re.findall(r'`((?:[0-9A-F]{2},)+[0-9A-F]{2},?)`', section('## 9.', '## 10.'))
spec = [int(h, 16) for h in ''.join(hexes).split(',') if h]
code = list(m.mem[lab('Rainbow'):lab('Rainbow') + 32])
check(len(spec) == 32 and spec == code, 'section 9: all 32 title colors match Rainbow', diff(spec, code))

# --- section 11: count-up beep --------------------------------------------
beep = re.search(r'AUDF=`\$([0-9A-F]{2})`,\s*AUDC=`\$([0-9A-F]{2})`', SPEC)
spec = beep and (int(beep[1], 16), int(beep[2], 16))
code = (lab('BEEP_F'), lab('BEEP_C'))
check(spec == code, 'section 11: beep AUDF/AUDC match BEEP_F/BEEP_C', diff(spec, code))

# --- Appendix A: piece shapes --------------------------------------------------
rows = table_rows(section('## Appendix A', '## Appendix B'))
check([r[0] for r in rows] == list('IOTSZJL'), 'Appendix A: piece type order I,O,T,S,Z,J,L', ascii([r[0] for r in rows]))
bad = []
for t, r in enumerate(rows):
    for rot in range(4):
        spec = [(int(x), int(y)) for x, y in re.findall(r'\((\d+),(\d+)\)', r[1 + rot])]
        base = lab('PieceTab') + t * 16 + rot * 4
        code = [(b & 15, b >> 4) for b in m.mem[base:base + 4]]
        if spec != code:
            bad.append((r[0], rot, spec, code))
check(not bad, 'Appendix A: seven pieces in four rotations match PieceTab', ascii(bad))

# --- Appendix B: starting structures ------------------------------------------
sec = section('## Appendix B', '## Appendix C')
blocks = re.findall(r'### Pattern (\d+) \((\d+) rows?\)\s*```text\n(.*?)```', sec, re.S)
count = len([k for k in m.labels if re.fullmatch(r'PAT\d+', k)])
check([int(b[0]) for b in blocks] == list(range(1, count + 1)), 'Appendix B: patterns 1..%d in order' % count,
      ascii([b[0] for b in blocks]))
bad = []
for n, k, body in blocks:
    spec = body.split()
    a = lab('Pat' + n)
    code = [bytes(m.mem[a + 1 + 10 * i:a + 11 + 10 * i]).decode('ascii') for i in range(m.mem[a])]
    if not (spec == code and int(k) == len(spec)):
        bad.append((n, k, spec, code))
check(not bad, 'Appendix B: rows and row counts of all patterns match Pat1..Pat%d' % count, ascii(bad))
for name, found in (('FillerA', re.search(r'Filler row for levels 13–20\s*```text\n([.#]{10})\n```', sec)),
                    ('FillerB', re.search(r'FillerB = ([.#]{10})', sec))):
    code = bytes(m.mem[lab(name):lab(name) + 10]).decode('ascii')
    check(found and found[1] == code, 'Appendix B: filler row %s' % name, diff(found and found[1], code))

# --- Appendix C: speeds and targets ---------------------------------------------
rows = table_rows(section('## Appendix C', '## Appendix D'))
check([int(r[0]) for r in rows] == list(range(1, lab('MAXLEVEL') + 1)), 'Appendix C: levels 1..MAXLEVEL',
      ascii([r[0] for r in rows]))
bad = []
for r in rows:
    level = int(r[0]); speed = mem('SpeedTab', level)
    pattern = level
    while pattern >= 13:                      # FillPattern cycles through patterns 7..12 above level 12.
        pattern -= 6
    code = [str(level), str(speed), '%.2f' % (speed / 50),
            str(mem('TargetTab', level)), str(pattern), str(min((level - 1) // 12, 6))]
    if r != code:
        bad.append((r, code))
check(not bad, 'Appendix C: frames, seconds, row targets, patterns and filler counts match the game', ascii(bad))

# --- Appendix D: sound sequences ---------------------------------------------
rows = table_rows(section('## Appendix D', '## Appendix E'))
sfx = {k[4:]: v for k, v in m.labels.items() if k.startswith('SFX_')}
check(sorted(r[0] for r in rows) == sorted(sfx), 'Appendix D: all %d SFX_* effects' % len(sfx),
      diff(sorted(r[0] for r in rows), sorted(sfx)))
bad = []
for name, chan, seq in rows:
    i = sfx[name]
    p = mem('SfxLo', i) | (mem('SfxHi', i) << 8)
    triples = []
    while m.mem[p + 2]:
        triples.append('$%02X/$%02X/%d' % tuple(m.mem[p:p + 3]))
        p += 3
    code = (mem('SfxChan', i), ', '.join(triples), bytes(m.mem[p:p + 3]))
    spec = (int(chan), seq.strip('`'), bytes(3))
    if spec != code:
        bad.append((name, spec, code))
check(not bad, 'Appendix D: channels and AUDF/AUDC/length triples match SfxChan and Sd*', ascii(bad))

# --- Appendix E: HELP text ---------------------------------------------------
pages = re.split(r'### Page \d', section('## Appendix E', '## Appendix F'))[1:]
check(len(pages) == 2, 'Appendix E: two HELP pages')
for page, (name, label) in zip(pages, (('page 1', 'HelpTab'), ('page 2', 'HelpTab2'))):
    spec = [(int(r[0]), int(r[1]), r[2].strip('`')) for r in table_rows(page)]
    code, a = [], lab(label)
    while m.mem[a] != 0xFF:
        row, col = m.mem[a], m.mem[a + 1]
        text, a = code_text(a + 2)
        code.append((row, col, text))
    bad = [(s, c) for s, c in zip(spec, code) if s != c]
    check(spec == code, 'Appendix E: %s row/column/text matches %s' % (name, label),
          ascii(bad) if bad else 'row counts: SPEC %d, code %d' % (len(spec), len(code)))

# --- Appendix F: title and menu text -------------------------------------------
sec = section('## Appendix F')
labels = ['TxtW0', 'TxtW1', 'TxtW2', 'TxtW3', 'TxtH0', 'TxtH1', 'TxtH2']
spec = re.findall(r'^- `(.*)`$', sec, re.M)
code = [code_text(lab(l))[0] for l in labels]
check(spec == code, 'Appendix F: title and menu text matches TxtW0..3 and TxtH0..2', diff(spec, code))
cr = re.search(r'^`(\(C\).*)`\.$', sec, re.M)
code = code_text(lab('TxtCr'))[0]
check(cr and cr[1] == code, 'Appendix F: credit line matches TxtCr', diff(cr and cr[1], code))
puts = {}
for col, label in re.findall(r'PUTS MENU_(?:H\d|CR)\+(\d+), (Txt\w+)', ASM):
    puts.setdefault(label, set()).add(int(col))


def one(cols):
    """Return a single column or a list when text is drawn in multiple places."""
    return min(cols) if len(cols) == 1 else sorted(cols)


cols = re.search(r'starting columns (\d+), (\d+), (\d+) and (\d+)', sec)
menu_col = re.search(r'three bottom rows from column (\d+)', sec)
cr_col = re.search(r'credit at column (\d+)', sec)
spec = ([int(c) for c in cols.groups()] if cols else None, int(menu_col[1]) if menu_col else None,
        int(cr_col[1]) if cr_col else None)
code = ([one(puts[l]) for l in labels[:4]], one(set().union(*(puts[l] for l in labels[4:]))),
        one(puts['TxtCr']))
check(spec == code, 'Appendix F: title, menu and credit columns match PUTS in tetris.asm', diff(spec, code))
print('ALL OK')
