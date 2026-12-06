# Check specification tables against the assembled game

December 5, 2026

## Change

[SPEC.md](../../SPEC.md) is a self-contained specification that can be used without reading the assembly. It therefore includes its own copies of game data. A new [test_spec.py](../../tools/test_spec.py) checks those copies against the game.

## Implementation decisions

- Keep the tables readable and maintained directly in the specification. Compare them with game data in the test.
- Read data from the assembled `tetris.xex`, using addresses in `tetris.lab`. This checks what was built. The one source-text check reads the title-screen and menu text columns from `PUTS` calls in `tetris.asm`.
- Coverage includes chapter 3 (KBCODE values and actions), chapter 8 (piece colors), chapter 9 (32 rainbow colors), chapter 11 (beep AUDF/AUDC), appendix A (shapes), B (patterns and filler rows), C (speeds, seconds, targets, pattern and filler for each level), D (channels and all sound-effect triples including the terminator), E (rows, columns and text on both HELP pages) and F (title-screen and menu text and columns).
- The game-screen layout table in chapter 8, the specification prose and the acceptance scenarios are outside this check.

## Verification

The test passed on the version at delivery. Twenty mutations each changed one table. Fifteen changed the specification, exercising every checked section at least once. Five changed the code (`SpeedTab`, `PieceCol`, `HelpTab`, a `PUTS` column and `SdMove`). The test detected all twenty.

## References

The comparison lives in [test_spec.py](../../tools/test_spec.py). [CLAUDE.md](../../CLAUDE.md) records when to run it and the [README](../../README.md) describes the test.
