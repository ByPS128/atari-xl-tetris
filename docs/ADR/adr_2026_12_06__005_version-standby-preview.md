# Refresh the standby preview when its image changes

December 6, 2026

## Change

The standby screen uses the current game screenshot, including the SOUND / S control hint and DIFFICULTY: ADVANCED below the well.

## Implementation decisions

The published HTML includes the first 16 hexadecimal digits of the packaged PNG's SHA-256 digest in its image URL. Browsers can reuse an unchanged screenshot and fetch its replacement when the image changes independently of the executable.

## Verification

The packaging test builds the same executable with two different preview images and checks that only the preview URL changes.

## References

[Issue 12](https://github.com/ByPS128/atari-xl-tetris/issues/12) · [Web build](../../tools/build_web.py) · [Packaging tests](../../tools/test_web_build.py)
