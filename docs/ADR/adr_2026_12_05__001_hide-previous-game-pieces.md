# Hide the previous game's active piece and NEXT at startup

December 5, 2026

## Change

After ESC during a fall or an interrupted demo, the previous game's active piece and NEXT appeared on the empty screen at the start of the next game for as long as the player held START or FIRE. Even EXPERT showed the old NEXT piece, floating without a frame.

## Implementation decisions

`SetGameScreen` enables PMG. The first `RenderGame` call comes after `WaitRelease`, so until then VBI displayed the data left in `PcRow`/`PcBuf` and `NxHpos`/`NxBuf`. `SetGameScreen` now sets `PcRow=$FF` and `NxHpos=0` before enabling PMG. VBI clears the old P2 rows and places both players off screen. Keeping the fix in `SetGameScreen` puts the reset where PMG is enabled.

## Verification

The regression in [test_piece_pm.py](../../tools/test_piece_pm.py) presses ESC during a fall, switches to EXPERT and holds START across game startup. The old code failed on all ten observed frames. The fix passed, and reverting either part made the test fail again. The other tests, the audit and `test_build.py` passed.

## References

The fix was committed to the original repository in [`d3eb139`](https://github.com/ByPS128/atari-asm-apps/commit/d3eb139f5f637182ffb5659883a20cf8901b99b2).
