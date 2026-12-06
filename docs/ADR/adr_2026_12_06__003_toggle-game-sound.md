# Toggle sound with S

December 6, 2026

## Change

S toggles sound on the title screen, in menus and HELP, during the demo and during play. The game accepts one toggle per press, including while paused or showing a level-complete or game-over sequence. The first HELP page and the in-game control strip show the shortcut. In the browser, S and the Sound button control the same output mute.

## Implementation decisions

- The native game handles Atari keyboard scan code `$3E` in `ReadInputs`, separate from navigation and gameplay actions. `ToggleSound` resets the idle timer and flips `SoundMuted`. Sound starts on when the XEX loads and retains its setting across screens and games.
- Muting clears all four POKEY channels and drops the running effects. `SoundTick` and `PlaySfx` both check the flag. `ScoreTick` still awards points while suppressing the direct level-bonus beep. The game also saves the OS key-click flag and restores its exact value on unmute.
- The web player handles S at its audio output. The button and shortcut share the same state and stop samples already scheduled by Web Audio. Restarting the emulator on the same page preserves the chosen setting.

## Verification

The specification check passed against the assembled XEX, including the S scan code and the new HELP line. A full Atari800 run in PAL 800XL mode with AltirraOS verified that S muted an active effect, a held press toggled once, and the setting carried from the title through the menu into play. Toggling sound while paused preserved the pause. All four AUDC registers read zero while muted, and every measured audio sample was zero. After unmuting, a rotation produced nonzero samples again.

## References

[Controls](../../README.md#controls) · [Implementation guide](../../HANDOFF.md) · [Specification](../../SPEC.md) · [Native game](../../tetris.asm) · [Browser controls](../../web/app.js)
