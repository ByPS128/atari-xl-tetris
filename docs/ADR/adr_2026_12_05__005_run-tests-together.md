# Run the tests together and repair two weak spots in the suite

December 5, 2026

## Change

- Running the suite took seven separate commands. Each script stopped at its first error, and nothing checked the age of the assembled game.
- `test_build.py` relied on `cmd` finding a stub `mads.cmd` in the current directory. With `NoDefaultCurrentDirectoryInExePath` set, for example by Claude Code, the stub was invisible and the test reported nine errors.
- The check that the new piece after a hard drop matched the previous NEXT always passed when the piece happened to be outside the falling state. It could succeed without checking a new piece.

## Implementation decisions

- The new [run_tests.py](../../tools/run_tests.py) runs the tests, audit and `test_build.py` concurrently as separate processes and prints a summary. Each must return code 0 and print its success marker. Empty output is an error. Consistent with the repository's build convention, the runner consumes existing outputs. It refuses to run if `tetris.xex` or `tetris.lab` is older than `tetris.asm`.
- `test_build.py` prepends the stub directory to `PATH` so `cmd` can find it regardless of current-directory lookup.
- `test_piece_pm.py` now requires a falling piece (`State == 1`) whose type matches the previous NEXT piece.
- Cycle accounting in the harness, including detecting frame overruns, was outside this change. At the time Snake also used the shared `emu.py`.

## Verification

- All seven entries passed at delivery. `run_tests.py` rejected a stale XEX and detected a broken spawn that did not take its type from NEXT. Both `test_piece_pm.py` and `test_ui.py` failed for that mutation. The success-marker checks also rejected empty output, audit findings and a `FAILED` unittest result.
- `test_build.py` passed with and without `NoDefaultCurrentDirectoryInExePath`.
- The tightened `test_piece_pm.py` assertion caught a mutation that removed the use of NEXT in `StSpawn`.

## References

The changes are in [run_tests.py](../../tools/run_tests.py), [test_build.py](../../tools/test_build.py) and [test_piece_pm.py](../../tools/test_piece_pm.py). [CLAUDE.md](../../CLAUDE.md) records when to run the suite, and the [README](../../README.md) describes it.
