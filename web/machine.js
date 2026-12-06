// Atari800's libatari800 input template uses one byte per console switch,
// a bit mask for the joystick, and one Atari keyboard scan code at a time.
const joystick = { up: 1, down: 2, left: 4, right: 8 };
const keys = { escape: 0x1c, pause: 0x0a, hard: 0x21 };
const switches = { start: 5, select: 6, option: 7, fire: 9 };
const maxCatchUpFrames = 3;

function createInput() {
  const states = new Map(
    [...Object.keys(joystick), ...Object.keys(keys), ...Object.keys(switches)]
      .map(action => [action, { held: false, applied: false, delay: 0, edges: [] }])
  );

  function set(action, pressed) {
    const state = states.get(action);
    if (!state || state.held === pressed) return;
    state.held = pressed;
    // Keep rapid taps until the Atari has sampled them. Under sustained
    // input flooding, preserve the next transitions and the latest state.
    if (state.edges.length < 6) state.edges.push(pressed);
  }

  function sample(action) {
    const state = states.get(action);
    if (state.delay > 0) {
      state.delay--;
    } else {
      const next = state.edges.length ? state.edges.shift() : state.held;
      if (next !== state.applied) {
        state.applied = next;
        state.delay = next ? 1 : 0;
      }
    }
    return state.applied;
  }

  return {
    set,
    write(heap, base) {
      let direction = 0;
      for (const [action, bit] of Object.entries(joystick)) {
        if (sample(action)) direction |= bit;
      }
      heap[base + 8] = direction;
      for (const [action, offset] of Object.entries(switches)) {
        heap[base + offset] = Number(sample(action));
      }
      let key = 0;
      for (const [action, code] of Object.entries(keys)) {
        if (!key && sample(action)) key = code;
      }
      heap[base + 1] = key;
    },
    clear() {
      for (const state of states.values()) {
        state.applied = false;
        state.held = false;
        state.delay = 0;
        state.edges.length = 0;
      }
    }
  };
}

function createSound(context, rate) {
  const sources = new Set();
  let nextTime = 0;
  let muted = false;

  function clear() {
    for (const source of sources) {
      source.onended = null;
      source.stop();
      source.disconnect();
    }
    sources.clear();
    nextTime = 0;
  }

  function play(module) {
    if (!context || context.state !== 'running' || muted) return;
    const count = module._a8_audio_len() >>> 1; // mono, signed 16-bit PCM
    if (!count) return;
    const now = context.currentTime;
    if (nextTime > now + 0.12) return;
    if (nextTime < now) nextTime = now + 0.035;
    const samples = new Int16Array(module.HEAPU8.buffer, module._a8_audio(), count);
    const buffer = context.createBuffer(1, count, rate);
    const channel = buffer.getChannelData(0);
    for (let i = 0; i < count; i++) channel[i] = samples[i] / 32768;

    const source = context.createBufferSource();
    source.buffer = buffer;
    source.connect(context.destination);
    source.onended = () => {
      sources.delete(source);
      source.disconnect();
    };
    source.start(nextTime);
    nextTime += buffer.duration;
    sources.add(source);
  }

  return {
    clear,
    play,
    mute(value) {
      muted = value;
      if (value) clear();
    }
  };
}

async function loadGame() {
  const url = new URL(document.documentElement.dataset.xex, document.baseURI);
  const response = await fetch(url, { cache: 'no-store' });
  if (!response.ok) throw new Error('Could not load the game (' + response.status + ').');
  const bytes = new Uint8Array(await response.arrayBuffer());
  if (bytes[0] !== 0xff || bytes[1] !== 0xff) throw new Error('The game is not a valid Atari XEX file.');
  return bytes;
}

function callWithString(module, fn, value) {
  const ptr = module.stringToNewUTF8(value);
  try {
    return fn(ptr);
  } finally {
    module._free(ptr);
  }
}

export async function startMachine(canvas, audioContext) {
  const screen = canvas.getContext('2d', { alpha: false });
  if (!screen) throw new Error('The game requires a 2D canvas.');
  const wasm = new URL('./vendor/atari800-dbg.wasm', import.meta.url);
  const [module, xex] = await Promise.all([
    globalThis.createAtari800Dbg({ locateFile: () => wasm.href }),
    loadGame()
  ]);
  module.FS.mkdir('/media');
  module.FS.mkdir('/h');
  const options = ['-xl', '-xl-rev', 'altirra', '-nobasic', '-pal', '-audio16', '-dsprate', '44100'];
  if (!callWithString(module, module._a8_init_args, options.join('\n'))) {
    throw new Error('Could not initialize the PAL Atari 800XL.');
  }
  module._a8dbg_options(0, 0, 0);
  const gamePath = '/media/tetris.xex';
  module.FS.writeFile(gamePath, xex);
  if (!callWithString(module, module._a8_boot, gamePath)) {
    throw new Error('Atari800 could not start the game.');
  }

  canvas.width = module._a8_width();
  canvas.height = module._a8_height();
  const image = screen.createImageData(canvas.width, canvas.height);
  function paint() {
    const start = module._a8_rgba();
    image.data.set(module.HEAPU8.subarray(start, start + image.data.length));
    screen.putImageData(image, 0, 0);
  }

  const input = createInput();
  const inputBase = module._a8_input();
  const sound = createSound(audioContext, module._a8_audio_rate());
  const frameTime = 1000 / module._a8_fps();
  const frame = () => module.ccall('a8_frame', 'number', [], [], { async: true });
  let stopped = false;
  let suspended = false;
  let busy = false;
  let pending = 0;
  let lastTime = null;
  let debt = 0;
  let generation = 0;

  // Fast-forward the initial OS/XEX boot with neutral input, so controls
  // become available on the title screen immediately after Play.
  for (let i = 0; i < 100; i++) await frame();
  paint();

  function schedule() {
    if (!stopped && !suspended && !busy && !pending) pending = requestAnimationFrame(tick);
  }

  async function tick(time) {
    pending = 0;
    const token = generation;
    busy = true;
    try {
      if (lastTime !== null) {
        debt = Math.min(maxCatchUpFrames * frameTime, debt + Math.max(0, time - lastTime));
      }
      lastTime = time;
      let advanced = false;
      while (debt >= frameTime) {
        debt -= frameTime;
        input.write(module.HEAPU8, inputBase);
        await frame();
        if (generation !== token) return;
        sound.play(module);
        advanced = true;
      }
      if (advanced) paint();
    } catch (error) {
      destroy();
      canvas.dispatchEvent(new CustomEvent('machineerror', { detail: error }));
    } finally {
      busy = false;
      schedule();
    }
  }

  function releaseInputs() {
    input.clear();
    input.write(module.HEAPU8, inputBase);
  }

  function resetClock() {
    generation++;
    if (pending) cancelAnimationFrame(pending);
    pending = 0;
    lastTime = null;
    debt = 0;
    releaseInputs();
    sound.clear();
  }

  function destroy() {
    if (stopped) return;
    stopped = true;
    resetClock();
  }

  schedule();
  return {
    setInput(action, pressed) {
      if (!stopped && !suspended) input.set(action, Boolean(pressed));
    },
    setMuted: sound.mute,
    setSuspended(value) {
      if (stopped || suspended === value) return;
      suspended = value;
      resetClock();
      schedule();
    },
    releaseInputs,
    destroy
  };
}

