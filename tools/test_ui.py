#!/usr/bin/env python3
"""Check pause and demo messages, help, menu navigation and score animations."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from emu import Machine

MSG = 0x6000 + 25*40


def check(c, msg):
    if not c: raise SystemExit('FAIL: ' + msg)
    print('ok  ', msg)


m = Machine(seed=5); m.load_labels()
m.run(30); m.tap(fire=True); m.run(20); m.tap(consol='start'); m.run(5); m.run(10)
m.tap(key=0x0A); m.run(2)                       # P toggles pause
check(m.mem[m.label('Paused')] == 1, 'game is paused')
inv = []
for _ in range(140):
    m.run(1)
    inv.append(bool(m.mem[MSG + 6] & 0x80))
check(any(inv) and not all(inv), 'PAUSED alternates between inverse and normal video')
runs = [len(list(g)) for _, g in __import__('itertools').groupby(inv)][1:-1]
check(runs and all(r == 32 for r in runs), 'PAUSED switches every 32 frames (DEMO every 16)')
m.tap(key=0x0A); m.run(2)
check(m.mem[m.label('Paused')] == 0 and m.mem[MSG + 6] == 0, 'resuming clears the message')

# Help has two pages. A mapped input advances and ESC returns to the menu.
m = Machine(seed=5); m.load_labels()
m.run(30); m.tap(fire=True); m.run(20)
for _ in range(3): m.tap(stick='down'); m.run(2)
m.tap(fire=True); m.run(20)
rows = m.text_rows(0x6000, 26)
check('TETRIS - HELP' in rows[1] and 'NEXT PAGE' in rows[24], 'help opens on page one')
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
n0 = len(m.pokey_log)
check(m.mem[m.label('MsgId')] == 0, 'the message stays blank until the sequence starts')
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
print('ALL OK')
