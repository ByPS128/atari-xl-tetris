#!/usr/bin/env python3
"""Check pause and demo messages, help, menu navigation and score animations."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from emu import Machine

MSG = 0x6000 + 25*40


def check(c, msg):
    if not c: raise SystemExit('FAIL: ' + msg)
    print('ok  ', msg)


# The bottom row is shared with temporary game messages. Exercise all three
# settings through the menu, including the first redraw after leaving pause.
m = Machine(seed=5)
m.load_labels()
m.run(30)
m.tap(fire=True)
m.run(20)
for skill in ('EASY', 'ADVANCED', 'EXPERT'):
    if skill != 'EASY':
        m.tap(consol='option')
    m.tap(consol='start')
    m.run(10)
    caption = (' ' * 10 + 'DIFFICULTY: ' + skill).ljust(40)
    rows = m.text_rows(0x6000, 26)
    check(rows[25] == caption, f'{skill} shows the full difficulty label at row 25, column 10')
    check(rows[22][1:9] == ' ' * 8, f'{skill} clears the old difficulty label from the left panel')

    m.tap(key=0x0A)
    pause_caption = (' ' * 6 + 'PAUSED - PRESS P TO CONTINUE').ljust(40)
    check(m.mem[m.label('Paused')] == 1 and m.text_rows(MSG, 1)[0] == pause_caption,
          f'the pause message replaces the full {skill} caption')
    if skill == 'EASY':
        inv = []
        for _ in range(140):
            m.run(1)
            inv.append(bool(m.mem[MSG + 6] & 0x80))
        check(any(inv) and not all(inv), 'PAUSED alternates between inverse and normal video')
        runs = [len(list(g)) for _, g in __import__('itertools').groupby(inv)][1:-1]
        check(runs and all(r == 32 for r in runs), 'PAUSED switches every 32 frames (DEMO every 16)')
    m.set_key(0x0A)
    m.run(1)
    check(m.mem[m.label('Paused')] == 0 and m.text_rows(MSG, 1)[0] == caption,
          f'the first resumed frame restores the full {skill} caption')
    m.set_key(None)
    m.run(2)
    m.tap(key=0x1C)

# Help has two pages. A mapped input advances and ESC returns to the menu.
m = Machine(seed=5); m.load_labels()
m.run(30); m.tap(fire=True); m.run(20)
for _ in range(3): m.tap(stick='down'); m.run(2)
m.tap(fire=True); m.run(20)
rows = m.text_rows(0x6000, 26)
check('TETRIS - HELP' in rows[1] and 'NEXT PAGE' in rows[24], 'help opens on page one')
check(rows[23][1:].rstrip() == 'S                  SOUND ON / OFF', 'HELP lists the native sound shortcut')
m.tap(key=0x3E)
check(m.mem[m.label('SoundMuted')] == 1 and 'TETRIS - HELP' in m.text_rows(0x6000, 26)[1],
      'toggling sound on HELP does not change the page')
m.tap(fire=True); m.run(20)
rows = m.text_rows(0x6000, 26)
check('TETRIS - SCORING' in rows[1] and '1200 X LEVEL' in rows[7] and 'BACK TO MENU' in rows[24], 'the second help page explains scoring')
m.tap(fire=True); m.run(10)
check(m.mem[0xD403] == m.mem[m.label('DlPtr') + 1] and m.mem[0xD403] != 0x70, 'advancing from page two returns to the menu')
m.tap(fire=True); m.run(20)              # HELP remains selected
check('TETRIS - HELP' in m.text_rows(0x6000, 26)[1], 'reopening help starts on page one')
m.tap(key=0x1C); m.run(10)
check(m.mem[0xD403] != 0x70, 'ESC returns directly to the menu from page one')

# DEMO is the last menu item. FIRE starts it and input returns to START GAME.
m = Machine(seed=5); m.load_labels()
m.run(30); m.tap(fire=True); m.run(20)
sel = lambda: m.mem[m.label('MenuSel')]
check(m.text_rows(m.label('MENUSCR') + 0xC0, 1, 20)[0].strip() == 'DEMO', 'DEMO is the last menu item')
m.tap(stick='up'); m.run(2)
check(sel() == 4, 'up from START GAME wraps to DEMO')
m.tap(stick='down'); m.run(2)
check(sel() == 0, 'down from DEMO wraps to START GAME')
for _ in range(4): m.tap(stick='down'); m.run(2)
check(sel() == 4, 'four downward moves select DEMO')
m.tap(fire=True); m.run(30)
check(m.mem[m.label('Demo')] == 1 and m.mem[0xD403] == 0x70, 'FIRE starts the selected demo')
m.run(300)
check(m.mem[m.label('Demo')] == 1 and m.mem[0xD403] == 0x70, 'demo is still running after 300 frames')
m.tap(key=0x3E)
check(m.mem[m.label('SoundMuted')] == 1 and m.mem[m.label('Demo')] == 1,
      'S controls audio without interrupting the demo')
m.tap(key=0x21); m.run(10)
check(m.mem[0xD403] == m.mem[m.label('DlPtr') + 1] != 0x70 and sel() == 0, 'input ends the demo with START GAME selected')

# A line award counts up during the flash and ends at the exact total.
def score(m):
    b = m.label('Score'); return int('%02x%02x%02x' % (m.mem[b+2], m.mem[b+1], m.mem[b]))
m = Machine(seed=5); m.load_labels()
m.run(30); m.tap(fire=True); m.run(20); m.tap(consol='start'); m.run(5); m.run(10)
check(m.mem[m.label('CurType')] == 2 and m.mem[m.label('CurX')] == 3 and m.mem[m.label('CurRot')] == 0, 'seed 5 spawns a T at x=3')
B = m.label('Board')
for x in range(10):
    if x not in (3, 4, 5): m.mem[B + 23*10 + x] = 1     # leave a gap for the bottom of the T on row 23
s0 = score(m); y0 = m.mem[m.label('CurY')]
m.set_key(0x21); m.run(1); m.set_key(None)                # sample the hard drop from its first frame
check(m.mem[m.label('State')] == 2, 'the line clear starts flashing')
vals = [score(m)]
for _ in range(30):
    m.run(1); vals.append(score(m))
    if m.mem[m.label('State')] != 2: break
check(all(b >= a for a, b in zip(vals, vals[1:])), 'the score never decreases during the flash')
check(len(set(vals)) == 5, '40 points arrive in four equal steps of 10 (%d values)' % len(set(vals)))
steps = [i for i in range(1, len(vals)) if vals[i] != vals[i-1]]
check(steps == [6, 12, 18, 24], 'line awards arrive on frames 6, 12, 18 and 24 (%s)' % steps)
drop = 2 * (22 - y0)                                       # hard drop earns two points per cell and the T lands at y=22
check(vals[-1] == s0 + drop + 40 * m.mem[m.label('Level')], 'final award is the drop plus 40 times the level (%d)' % vals[-1])
check(not any(a == 0 and v == 0x21 for f, a, v in m.pokey_log), 'the line award counts up silently')

# The level bonus counts up for 48 frames with an audible tick.
def begin_level_bonus():
    m = Machine(seed=5); m.load_labels()
    m.run(30); m.tap(fire=True); m.run(20); m.tap(consol='start'); m.run(5); m.run(10)
    B = m.label('Board')
    for x in range(10):
        if x not in (3, 4, 5): m.mem[B + 23*10 + x] = 1
    m.mem[m.label('RowsInLevel')] = m.mem[m.label('RowsTarget')] - 1
    lvl = m.mem[m.label('Level')]
    m.set_key(0x21); m.run(1); m.set_key(None)
    s1 = score(m) + 40 * lvl                                   # drop score plus the line that is about to clear
    m.run(23)                                                  # end of the flash, before LevelDoneSeq
    return m, s1, lvl


m, s1, lvl = begin_level_bonus()
n0 = len(m.pokey_log)
check(m.mem[m.label('MsgId')] == 0, 'normal play remains active until the level sequence starts')
vals = []
for _ in range(60):
    m.run(1); vals.append(score(m))
check(m.mem[m.label('MsgId')] == 3, 'the LEVEL COMPLETE sequence is running')
check(vals[-1] == s1 + 1000 * lvl, 'the bonus adds 1000 times the level (%d to %d)' % (s1, vals[-1]))
done = vals.index(vals[-1])
check(all(b >= a for a, b in zip(vals, vals[1:])) and len(set(vals)) > 10 and 44 <= done <= 50,
      'the bonus accumulates and reaches its total on frame %d' % done)
bp = [f for f, a, v in m.pokey_log[n0:] if a == 1 and v == 0xA8]
check(14 <= len(bp) <= 17 and all(b - a == 3 for a, b in zip(bp, bp[1:])), 'one beep every three frames during the count (%d beeps)' % len(bp))
check(m.pokey_log[-1][1] == 1 and m.pokey_log[-1][2] == 0 or m.reg(0xD201) == 0, 'the sound stops when the count finishes')
# S is a session preference. Check POKEY writes, including effects on moved or
# dropped pieces and the count-up beep written outside the sound sequencer.
AUDC = (1, 3, 5, 7)
def audible_writes(machine, start):
    return [(channel, value) for _, channel, value in machine.pokey_log[start:]
            if channel in AUDC and value & 0x0F]


m = Machine(seed=5); m.load_labels()
muted = m.label('SoundMuted')
noclik = 0x02DB
m.run(30)
check(m.mem[muted] == 0, 'a fresh XEX starts with sound on')
m.mem[noclik] = 0x45  # Caller-supplied OS key click setting to restore exactly.
m.set_key(0x3E)
mute_states = []
for _ in range(12):
    m.run(1)
    mute_states.append(m.mem[muted])
check(mute_states == [1] * 12, 'a held S toggles only once on the title screen')
m.set_key(None); m.run(2)
check(m.mem[noclik] == 0xff, 'mute disables OS keyboard clicks')
check(not any(m.mem[0x6A40:0x6A54]), 'muting the title did not open the menu')
m.tap(fire=True); m.run(8)
# Mode 6 stores its palette index in the top two bits of each character.
menu_text = bytes((value & 63) + 32 for value in m.mem[0x6A40:0x6A54])
check(b'START GAME' in menu_text, 'FIRE still confirms the title after muting')
first = len(m.pokey_log)
m.tap(stick='down'); m.tap(consol='start'); m.run(10)
rows = m.text_rows(0x6000, 26)
check(rows[20][2:7] == 'SOUND' and rows[21][3] == 'S', 'the game displays the sound shortcut')
x = m.mem[m.label('CurX')]
m.tap(stick='left')
check(m.mem[m.label('CurX')] == x - 1, 'the piece moves while muted')
m.tap(key=0x21)
check(m.mem[muted] == 1 and not audible_writes(m, first), 'menu, new game, movement and drop stay silent')
m.tap(key=0x1C); m.tap(consol='start'); m.run(8)
check(m.mem[muted] == 1, 'mute persists when starting another game')
m.tap(key=0x3E)
check(m.mem[muted] == 0 and m.mem[noclik] == 0x45, 'S restores sound and the previous OS key click setting')
first = len(m.pokey_log)
m.tap(stick='right'); m.tap(key=0x21)
check({channel for channel, _ in audible_writes(m, first)} >= {1, 3},
      'new movement and drop effects are audible again on channels 0 and 1')

m, before_bonus, level = begin_level_bonus()
m.run(8)
check(all(m.reg(0xD200 + channel) & 15 for channel in (5, 7)), 'both fanfare voices are playing')
m.set_key(0x3E); m.run(1)
check(all(m.reg(0xD200 + channel) == 0 for channel in AUDC), 'S silences all four channels immediately')
first = len(m.pokey_log)
partial_score = score(m)
m.run(16); m.set_key(None); m.run(2)
check(not audible_writes(m, first) and score(m) > partial_score,
      'the direct count-up beep and both fanfare voices stay silent while the bonus advances')
first = len(m.pokey_log)
m.tap(key=0x3E); m.run(30)
audible = audible_writes(m, first)
check((1, m.label('BEEP_C')) in audible and all(channel == 1 for channel, _ in audible),
      'unmuting allows new bonus beeps without replaying the interrupted fanfare')
check(score(m) == before_bonus + 1000 * level, 'muting and unmuting preserves the exact level bonus')
print('ALL OK')
