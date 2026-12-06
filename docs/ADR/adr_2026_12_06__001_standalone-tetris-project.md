# Standalone Tetris project

December 6, 2026

## Change

The Atari XL/XE game, four earlier screen designs, regression suite and project notes moved into a dedicated source tree. The game is the root assembly target. The original game's behavior is the baseline for further development.

## Implementation decisions

- Kept the game and prototype data and translated the assembly comments, test descriptions and documentation into English. Historical decision records retain references to the original repository.
- Kept the Windows build scripts, added a Windows launcher and supplied GNU Make targets for building, launching and testing. The native game requires MADS. The Python test machine and Pillow are development dependencies.
- Used the independently implemented Altirra OS character set in the test machine. Its source and redistribution notice travel with the font. The game XEX takes its font from the running Atari OS.

## Verification

Separate builds of the original and English sources with MADS 2.1.7 produced byte-identical copies of the game, its symbol table and all four prototype executables. The game's SHA-256 is `2452cc4f3d6f0394f5a24b2c192813c1dcb83f0040ef85eb74824a8e41e0aba1`.

All seven regression groups passed on Windows and Ubuntu 24.04 under WSL. The build-script suite ran seven Windows tests and eight Linux tests. On Linux, GNU Make 4.3 and native MADS 2.1.7 built the four prototypes and ran the suite with Python 3.12.3 and Pillow 10.2.0. All five XEX files matched their Windows builds byte for byte.

A separate run used the full Atari800 emulator core in PAL 800XL mode with 64 KiB of RAM, built-in AltirraOS and BASIC disabled. Joystick input opened the menu, started play and moved a piece. Space locked it and increased the score, and Esc returned to the menu. A second run selected Advanced and level 4 using the game menu and supplied the [gameplay screenshot](../images/advanced-level-4.png). Audio output was not evaluated by ear. [Atari800 core and firmware options](https://docs.libretro.com/library/atari800/)

## References

[Original source tree](https://github.com/ByPS128/atari-asm-apps/tree/21abe8077da6d96ebef959befb13f950ed2d3d46/src/tetris) · [Build and run instructions](../../README.md) · [Test font and permissions](../../tools/assets/README.md)
