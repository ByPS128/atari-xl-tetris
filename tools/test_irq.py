#!/usr/bin/env python3
"""Interrupt HELP rendering to catch changes to main-program scratch memory.

SoundTick once shared ptr2/tmp4 with PutStr. If SFX_SELECT played while HELP
was being drawn, the game wrote text outside the screen and crashed into SELF
TEST in Altirra. A normal harness frame allows 10,000 instructions; this test
interrupts every 400 so that several VBIs occur during the draw.
Run: python test_irq.py [tetris.xex]
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from emu import Machine

xex = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'tetris.xex')
lab = xex[:-4] + '.lab'
m = Machine(xex=xex); m.load_labels(lab)
m.instr_per_frame = 400
F = 1
m.run(30 * F); m.tap(frames_down=3 * F, frames_up=3 * F, fire=True); m.run(20 * F)
for _ in range(3):
    m.tap(frames_down=3 * F, frames_up=3 * F, stick='down')
m.tap(frames_down=3 * F, frames_up=3 * F, fire=True)
m.run(30 * F)
rows = m.text_rows(0x6000, 26)
ok = 'TETRIS - HELP' in rows[1] and 'ANY KEY = NEXT PAGE' in rows[24] and 'ABANDON GAME' in rows[21]
code = bytes(m.mem[m.label('HelpScreen'):m.label('HelpScreen') + 8])
print('\n'.join(rows[:3]))
if not ok:
    raise SystemExit('FAIL: HELP text corrupted (VBI overwrote ptr2 during PutStr)')
m.tap(frames_down=3 * F, frames_up=3 * F, key=0x1C); m.run(10 * F)
if m.mem[0xD403] != m.mem[m.label('DlPtr') + 1]:
    raise SystemExit('FAIL: menu display list not restored after ESC')
print('ALL OK')
