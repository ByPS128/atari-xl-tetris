# Cap score increments and correct game and prototype comments

December 5, 2026

## Change

- `AddUnits` expects at most 99 units of ten points because the tens enter BCD as one digit. A four-line clear at level 20 gives 2,400 units over 24 frames, and `ScoreTick` passed it 100. This added the byte `$0A` to a BCD value. The sum came out right only because of NMOS 6502 decimal-mode behavior with carry clear.
- Comments in `tetris.asm` still gave a maximum of 1,800 units instead of 2,400, referred to `FLASH_LEN` where the code used `ScoreLen`, misstated the sequencer tone duration and omitted label output from the build command. Prototype comments referred to a nonexistent DLI, put the well floor on row 21 instead of 24, misstated the player row ranges and hint color, described glyph `$42` incorrectly, cited a nonexistent `charset4.inc` generator and misrepresented the purpose of the earlier prototypes.

## Implementation decisions

- `ScoreTick` splits an increment of 100 or more into two calls to `AddUnits`, first with 99 and then with the remainder. `AddUnits` preserves X, so the remainder can be computed from X. `ScoreTick` is the only caller that can exceed 99. `ScoreFlush` already passes at most 99.
- The prototypes remained frozen snapshots. Only comments changed. Rendering glyph `$42` from the ROM font confirmed it is a vertical line near the right edge. The earlier comment had called it a half block.

## Verification

- [audit_tetris.py](../../tools/audit_tetris.py) now checks that `AddUnits` receives fewer than 100 units for row bonuses at every level and completion bonuses for levels 1–20. It checks valid BCD after every frame and the exact sum. The previous code failed on a four-line clear at level 20 with 100 units. The corrected code passed. The audit detected mutations that raised the comparison to `cmp #101` or reduced the first portion to 98.
- All prototypes still assembled to byte-for-byte identical binaries after their comment edits.

## References

The affected code and notes were in [tetris.asm](../../tetris.asm) (`ScoreTick`), [audit_tetris.py](../../tools/audit_tetris.py), the [prototype assembly sources](../../design) and [charset4.inc](../../design/charset4.inc).
