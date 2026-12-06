# atari800 (WebAssembly build)

* Upstream: https://github.com/atari800/atari800 (commit 8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c)
* Licence: GNU GPL v2 or later (see LICENSE). Source for this build: upstream at the commit above
  plus the files published beside this build (see below).
* Firmware: the built-in replacement OS and BASIC by Avery Lee (Altirra), compiled into atari800 —
  "Copying and distribution of this file, with or without modification, are permitted in any medium
  without royalty provided the copyright notice and this notice are preserved."
* Build: `tools/wasm/atari800/build-dbg.sh` (Emscripten 6.0.12, `--target=libatari800 --enable-altirra_bios`,
  configured without setjmp) produces `atari800-dbg.js`/`.wasm`, used by the Atari 8-bit computer page
  (/tools/atari800-emu/). It is upstream plus `a8dbg.patch` (a debugger hook at each instruction boundary in
  `src/cpu.c`) and the wrapper `a8dbg.c`, which includes `a8wrap.c` (frames, input, audio, media, save
  states); linked with Emscripten's Asyncify so a breakpoint can stop a frame and resume it.

## Build files published with this build

Everything used to produce these binaries beyond the upstream source is published here, so the
corresponding source is complete without access to any private repository: [`a8wrap.c`](build-source/a8wrap.c),
[`a8dbg.c`](build-source/a8dbg.c), [`a8dbg.patch`](build-source/a8dbg.patch), [`build-dbg.sh`](build-source/build-dbg.sh)
(served at `/wasm/atari800/build-source/`).
