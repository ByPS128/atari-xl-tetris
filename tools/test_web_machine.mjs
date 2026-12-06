import assert from 'node:assert/strict';
import test from 'node:test';
import { startMachine } from '../web/machine.js';

function setup(t, withSound = false) {
  const heap = new Uint8Array(336 * 240 * 4 + 128);
  const frames = [];
  const sources = [];
  const scheduled = new Map();
  let nextId = 1;
  let time = 0;
  let draws = 0;
  const core = {
    HEAPU8: heap,
    FS: { mkdir() {}, writeFile() {} },
    stringToNewUTF8: () => 1,
    _free() {},
    _a8_init_args: () => 1,
    _a8dbg_options() {},
    _a8_boot: () => 1,
    _a8_input: () => 0,
    _a8_rgba: () => 128,
    _a8_width: () => 336,
    _a8_height: () => 240,
    _a8_fps: () => 50,
    _a8_audio_rate: () => 44100,
    _a8_audio_len: () => 1764,
    _a8_audio: () => 128,
    ccall() { frames.push([...heap.subarray(0, 10)]); }
  };
  const ctx = {
    createImageData: (w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }),
    putImageData() { draws++; }
  };
  const canvas = { getContext: () => ctx };
  const audio = {
    state: 'running',
    get currentTime() { return time / 1000; },
    createBuffer(channels, count, rate) {
      assert.equal(channels, 1);
      return { duration: count / rate, getChannelData: () => new Float32Array(count) };
    },
    createBufferSource() {
      const source = {
        stopped: false, disconnected: false,
        connect() {},
        start(at) { this.at = at; },
        stop() { this.stopped = true; },
        disconnect() { this.disconnected = true; }
      };
      sources.push(source);
      return source;
    }
  };

  function provide(name, value) {
    const saved = Object.getOwnPropertyDescriptor(globalThis, name);
    Object.defineProperty(globalThis, name, { value, writable: true, configurable: true });
    t.after(() => {
      if (saved) Object.defineProperty(globalThis, name, saved);
      else delete globalThis[name];
    });
  }
  provide('createAtari800Dbg', async () => core);
  provide('document', { baseURI: 'https://example.test/tetris/', documentElement: { dataset: { xex: './tetris.xex?v=test' } } });
  provide('fetch', async (url, options) => {
    assert.equal(url.href, 'https://example.test/tetris/tetris.xex?v=test');
    assert.equal(options.cache, 'no-store');
    return { ok: true, arrayBuffer: async () => Uint8Array.of(255, 255).buffer };
  });
  provide('requestAnimationFrame', callback => {
    const id = nextId++;
    scheduled.set(id, callback);
    return id;
  });
  provide('cancelAnimationFrame', id => scheduled.delete(id));

  return {
    frames, sources, scheduled, canvas, audio, core,
    get draws() { return draws; },
    async start() { return startMachine(canvas, withSound ? audio : null); },
    async step(ms = 20) {
      time += ms;
      const callbacks = [...scheduled.values()];
      scheduled.clear();
      for (const callback of callbacks) await callback(time);
    }
  };
}

test('loads the configured XEX, preserves quick taps and releases held inputs', async t => {
  const host = setup(t);
  const game = await host.start();
  assert.deepEqual([host.canvas.width, host.canvas.height], [336, 240]);
  await host.step();
  game.setInput('left', true);
  game.setInput('fire', true);
  game.setInput('fire', false);
  await host.step();
  assert.equal(host.frames.at(-1)[8], 4);
  assert.equal(host.frames.at(-1)[9], 1);
  await host.step();
  await host.step();
  assert.equal(host.frames.at(-1)[9], 0);
  assert.equal(host.frames.at(-1)[8], 4);

  for (const [action, slot, value] of [
    ['up', 8, 1], ['down', 8, 2], ['right', 8, 8],
    ['start', 5, 1], ['select', 6, 1], ['option', 7, 1],
    ['hard', 1, 0x21], ['pause', 1, 0x0a], ['escape', 1, 0x1c]
  ]) {
    game.releaseInputs();
    game.setInput(action, true);
    game.setInput(action, false);
    await host.step();
    assert.equal(host.frames.at(-1)[slot], value, action);
  }
  game.releaseInputs();
  await host.step();
  assert.deepEqual(host.frames.at(-1), Array(10).fill(0));
  game.destroy();
});

test('limits catch-up and starts a fresh clock after suspend or destroy', async t => {
  const host = setup(t, true);
  const game = await host.start();
  await host.step();
  const base = host.frames.length;
  await host.step(10_000);
  assert.equal(host.frames.length - base, 3);
  assert.equal(host.sources.length, 3);
  assert.ok(host.sources[1].at > host.sources[0].at);

  game.setInput('right', true);
  game.setSuspended(true);
  assert.equal(host.scheduled.size, 0);
  assert.ok(host.sources.every(source => source.stopped && source.disconnected));
  const draws = host.draws;
  await host.step(90_000);
  assert.equal(host.draws, draws);
  game.setInput('hard', true);
  game.setSuspended(false);
  await host.step();
  assert.equal(host.frames.length, base + 3);
  game.setMuted(true);
  await host.step();
  assert.deepEqual(host.frames.at(-1), Array(10).fill(0));
  assert.equal(host.sources.length, 3);
  game.setMuted(false);
  await host.step();
  assert.equal(host.sources.length, 4);
  game.destroy();
  assert.equal(host.scheduled.size, 0);
  assert.ok(host.sources.at(-1).stopped);
});

test('rejects a missing or invalid XEX before boot', async t => {
  const host = setup(t);
  globalThis.fetch = async () => ({ ok: false, status: 404 });
  await assert.rejects(host.start(), /404/);
  globalThis.fetch = async () => ({ ok: true, arrayBuffer: async () => Uint8Array.of(60, 33).buffer });
  await assert.rejects(host.start(), /XEX/);
  assert.equal(host.frames.length, 0);
});

