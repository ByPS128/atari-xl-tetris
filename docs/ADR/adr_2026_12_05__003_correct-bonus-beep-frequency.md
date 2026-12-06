# Correct the documented bonus count-up beep frequency

December 5, 2026

## Change

The comment at `BEEP_F` in `tetris.asm`, the README, HANDOFF and SPEC gave approximately 960 Hz for the level bonus beep (AUDF `$21`, AUDC `$A8`). Its frequency on PAL is approximately 931 Hz.

## Implementation decisions

The game sets `AUDCTL` once to 0, selecting the 64 kHz clock for the channel. On PAL this is 1,773,447 / 28 ≈ 63,337 Hz. An eight-bit channel producing a pure tone runs at clock / (2 × (AUDF + 1)), or 63,337 / 68 ≈ 931 Hz (about 940 Hz on NTSC). The descriptions now give “~930 Hz on PAL.” The register values and audible result stayed the same.

## Verification

The XEX assembled after the comment edit was byte-for-byte identical to the previous `tetris.xex`.

## References

The earlier frequency estimate originated in [`853126f`](https://github.com/ByPS128/atari-asm-apps/commit/853126f981d38b2bcc49eb7580732866d485c27a).
