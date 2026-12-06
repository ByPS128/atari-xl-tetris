# Run the Atari executable in a browser

December 6, 2026

## Change

The browser player runs the executable assembled from the game's existing 6502 source. The root `index.html` loads `tetris.xex` from the same directory and starts it in an emulated PAL Atari 800XL, with POKEY sound and the built-in AltirraOS replacement operating system.

## Implementation decisions

- Keep `tetris.asm` as the source for every version. MADS, `make.bat` and GNU Make already build the XEX in the repository root. The browser requests that file with `cache: "no-store"`. Reassembling the game and reloading the page picks up the new bytes.
- Keep the browser-specific code and emulator in `web/`. The JavaScript loader reads the XEX as a `Uint8Array`, writes it to the emulator's virtual filesystem with `FS.writeFile` and boots it in Atari800. The emulator and its WebAssembly module are served with the page, so play needs no external network requests. AltirraOS supplies the system routines and character set required by the game. The vendor directory includes the emulator sources, port changes and license notices.
- Serve the repository root over local HTTP during development. For distribution, `tools/build_web.py` assembles the game and prepares a self-contained static site in `dist/`. The packaged entry point appends the first 16 hexadecimal digits of the executable’s SHA-256 to both its boot URL and its Download XEX link. A change to the executable therefore gives the deployed game a new URL.
- The Pages workflow assembles and tests changes pushed to `main` and deploys the resulting `dist/` directory on success. It also accepts a manual run. The build downloads a pinned official Linux x86-64 MADS executable and checks its SHA-256 before use. Enabling GitHub Actions as the Pages source is a one-time repository setting.

## Verification

The seven native regression groups and four packaging tests passed. The packaging tests compared the root and distributed XEX files, checked that a changed executable received a different URL and verified recovery from failed assembly, missing site assets and publication errors.

The [three Node.js checks](../../tools/test_web_machine.mjs) passed for input timing, audio scheduling, suspend and resume, and missing or invalid XEX files.

An early Chrome prototype reached the TETRIS title, START GAME menu and level 1 using only local files and AltirraOS. The packaged player then passed [the Chromium playback test](../../tools/test_web_player.py) under the project path `/atari-xl-tetris/`. Its network requests stayed on the local server. The downloaded XEX matched the native executable byte for byte. Enter opened the menu and started play, Left moved the active piece from column 3 to column 2, and Space locked it and increased the score. The test detected nonzero POKEY audio samples, exercised mute, and restarted the emulator and returned to the title. In a mobile-sized touch context, the page recovered from a missing XEX (HTTP 404) with **Try again**. Two taps on **Fire** opened the menu and started play.

A separate rebuild in a temporary copy changed only `TxtSub` in `tetris.asm`, from `ATARI XL/XE EDITION` to `ATARI XL/XE UPDATED`. Both XEX files were 10,780 bytes long. Their SHA-256 digests were `2452cc4f3d6f0394f5a24b2c192813c1dcb83f0040ef85eb74824a8e41e0aba1` and `64b7d8dfafb2ae7716f92c40f2d65b766f4f897a7567c075ad948354f73fe925`, respectively. Reloading the same URL in the same browser tab displayed the updated subtitle inside the emulated Atari. The downloaded bytes matched the rebuilt XEX. These checks ran locally before the first public Pages deployment.

## References

[Play in a browser](../../README.md#play-in-a-browser) · [Player entry point](../../index.html) · [Browser build script](../../tools/build_web.py) · [Pages workflow](../../.github/workflows/pages.yml) · [Game source](../../tetris.asm) · [Emulator sources and notices](../../web/vendor/README.md)
