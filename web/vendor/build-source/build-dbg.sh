#!/usr/bin/env bash
# Rebuild site/static/wasm/atari800/atari800-dbg.{js,wasm}: the atari800 build used by the
# Atari 8-bit computer page (/tools/atari800-emu/). Upstream atari800 (GPL-2.0+) built as
# libatari800 with the built-in Altirra firmware, plus
#   a8dbg.patch  an instruction-boundary hook in CPU_GO (cpu.c)
#   a8dbg.c      the wrapper (includes a8wrap.c: frames, input, audio, media, save states)
#                with the debugger API
# Linked with Emscripten's Asyncify so a breakpoint can suspend a frame and resume it later.
# Needs Emscripten (brew install emscripten) and autotools. Usage: tools/wasm/atari800/build-dbg.sh
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../.." && pwd)
OUT=$REPO/site/static/wasm/atari800
COMMIT=${ATARI800_COMMIT:-8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c}
WORK=${WORK:-$(mktemp -d)}
if [ ! -d "$WORK/atari800" ]; then
  git clone -q https://github.com/atari800/atari800.git "$WORK/atari800"
fi
cd "$WORK/atari800"
git checkout -q -f "$COMMIT"
git clean -qfdx
git apply "$HERE/a8dbg.patch"
./autogen.sh >/dev/null
# ac_cv_func_setjmp=no: libatari800 must not longjmp out of a frame (see a8dbg.c).
ac_cv_func_setjmp=no CFLAGS="-O2 -DA8DBG" emconfigure ./configure --target=libatari800 --without-x --disable-netsio \
  --disable-riodevice --disable-videorecording --disable-audiorecording --disable-pngcodec --disable-zmbvcodec \
  --disable-download --disable-monitorbreak --disable-pbi_xld --disable-voicebox --enable-altirra_bios \
  --without-readline --with-mp3=no >/dev/null
emmake make -j8 CFLAGS="-O2 -DA8DBG" -C src libatari800.a >/dev/null
mkdir -p "$OUT"
OBJS=$(find src -name '*.o' ! -name '*libatari800_test*' ! -name 'guess_settings*')
emcc -O3 -I src -I . -I "$HERE" "$HERE/a8dbg.c" $OBJS -o "$OUT/atari800-dbg.js" \
  -sMODULARIZE=1 -sEXPORT_NAME=createAtari800Dbg -sALLOW_MEMORY_GROWTH=1 -sENVIRONMENT=web,node \
  -sASYNCIFY=1 -sASYNCIFY_IGNORE_INDIRECT=1 -sASYNCIFY_STACK_SIZE=65536 \
  -sEXPORTED_RUNTIME_METHODS=FS,HEAPU8,HEAP16,HEAP32,HEAPU32,UTF8ToString,stringToNewUTF8,ccall \
  -sEXPORTED_FUNCTIONS=_malloc,_free -sFILESYSTEM=1 -sEXIT_RUNTIME=0
echo "built: $(ls -l "$OUT"/atari800-dbg.* | awk '{print $5, $9}')"
