/* Thin WebAssembly wrapper around libatari800 for the /tools/atari800-emu/ page.
 * JavaScript writes the input struct, calls a8_frame() once per video frame, then reads
 * the RGBA frame buffer and the audio samples produced during that frame. */
#include <stdlib.h>
#include <string.h>
#include <emscripten.h>
#include "libatari800/libatari800.h"
#undef ULONG
#include "atari.h"
#include "colours.h"
#include "screen.h"

#define W 336
#define H 240
static input_template_t input;
static unsigned int rgba[W * H];
static emulator_state_t *state;

EMSCRIPTEN_KEEPALIVE input_template_t *a8_input(void) { return &input; }
EMSCRIPTEN_KEEPALIVE int a8_input_size(void) { return sizeof input; }
EMSCRIPTEN_KEEPALIVE int a8_width(void) { return W; }
EMSCRIPTEN_KEEPALIVE int a8_height(void) { return H; }

/* machine: 0 = 800, 1 = 800XL, 2 = 130XE, 3 = 5200. basic: 1 to enable BASIC. */
EMSCRIPTEN_KEEPALIVE int a8_init(int machine, int basic, int pal) {
  static const char *models[] = {"-atari", "-xl", "-xe", "-5200"};
  char *argv[16];
  int n = 0;
  argv[n++] = "atari800";
  argv[n++] = (char *)models[machine & 3];
  argv[n++] = basic ? "-basic" : "-nobasic";
  argv[n++] = pal ? "-pal" : "-ntsc";
  argv[n++] = "-audio16";
  argv[n++] = "-dsprate";
  argv[n++] = "44100";
  argv[n++] = "-nopatchall";
  argv[n] = NULL;
  libatari800_clear_input_array(&input);
  return libatari800_init(n, argv);
}

/* Initialise with a newline-separated atari800 command line (e.g. "-xl\n-basic\n-pal").
 * Lets the page pass extra options such as -xlxe_rom /roms/os.rom for visitor-supplied ROMs. */
EMSCRIPTEN_KEEPALIVE int a8_init_args(const char *args) {
  static char buf[2048];
  char *argv[64];
  int n = 0;
  strncpy(buf, args, sizeof buf - 1);
  argv[n++] = "atari800";
  for (char *t = strtok(buf, "\n"); t && n < 63; t = strtok(NULL, "\n")) argv[n++] = t;
  argv[n] = NULL;
  libatari800_clear_input_array(&input);
  return libatari800_init(n, argv);
}

/* Run one frame. Returns 0 normally, otherwise libatari800's error code. */
EMSCRIPTEN_KEEPALIVE int a8_frame(void) {
  libatari800_next_frame(&input);
  return libatari800_error_code;
}

EMSCRIPTEN_KEEPALIVE unsigned int *a8_rgba(void) {
  const unsigned char *s = libatari800_get_screen_ptr();
  for (int y = 0; y < H; y++) {
    const unsigned char *row = s + y * Screen_WIDTH + 24;
    unsigned int *o = rgba + y * W;
    for (int x = 0; x < W; x++) {
      int c = Colours_table[row[x]];
      /* little-endian RGBA for ImageData: 0xAABBGGRR */
      o[x] = 0xff000000u | ((c & 0xff) << 16) | (c & 0xff00) | ((c >> 16) & 0xff);
    }
  }
  return rgba;
}

EMSCRIPTEN_KEEPALIVE unsigned char *a8_audio(void) { return libatari800_get_sound_buffer(); }
EMSCRIPTEN_KEEPALIVE int a8_audio_len(void) { return libatari800_get_sound_buffer_len(); }
EMSCRIPTEN_KEEPALIVE int a8_audio_rate(void) { return libatari800_get_sound_frequency(); }
EMSCRIPTEN_KEEPALIVE int a8_audio_channels(void) { return libatari800_get_num_sound_channels(); }
EMSCRIPTEN_KEEPALIVE int a8_audio_sample_size(void) { return libatari800_get_sound_sample_size(); }
EMSCRIPTEN_KEEPALIVE float a8_fps(void) { return libatari800_get_fps(); }

/* Boot a program, cartridge, tape, or disk image previously written into the virtual FS. */
EMSCRIPTEN_KEEPALIVE int a8_boot(const char *path) { return libatari800_reboot_with_file(path); }
EMSCRIPTEN_KEEPALIVE int a8_mount(int drive, const char *path) { return libatari800_mount_disk_image(drive, path, 0); }
EMSCRIPTEN_KEEPALIVE void a8_coldstart(void) { Atari800_Coldstart(); }
EMSCRIPTEN_KEEPALIVE void a8_warmstart(void) { Atari800_Warmstart(); }
EMSCRIPTEN_KEEPALIVE unsigned char *a8_memory(void) { return libatari800_get_main_memory_ptr(); }

EMSCRIPTEN_KEEPALIVE int a8_state_size(void) { return sizeof(emulator_state_t); }
EMSCRIPTEN_KEEPALIVE emulator_state_t *a8_save_state(void) {
  if (!state) state = malloc(sizeof *state);
  libatari800_get_current_state(state);
  return state;
}
EMSCRIPTEN_KEEPALIVE emulator_state_t *a8_state_buffer(void) {
  if (!state) state = malloc(sizeof *state);
  return state;
}
EMSCRIPTEN_KEEPALIVE void a8_restore_state(void) { if (state) libatari800_restore_state(state); }
