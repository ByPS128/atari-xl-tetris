"""Exercise the published player and its actual XEX in headless Chromium.

Run tools/build_web.py first. Set CHROME_EXECUTABLE to test an installed
Chromium browser instead of the one provided by Playwright.
"""
import functools
import hashlib
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import threading
from urllib.parse import urlparse

from playwright.sync_api import sync_playwright


ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "dist"


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass


# Observe the real emulator through its shipped debugger API. The player
# exposes no globals for the test and receives only ordinary keyboard input.
OBSERVE = """() => {
    const original = window.createAtari800Dbg;
    window.createAtari800Dbg = async options => {
        const core = await original(options);
        window.readAtari = (address, count) => {
            const p = core._malloc(count);
            try {
                core._a8dbg_peek(address, count, p);
                return Array.from(core.HEAPU8.subarray(p, p + count));
            } finally { core._free(p); }
        };
        return core;
    };
    window.audioBuffers = 0;
    window.soundingBuffers = 0;
    window.activeSources = new Set();
    const stop = AudioBufferSourceNode.prototype.stop;
    AudioBufferSourceNode.prototype.stop = function (...args) {
        window.activeSources.delete(this);
        return stop.apply(this, args);
    };
    const start = AudioBufferSourceNode.prototype.start;
    AudioBufferSourceNode.prototype.start = function (...args) {
        window.audioBuffers++;
        window.activeSources.add(this);
        this.addEventListener('ended', () => window.activeSources.delete(this), { once: true });
        if (this.buffer?.getChannelData(0).some(sample => Math.abs(sample) > 0.001)) {
            window.soundingBuffers++;
        }
        return start.apply(this, args);
    };
}"""


def screen_text(page, address, text):
    page.wait_for_function(
        """([address, text]) => window.readAtari &&
           window.readAtari(address, text.length)
             .map(b => String.fromCharCode((b & 63) + 32)).join('') === text""",
        arg=[address, text], timeout=20_000)


def tap(page, key):
    # The Atari samples the input once per PAL frame.
    page.keyboard.down(key)
    page.wait_for_timeout(100)
    page.keyboard.up(key)
    page.wait_for_timeout(100)


def run(browser, url):
    symbols = {}
    for line in (ROOT / "tetris.lab").read_text().splitlines():
        fields = line.split()
        if len(fields) == 3:
            try:
                symbols[fields[2]] = int(fields[1], 16)
            except ValueError:
                continue

    image = (ROOT / "tetris.xex").read_bytes()
    version = hashlib.sha256(image).hexdigest()[:16]
    page = browser.new_page(viewport={"width": 1280, "height": 900})
    errors = []
    requests = []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    page.on("request", lambda req: requests.append(req.url))
    page.goto(url)
    brand = page.get_by_role("banner").get_by_role("link", name="ByPS", exact=True)
    assert brand.get_attribute("href") == "https://byps128.github.io/"
    assert page.locator("html").get_attribute("data-xex") == "./tetris.xex?v=" + version
    page.evaluate(OBSERVE)
    with page.expect_response(lambda r: urlparse(r.url).path.endswith("/tetris.xex")) as response:
        page.get_by_role("button", name="Play game").click()
    assert response.value.body() == image
    screen_text(page, 0x6A00 + 7, "TETRIS")
    tap(page, "Enter")
    screen_text(page, 0x6A40 + 3, "START GAME")
    tap(page, "Enter")
    screen_text(page, 0x6000 + 9 * 40 + 30, "LEVEL")
    page.wait_for_function("a => readAtari(a, 1)[0] === 3", arg=symbols["CURX"])
    tap(page, "ArrowLeft")
    page.wait_for_function("a => readAtari(a, 1)[0] === 2", arg=symbols["CURX"])
    tap(page, "Space")
    page.wait_for_function("a => readAtari(a, 3).some(Boolean)", arg=symbols["SCORE"])
    page.wait_for_function("() => window.soundingBuffers > 0")
    # Two keydowns before keyup represent a held S. It toggles once and clears
    # already scheduled audio. A real move still runs while output is muted.
    page.keyboard.down("s")
    page.keyboard.down("s")
    page.keyboard.up("s")
    unmute = page.get_by_role("button", name="Unmute sound")
    assert unmute.get_attribute("aria-pressed") == "true"
    buffers = page.evaluate("window.audioBuffers")
    assert page.evaluate("window.activeSources.size") == 0
    x = page.evaluate("a => readAtari(a, 1)[0]", symbols["CURX"])
    tap(page, "ArrowRight")
    page.wait_for_function("([a, x]) => readAtari(a, 1)[0] === x + 1", arg=[symbols["CURX"], x])
    assert page.evaluate("window.audioBuffers") == buffers

    # Restore sound with the button, then test the reverse button/key path.
    unmute.click()
    mute = page.get_by_role("button", name="Mute sound")
    assert mute.get_attribute("aria-pressed") == "false"
    sounded = page.evaluate("window.soundingBuffers")
    tap(page, "ArrowLeft")
    page.wait_for_function("n => window.soundingBuffers > n", arg=sounded)
    mute.click()
    assert unmute.get_attribute("aria-pressed") == "true"
    tap(page, "s")
    assert mute.get_attribute("aria-pressed") == "false"

    # A restart must request the cartridge again, even in the same open tab.
    with page.expect_response(lambda r: urlparse(r.url).path.endswith("/tetris.xex")):
        page.get_by_role("button", name="Restart").click()
    screen_text(page, 0x6A00 + 7, "TETRIS")
    assert not errors, errors
    assert all(urlparse(u).hostname == "127.0.0.1" for u in requests if u.startswith("http")), requests
    page.close()


def run_touch_and_retry(browser, url):
    with browser.new_context(viewport={"width": 393, "height": 852},
                             is_mobile=True, has_touch=True) as context:
        page = context.new_page()
        page.goto(url)
        page.evaluate(OBSERVE)
        xex = "**/tetris.xex*"
        page.route(xex, lambda route: route.fulfill(status=404, body="Missing"))
        page.get_by_role("button", name="Play game").tap()
        retry = page.get_by_role("button", name="Try again")
        retry.wait_for()
        assert page.get_by_role("alert").inner_text()
        page.unroute(xex)
        retry.tap()
        screen_text(page, 0x6A00 + 7, "TETRIS")
        fire = page.get_by_role("button", name="Fire", exact=True)
        fire.tap()
        screen_text(page, 0x6A40 + 3, "START GAME")
        page.wait_for_timeout(150)
        fire.tap()
        screen_text(page, 0x6000 + 9 * 40 + 30, "LEVEL")
        assert page.get_by_role("alert").is_hidden()


def main():
    # Mount at a project path, the same URL shape used by GitHub Pages.
    prefix = "/atari-xl-tetris/"
    class ProjectHandler(QuietHandler):
        def do_GET(self):
            if not self.path.startswith(prefix):
                self.send_error(404)
                return
            self.path = "/" + self.path[len(prefix):]
            super().do_GET()

    handler = functools.partial(ProjectHandler, directory=SITE)
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with sync_playwright() as pw:
                browser = pw.chromium.launch(executable_path=os.environ.get("CHROME_EXECUTABLE"))
                try:
                    url = f"http://127.0.0.1:{server.server_port}{prefix}"
                    run(browser, url)
                    run_touch_and_retry(browser, url)
                finally:
                    browser.close()
        finally:
            server.shutdown()
            thread.join()
    print("ALL OK: deployed XEX, title, menu, movement, scoring, audio, restart, touch and retry")


if __name__ == "__main__":
    main()
