/* Debugger build of the libatari800 wrapper used by the Atari 8-bit computer page (/tools/atari800-emu/).
 *
 * Everything in a8wrap.c, plus a 6502 debugger: breakpoints, single step, step over/out, run to
 * an address, break on BRK and on CPU-jamming opcodes, registers, side-effect-free memory reads,
 * memory writes, and the write-side ANTIC/GTIA/POKEY/PIA registers.
 *
 * How breaking works: a8dbg.patch adds a check at every instruction boundary in CPU_GO
 * (cpu.c). When A8DBG_should_break() says so, A8DBG_break() calls a8dbg_wait(), an async
 * JavaScript import. The build uses Emscripten's Asyncify, so the call unwinds the whole stack
 * (a8_frame -> libatari800_next_frame -> ANTIC_Frame -> CPU_GO) back to JavaScript; the page
 * inspects and edits the machine, and resolving the promise resumes the frame exactly where it
 * stopped. This build is configured without setjmp (libatari800 would otherwise longjmp out of
 * the frame on BRK or a CPU jam, which cannot be combined with Asyncify).
 */
#include "a8wrap.c"
#include "cpu.h"
#include "memory.h"
#include "antic.h"
#include "gtia.h"
#include "pokey.h"
#include "pia.h"

/* Why the machine stopped (returned to JavaScript as the break reason). */
enum { R_NONE = 0, R_STEP = 1, R_BREAKPOINT = 2, R_TEMP = 3, R_STEP_OUT = 4, R_BRK = 5, R_JAM = 6, R_PAUSE = 7 };

int A8DBG_armed = 1;
static unsigned char bp[65536];   /* 1 = user breakpoint */
static int nbp = 0;
static int step_mode = 0;         /* 1 = stop at the next instruction (R_STEP), 2 = pause (R_PAUSE) */
static int temp_addr = -1;        /* step over / run to cursor */
static int temp_min_s = -1;       /* ... only when S >= this (so recursion does not stop early) */
static int out_s = -1;            /* step out: stop once S rises above this */
static int on_brk = 1, on_jam = 1, enabled = 1;
static int reason = R_NONE;
static unsigned long breaks = 0;

EM_ASYNC_JS(void, a8dbg_wait, (int why), {
  await Module.onDebugBreak(why);
});

static void rearm(void) {
  A8DBG_armed = enabled && (nbp > 0 || step_mode || temp_addr >= 0 || out_s >= 0 || on_brk || on_jam);
}

static int is_jam(unsigned char op) {
  /* The NMOS 6502 opcodes that halt the CPU (KIL/JAM): x2 for x = 0..7, 9, B, D. $F2 is left
   * out: atari800 uses it as its escape code for the OS patches (disk, H:, binary loader). */
  return (op & 0x0f) == 0x02 && op != 0x82 && op != 0xa2 && op != 0xc2 && op != 0xe2 && op != 0xf2;
}

int A8DBG_should_break(UWORD pc, UBYTE s) {
  unsigned char op;
  if (step_mode) { reason = step_mode == 2 ? R_PAUSE : R_STEP; return 1; }
  if (bp[pc]) { reason = R_BREAKPOINT; return 1; }
  if (temp_addr == pc && (temp_min_s < 0 || s >= temp_min_s)) { reason = R_TEMP; return 1; }
  if (out_s >= 0 && s > out_s) { reason = R_STEP_OUT; return 1; }
  op = MEMORY_mem[pc];
  if (on_brk && op == 0x00) { reason = R_BRK; return 1; }
  if (on_jam && is_jam(op)) { reason = R_JAM; return 1; }
  return 0;
}

void A8DBG_break(void) {
  int why = reason;
  step_mode = 0; temp_addr = -1; temp_min_s = -1; out_s = -1;
  rearm();
  breaks++;
  a8dbg_wait(why);
  /* Resumed: the page may have set a new step mode or breakpoints. */
  reason = R_NONE;
  rearm();
}

/* ---- control (call before resuming, or while running) ---- */
EMSCRIPTEN_KEEPALIVE void a8dbg_set_breakpoint(int addr, int on) {
  addr &= 0xffff;
  if (on && !bp[addr]) { bp[addr] = 1; nbp++; }
  else if (!on && bp[addr]) { bp[addr] = 0; nbp--; }
  rearm();
}
EMSCRIPTEN_KEEPALIVE void a8dbg_clear_breakpoints(void) { memset(bp, 0, sizeof bp); nbp = 0; rearm(); }
EMSCRIPTEN_KEEPALIVE void a8dbg_step(void) { step_mode = 1; rearm(); }
EMSCRIPTEN_KEEPALIVE void a8dbg_pause(void) { step_mode = 2; rearm(); }
/* Stop at addr (run to cursor; min_s < 0) or when returning to addr with S >= min_s (step over). */
EMSCRIPTEN_KEEPALIVE void a8dbg_run_to(int addr, int min_s) { temp_addr = addr & 0xffff; temp_min_s = min_s; rearm(); }
EMSCRIPTEN_KEEPALIVE void a8dbg_step_out(int s) { out_s = s & 0xff; rearm(); }
EMSCRIPTEN_KEEPALIVE void a8dbg_cancel(void) { step_mode = 0; temp_addr = -1; temp_min_s = -1; out_s = -1; rearm(); }
EMSCRIPTEN_KEEPALIVE void a8dbg_options(int brk, int jam, int on) { on_brk = brk; on_jam = jam; enabled = on; rearm(); }
EMSCRIPTEN_KEEPALIVE unsigned long a8dbg_break_count(void) { return breaks; }

/* ---- registers: PC A X Y S P, then the beam position (scan line, colour clock) ---- */
static int regs[8];
EMSCRIPTEN_KEEPALIVE int *a8dbg_regs(void) {
  regs[0] = CPU_regPC; regs[1] = CPU_regA; regs[2] = CPU_regX; regs[3] = CPU_regY;
  regs[4] = CPU_regS; regs[5] = CPU_regP; regs[6] = ANTIC_ypos; regs[7] = ANTIC_xpos;
  return regs;
}
/* which: 0 PC, 1 A, 2 X, 3 Y, 4 S, 5 P. Takes effect when the CPU resumes. */
EMSCRIPTEN_KEEPALIVE void a8dbg_set_reg(int which, int v) {
  switch (which) {
  case 0: CPU_regPC = v & 0xffff; break;
  case 1: CPU_regA = v & 0xff; break;
  case 2: CPU_regX = v & 0xff; break;
  case 3: CPU_regY = v & 0xff; break;
  case 4: CPU_regS = v & 0xff; break;
  case 5: CPU_regP = (v & 0xff) | 0x30; break;
  }
}

/* ---- memory as the CPU sees it, without read side effects ---- */
EMSCRIPTEN_KEEPALIVE void a8dbg_peek(int addr, int len, unsigned char *out) {
  for (int i = 0; i < len; i++) {
    UWORD a = (UWORD)(addr + i);
    out[i] = MEMORY_SafeGetByte(a);
  }
}
/* Write a byte as the CPU would (RAM, or a hardware register); ROM is left alone. */
EMSCRIPTEN_KEEPALIVE void a8dbg_poke(int addr, int v) {
  UWORD a = (UWORD)addr;
  MEMORY_PutByte(a, (UBYTE)v);
}

/* ---- the chips' write-side registers (what the program last stored) ----
 * Order (keep in step with the HW list in atari8-ide.js):
 * ANTIC: DMACTL CHACTL DLISTL DLISTH HSCROL VSCROL PMBASE CHBASE NMIEN NMIST
 * GTIA:  HPOSP0-3 HPOSM0-3 SIZEP0-3 SIZEM GRAFP0-3 GRAFM COLPM0-3 COLPF0-3 COLBK PRIOR VDELAY GRACTL
 * POKEY: AUDF1 AUDC1 AUDF2 AUDC2 AUDF3 AUDC3 AUDF4 AUDC4 AUDCTL IRQEN IRQST SKCTL SKSTAT
 * PIA:   PORTA PORTB PACTL PBCTL */
static unsigned char hw[64];
EMSCRIPTEN_KEEPALIVE unsigned char *a8dbg_hw(void) {
  int n = 0;
  hw[n++] = ANTIC_DMACTL; hw[n++] = ANTIC_CHACTL; hw[n++] = ANTIC_dlist & 0xff; hw[n++] = ANTIC_dlist >> 8;
  hw[n++] = ANTIC_HSCROL; hw[n++] = ANTIC_VSCROL; hw[n++] = ANTIC_PMBASE; hw[n++] = ANTIC_CHBASE;
  hw[n++] = ANTIC_NMIEN; hw[n++] = ANTIC_NMIST;
  hw[n++] = GTIA_HPOSP0; hw[n++] = GTIA_HPOSP1; hw[n++] = GTIA_HPOSP2; hw[n++] = GTIA_HPOSP3;
  hw[n++] = GTIA_HPOSM0; hw[n++] = GTIA_HPOSM1; hw[n++] = GTIA_HPOSM2; hw[n++] = GTIA_HPOSM3;
  hw[n++] = GTIA_SIZEP0; hw[n++] = GTIA_SIZEP1; hw[n++] = GTIA_SIZEP2; hw[n++] = GTIA_SIZEP3; hw[n++] = GTIA_SIZEM;
  hw[n++] = GTIA_GRAFP0; hw[n++] = GTIA_GRAFP1; hw[n++] = GTIA_GRAFP2; hw[n++] = GTIA_GRAFP3; hw[n++] = GTIA_GRAFM;
  hw[n++] = GTIA_COLPM0; hw[n++] = GTIA_COLPM1; hw[n++] = GTIA_COLPM2; hw[n++] = GTIA_COLPM3;
  hw[n++] = GTIA_COLPF0; hw[n++] = GTIA_COLPF1; hw[n++] = GTIA_COLPF2; hw[n++] = GTIA_COLPF3; hw[n++] = GTIA_COLBK;
  hw[n++] = GTIA_PRIOR; hw[n++] = GTIA_VDELAY; hw[n++] = GTIA_GRACTL;
  for (int c = 0; c < 4; c++) { hw[n++] = POKEY_AUDF[c]; hw[n++] = POKEY_AUDC[c]; }
  hw[n++] = POKEY_AUDCTL[0]; hw[n++] = POKEY_IRQEN; hw[n++] = POKEY_IRQST; hw[n++] = POKEY_SKCTL; hw[n++] = POKEY_SKSTAT;
  hw[n++] = PIA_PORTA; hw[n++] = PIA_PORTB; hw[n++] = PIA_PACTL; hw[n++] = PIA_PBCTL;
  return hw;
}
EMSCRIPTEN_KEEPALIVE int a8dbg_hw_count(void) { return 57; }
