# Atari800 browser emulator

The player runs the locally bundled Atari800 7.2.1 emulator. David Firth wrote the original emulator and the Atari800 Development Team maintains it. Chris Collins built this WebAssembly version with Emscripten 6.0.12. The two runtime files are unchanged copies of his published build. Serving the player and rebuilding the game with an installed MADS both work without downloading the emulator. [Original browser build](https://geekychris.github.io/tools/atari800-emu/) · [Publisher's source record](SOURCE.md)

## License and firmware

Atari800 is distributed under the GNU General Public License, version 2 or later, without warranty. The compiled-in Altirra replacement operating systems and BASIC are by Avery Lee. The game uses the XL operating system with BASIC disabled. [GNU GPL](LICENSE) · [Altirra copyright and permission notices](ALTIRRA-NOTICES.txt) · [Emscripten runtime licenses](EMSCRIPTEN-LICENSE.txt) · [musl copyright notices](MUSL-COPYRIGHT.txt)

## Corresponding source

Download these files from the same directory as the emulator.

- [Complete Atari800 source archive](atari800-8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c.tar.gz), including firmware source under `emuos/` and credits under `DOC/CREDITS`. GitHub generated the archive for [upstream commit 8bf597e](https://github.com/atari800/atari800/tree/8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c).
- [Frame, input, video and audio wrapper](build-source/a8wrap.c), [debugger wrapper](build-source/a8dbg.c) and [CPU patch](build-source/a8dbg.patch).
- [Build script](build-source/build-dbg.sh) with the configure and Emscripten compiler arguments. To use it unchanged, place all four build files in `tools/wasm/atari800/` under a scratch directory. With Git, Autotools, GNU Make and Emscripten 6.0.12 installed, run `bash tools/wasm/atari800/build-dbg.sh` there. It fetches the pinned Atari800 revision and writes the JavaScript and WebAssembly files under `site/static/wasm/atari800/`.

## SHA-256

| File | SHA-256 |
| --- | --- |
| `atari800-dbg.js` | `93a07cbbd530c42b83944a864261befe90d2bcea008abb49c5b9f6312f42a9bb` |
| `atari800-dbg.wasm` | `651453a6e337761281164ada7539d012afc732ed8e70a3110dd9b14d1902fa1e` |
| `atari800-8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c.tar.gz` | `295a3de488daf7d0a07fcf940a6d5e3df7ea9285159dd41b3f5cffb46b1ef765` |
