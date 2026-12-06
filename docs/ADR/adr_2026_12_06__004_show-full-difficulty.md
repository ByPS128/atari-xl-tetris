# Show the full difficulty below the well

December 6, 2026

## Change

During normal play the bottom line reads `DIFFICULTY: EASY`, `DIFFICULTY: ADVANCED` or `DIFFICULTY: EXPERT`. The control hints keep the green strip on the left. The previous location had room only for the abbreviation `ADV.`.

## Implementation decisions

- Use the existing message row directly below the well. In zero-based screen coordinates the label starts at row 25, column 10 and the skill name starts at column 22. `DrawMessage` uses `TxtDifficulty` and the menu's `SkillName` lookup, so both screens spell out the same names.
- Preserve the existing message priority and blink timing. Pause, demo, level-complete and game-over messages use the entire row when active. Returning to normal play redraws the difficulty through the same message cache.

## Verification

The screen regression checks all three difficulty names, the empty space previously occupied by the name on the left, the pause message, and the full caption on the first frame after resuming. A [336 × 240 capture from Atari800](../images/advanced-level-4.png) shows `DIFFICULTY: ADVANCED` below the well at level 4 with the left control strip clear below SOUND / S.

## References

[Game screen implementation](../../tetris.asm) · [Screen regression](../../tools/test_ui.py) · [Game screen specification](../../SPEC.md#8-game-screen) · [Player guide](../../README.md#how-to-play)
