import { startMachine } from "./machine.js";

const element = id => document.getElementById(id);
const monitor = element("monitor");
const screen = element("screen");
const play = element("play");
const reset = element("reset");
const sound = element("sound");
const fullscreen = element("fullscreen");
const pad = document.querySelector(".touch-controls");
const keys = new Map(Object.entries({
  ArrowLeft: "left", ArrowRight: "right", ArrowUp: "up", ArrowDown: "down",
  KeyX: "up", KeyZ: "fire", Enter: "fire", NumpadEnter: "fire", Space: "hard",
  KeyP: "pause", Escape: "escape", F2: "option", F3: "select", F4: "start"
}));
let machine;
let audio;
let muted = false;
let loading = false;
const held = new Map();

function state(name, text) {
  monitor.dataset.state = name;
  element("status").textContent = text;
}

function report(message = "") {
  const box = element("error");
  box.textContent = message;
  box.hidden = !message;
}

function showFailure(error) {
  state("error", "Stopped");
  report(error?.message || "The game could not run. Try starting it again.");
  element("start-layer").hidden = false;
  element("play-label").textContent = "Try again";
  reset.disabled = true;
  play.disabled = false;
  play.focus({ preventScroll: true });
}

function setSound(value) {
  muted = value;
  machine?.setMuted(value);
  sound.setAttribute("aria-pressed", String(value));
  sound.setAttribute("aria-label", value ? "Unmute sound" : "Mute sound");
  element("sound-label").textContent = value ? "Sound off" : "Sound on";
}

function unlockAudio() {
  const Audio = window.AudioContext || window.webkitAudioContext;
  if (!Audio) return;
  try {
    audio ??= new Audio();
    if (audio.state === "suspended") audio.resume().catch(() => setSound(true));
  } catch {
    setSound(true);
  }
}

function releaseAll() {
  held.clear();
  machine?.releaseInputs();
}

function input(id, action, pressed) {
  if (!machine || document.hidden) return;
  if (pressed) {
    if (held.has(id)) return;
    const alreadyDown = [...held.values()].includes(action);
    held.set(id, action);
    if (!alreadyDown) machine.setInput(action, true);
  } else {
    const released = held.get(id);
    held.delete(id);
    if (released && ![...held.values()].includes(released)) machine.setInput(released, false);
  }
}

async function start() {
  if (loading) return;
  loading = true;
  releaseAll();
  machine?.destroy();
  machine = undefined;
  unlockAudio();
  report();
  state("loading", "Booting");
  element("start-layer").hidden = false;
  element("play-label").textContent = "Loading…";
  play.disabled = reset.disabled = true;
  try {
    machine = await startMachine(screen, audio ?? null);
    machine.setMuted(muted);
    visibility();
    element("start-layer").hidden = true;
    reset.disabled = false;
    screen.focus({ preventScroll: true });
  } catch (error) {
    showFailure(error);
  } finally {
    loading = false;
  }
}

function visibility() {
  if (!machine) return;
  releaseAll();
  machine.setSuspended(document.hidden);
  state(document.hidden ? "suspended" : "running", document.hidden ? "Suspended" : "Running");
}

play.addEventListener("click", start);
reset.addEventListener("click", start);
screen.addEventListener("machineerror", event => {
  held.clear();
  machine = undefined;
  showFailure(event.detail);
});
function toggleSound() {
  if (muted) unlockAudio();
  setSound(!muted);
}
sound.addEventListener("click", () => {
  toggleSound();
  if (machine) screen.focus({ preventScroll: true });
});

if (!monitor.requestFullscreen) fullscreen.hidden = true;
fullscreen.addEventListener("click", async () => {
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else await monitor.requestFullscreen();
    if (machine) screen.focus({ preventScroll: true });
  } catch {
    report("Full screen is unavailable in this browser window.");
  }
});
document.addEventListener("fullscreenchange", () => {
  element("fullscreen-label").textContent = document.fullscreenElement ? "Exit full screen" : "Full screen";
});

window.addEventListener("keydown", event => {
  if (event.code === "KeyS" && !document.hidden &&
      !event.ctrlKey && !event.altKey && !event.metaKey) {
    event.preventDefault();
    if (!event.repeat) toggleSound();
    return;
  }
  const action = keys.get(event.code);
  if (!machine || !action || event.altKey || event.metaKey || event.ctrlKey) return;
  if (event.target.closest?.("button, a, input, select")) return;
  event.preventDefault();
  input(event.code, action, true);
});
window.addEventListener("keyup", event => {
  if (!held.has(event.code)) return;
  event.preventDefault();
  input(event.code, keys.get(event.code), false);
});
screen.addEventListener("pointerdown", () => screen.focus());
pad.addEventListener("pointerdown", event => {
  const control = event.target.closest("button[data-action]");
  if (!control || !machine) return;
  event.preventDefault();
  control.setPointerCapture(event.pointerId);
  input(event.pointerId, control.dataset.action, true);
});
function endTouch(event) { input(event.pointerId, undefined, false); }
pad.addEventListener("pointerup", endTouch);
pad.addEventListener("lostpointercapture", endTouch);
pad.addEventListener("pointercancel", endTouch);
pad.addEventListener("contextmenu", event => event.preventDefault());
pad.addEventListener("click", event => {
  const control = event.target.closest("button[data-action]");
  if (control && event.detail === 0 && machine) {
    machine.setInput(control.dataset.action, true);
    machine.setInput(control.dataset.action, false);
  }
});
window.addEventListener("blur", releaseAll);
document.addEventListener("visibilitychange", visibility);
window.addEventListener("pagehide", event => {
  releaseAll();
  if (event.persisted) machine?.setSuspended(true);
  else { machine?.destroy(); machine = undefined; }
});
window.addEventListener("pageshow", visibility);
