# Add DEMO as the fifth menu item

December 5, 2026

## Change

DEMO is the final menu entry. Pressing FIRE on it starts the demo at the selected level and difficulty, just as 750 idle frames do.

## Implementation decisions

- The selection takes the same path as the idle timeout. `MenuScreen` returns A=1 and `MainLoop` calls `RunGame` with `Demo=1`. Confirming DEMO also plays `SFX_SELECT`, as it does for START GAME and HELP.
- START launches a game from any item, including DEMO. Up and down wrap across all five items. Returning from a demo selects START GAME, as after a normal game. `RunGame` first waits for input release, so the press that confirmed DEMO cannot immediately end it.
- `MENU_IT4` occupies menu memory at `$6AC0`. Adding a blank line and a mode 6 line extended `MenuDL` by 16 scanlines to 200 scanlines. The title screen shares this display list, moving its hints 16 scanlines lower.

## Verification

- [test_ui.py](../../tools/test_ui.py) checked that DEMO is last, up from START GAME selects DEMO, down from DEMO returns to START GAME, FIRE starts the demo, the demo is still running after 300 frames, and Space exits with START GAME selected. The test failed on the earlier game.
- Inspected the menu and title screen captures from the harness. All tests passed through `run_tests.py`. Visual verification in Altirra was left to the player.

## References

See [tetris.asm](../../tetris.asm) (`MenuScreen`, `DrawMenuItems` and `MenuDL`), [test_ui.py](../../tools/test_ui.py) and [SPEC.md](../../SPEC.md) chapters 2, 9 and 10 and scenarios A01 and A28.
