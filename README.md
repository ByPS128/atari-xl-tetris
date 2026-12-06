# Atari XL Tetris

A falling-block game written in 6502 assembly for the Atari XL/XE. Inspired by *Tetris Pro* (Logic Systems, Amiga, 1993), it gives each level a line target. The two higher difficulty settings start you with a brick structure to clear. The game runs in PAL at 50 Hz and uses all four POKEY channels for sound.

![Atari 800XL in PAL mode at level 4, with starting bricks, a falling piece, NEXT and DIFFICULTY: ADVANCED below the well](docs/images/advanced-level-4.png)

## Play in a browser

**[Play Atari XL Tetris on GitHub Pages](https://byps128.github.io/atari-xl-tetris/)** (available after the first deployment).

The browser player runs the same `tetris.xex` as a real Atari. It emulates a PAL 800XL with POKEY sound and includes AltirraOS, so you can play without supplying an Atari ROM.

Click **Play game**. At the TETRIS title, press **Enter** to open the menu, then **Enter** again on **START GAME**. On a touch screen, tap **Fire** for both steps. Use the arrow keys to move, rotate or soft drop, **Space** for a hard drop, **P** to pause and **Esc** to return to the menu. Press **S** or click the **Sound** button to mute or restore audio. The button shows **Sound on** or **Sound off** and keeps your choice when you click **Restart**. **Download XEX** saves the same executable for use on an Atari or in a desktop emulator.

### Run locally

From the repository root, assemble the game and start a local web server. This requires Python 3 and [MADS](#build-from-source). If you have already built `tetris.xex`, run just the second command.

```sh
mads tetris.asm -o:tetris.xex -t:tetris.lab
python -m http.server 8000 --bind 127.0.0.1
```

Open [the local player](http://127.0.0.1:8000/). Leave the terminal running while you play and press Ctrl+C in it to stop the server. On systems where Python 3 is named `python3`, use that command in place of `python`.

After changing `tetris.asm`, assemble it again and reload the page to play the new build.

### Publish with GitHub Pages

**A push to `main` updates the playable site.** When you first publish the repository on GitHub, enable Actions and select **Settings → Pages → Build and deployment → Source → GitHub Actions**. If the first push has already happened, open **Actions → Build and publish Atari XL Tetris → Run workflow** and select `main`. [GitHub Pages publishing settings](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)

After that, edit `tetris.asm`, commit and push to `main`. GitHub Actions checks the pinned Linux MADS executable against its SHA-256 checksum, rebuilds the game, and runs the native, packaging and Chromium tests. When they pass, it deploys `dist/`. Commit just your source changes. The workflow supplies the XEX and site files at deployment time. GitHub displays the published URL under **Settings → Pages**. [Pages workflow](.github/workflows/pages.yml)

### Prepare a standalone copy of the site

To prepare files for a static host such as GitHub Pages, run the web build. It uses Python 3 and MADS, assembles the game and collects the page, emulator, notices and XEX in `dist/`. All emulator files come from the repository, so the build and local play both work offline. To preview that directory, stop the first server and run these commands from the repository root.

```sh
python tools/build_web.py
python -m http.server 8000 --bind 127.0.0.1 --directory dist
```

Open [the local player](http://127.0.0.1:8000/). The contents of `dist/` are ready to serve together. [Browser build script](tools/build_web.py)

## Play in an emulator

The game file is **`tetris.xex`**. If you have the source code, [build the XEX with MADS](#build-from-source) first.

- **Windows — Altirra.** Download and unpack Altirra, start it and choose **800XL**, **PAL (50 Hz)** and the built-in **AltirraOS**. Drag `tetris.xex` into the emulator window. [Download Altirra for Windows](https://www.virtualdub.org/altirra.html)
- **Linux or macOS — Atari800.** Install Atari800, then run the command below from the directory containing `tetris.xex`. It selects the 800XL, PAL timing and the built-in replacement OS. [Download Atari800](https://atari800.github.io/download.html) · [Atari800 options](https://github.com/atari800/atari800/blob/master/DOC/USAGE)

```sh
atari800 -xl -xl-rev altirra -pal -nobasic -run tetris.xex
```

Press **Return** once to leave the title screen, then again on **START GAME**. **Z** or joystick **FIRE** also works. Host keyboard and joystick mappings depend on the emulator.

The built-in AltirraOS supplies the system font and interrupt routines the game needs. BASIC is optional. If you choose original Atari firmware, use a legally obtained copy. On a real Atari XL/XE, transfer `tetris.xex` to media supported by your loader and launch it as an executable.

## Build from source

You need **Mad Assembler (MADS)** to build the game. The game assembles directly from `tetris.asm`. The four optional prototypes use their own files in `design/`. Python is only needed for the development tools.

1. Get the MADS executable for your platform. Upstream provides binaries for Windows x86-64, Linux x86-64 and Intel or Apple Silicon Macs. You can also build MADS from source with Free Pascal using the instructions in its README. [MADS releases](https://github.com/tebe6502/Mad-Assembler/releases) · [Platform binaries](https://github.com/tebe6502/Mad-Assembler/tree/master/bin) · [Upstream build instructions](https://github.com/tebe6502/Mad-Assembler#readme)
2. On Windows, put `mads.exe` in a directory on your `PATH` and open a new terminal. On Linux or macOS, make the downloaded `mads` executable with `chmod +x mads` and place it in a directory on your `PATH`. Running `mads` on its own should print the assembler's version and usage. This project has been assembled with MADS 2.1.7. [Assembler manual](https://tebe6502.github.io/mad-assembler-mkdocs/)
3. From the project root, assemble the game and its symbol table with the same command on every platform.

```sh
mads tetris.asm -o:tetris.xex -t:tetris.lab
```

### Windows shortcuts

```powershell
.\make.bat          # Build tetris.xex and tetris.lab
.\run.bat           # Build and launch Altirra64.exe from PATH
.\design\make.bat   # Build the four visual prototypes
```

If Altirra is installed elsewhere, set its path in the current PowerShell session before running the launcher.

```powershell
$env:ATARI_EMULATOR = 'C:\Emulators\Altirra\Altirra64.exe'
.\run.bat
```

Both build scripts work from any current directory and stop at the first assembly error. `make.bat game` is also accepted.

### Linux and macOS shortcuts

With GNU Make installed, run the following from the project root. `make run` uses Atari800 in XL/PAL mode with BASIC disabled.

```sh
make
make run
make designs
```

The Makefile accepts `MADS`, `EMULATOR`, `EMUFLAGS` and `PYTHON` overrides.

## Controls

| In play | Joystick (port 1) | Atari keyboard or console |
| --- | --- | --- |
| Move | Left / right | Left / right arrows |
| Rotate clockwise | FIRE or up | Up arrow, Z, X or Return |
| Soft drop | Down | Down arrow |
| Hard drop | | Space |
| Pause / resume | | P or START |
| Sound on / off | | S |
| Return to the menu | | Esc |

Sound starts on when you load the XEX. Press **S** on any screen, including HELP, the demo or a paused game. A held key toggles only once. The native game keeps your setting when you return to the menu or start another game.

In the menu, up and down select an item. Left and right change its value. FIRE activates the item or increases the selected level or skill. START begins a game from any menu item, SELECT increases the starting level and OPTION cycles the skill. Z and Return act as FIRE throughout the game. X acts as joystick up.

## How to play

| Skill | Starting well | NEXT preview |
| --- | --- | --- |
| Easy | Empty | Visible |
| Advanced | Brick structure | Visible |
| Expert | Brick structure | Hidden |

The **10 × 24** well sits in a 40 × 26 character display. The green strip on the left shows the controls. The bottom line shows the full difficulty, for example `DIFFICULTY: ADVANCED`. Pause, demo, level-complete and game-over messages use that line while active. The difficulty returns when normal play resumes. The warm-colored panel on the right shows NEXT in a 6 × 6 frame, LEVEL, SCORE, LINES, ROWS (progress / target) and TIME. The thin borders and gray locked blocks use the system character set. Player/missile graphics draw the falling piece and its full-size NEXT preview in color. NEXT always shows the piece in its starting orientation. I is turquoise, O yellow, T purple, S green, Z red, J blue and L orange. Locked cells turn gray.

Choose a starting level from 1 to 15. Gravity ranges from 40 frames per row on level 1 to two frames on level 20. The first targets are 5, 7, 9, 11 and 12 lines, rising to 20. Finishing a level plays a fanfare, awards **1,000 × level**, clears the well and starts the next level. Level 20 repeats. Advanced and Expert use 12 starting structures. After level 12 they cycle through patterns 7–12 and gain one filler row at the bottom. [Full level table and brick layouts](SPEC.md)

| Lines cleared at once | Points × current level |
| --- | ---: |
| 1 | 40 |
| 2 | 100 |
| 3 | 300 |
| 4 | 1,200 |

A soft drop adds one point per cell and a hard drop adds two. Full rows flash three times, collapse and let the cells above them fall. Line points count up evenly over the 24-frame flash. The level bonus counts up over 48 frames, with a one-frame tone near 930 Hz every third frame, inspired by the score counter in *Ghostbusters*. The four-channel POKEY effects also cover movement, successful or blocked rotation, soft drop, landing, line clears, a four-line clear, the fanfare, game over, menu actions and pause.

- **Title, menu and help.** The title has a rainbow animation, subtitle and prompt. The five menu items are START GAME, LEVEL, SKILL, HELP and DEMO. HELP has two pages covering skills, levels and controls, then scoring. A navigation or gameplay input or console button advances through the pages and back to the menu. S changes sound while you stay on the same page. Esc returns immediately.
- **Demo.** Select DEMO or wait 750 frames (15 seconds on PAL) at the title or menu. The computer weighs height, holes, unevenness and cleared lines, adds a little randomness and plays at human speed. Inputs and the clock stay active while it plans, and the piece starts falling when the search finishes. A blinking DEMO marker above the controls and a message below the board identify demo play. A navigation or gameplay input or any console button returns to the menu. S changes sound while the demo continues.
- **Pause.** P or START freezes normal play and the level-complete sequence, including its timer and bonus. PAUSED switches between normal and inverse video every 32 frames. DEMO switches every 16.
- **Game over.** When a piece cannot spawn, a descending effect plays and the well fills from the bottom. Confirm with FIRE, up, Space or START (or a keyboard equivalent). Esc returns to the menu even during the fill. The demo returns automatically.

### Developer mode

Hold the Atari **OPTION** key while loading the XEX. The menu then offers levels 1–20 and the game shows `DEV` at the lower left. **N** advances one level, clears the well and loads that level's opening structure when applicable. **G** forces game over. These two shortcuts require developer mode.

## Tests

From the repository root, install the Python 3 test dependency, build the executable and labels, then run all seven native checks. Pillow writes test screenshots. The build-script checks use `cmd.exe` on Windows and GNU Make on Linux or macOS. On systems where the interpreter is named `python3`, use that command in place of `python`. A virtual environment is suitable for the install.

```sh
python -m pip install -r requirements-dev.txt
mads tetris.asm -o:tetris.xex -t:tetris.lab
python tools/run_tests.py
```

With GNU Make, `make test` rebuilds and runs the same suite. Rebuild whenever you change branches. Git ignores XEX files, listings, labels, and generated `out*.png` and `out*.wav` files. The runner rejects missing outputs or ones older than `tetris.asm`. It runs the checks concurrently and requires both a zero exit status and the expected success marker. Failures print the tail of the subprocess output and return status 1.

| Script in `tools/` | What it checks |
| --- | --- |
| `test_game.py` | Menus, help, all three skills, level completion, game over, pause, exits, demo, and agreement between the board and screen. Produces `out_n_*.png` and a contact sheet in its working directory. |
| `test_piece_pm.py` | Active-piece and NEXT shapes, colors, positions, every rotation, AI planning and a clean start for a new game. |
| `test_ui.py` | Both help pages, the demo menu item, the full difficulty caption before and after pause, pause blinking, animated scoring and the level-bonus tick. |
| `test_irq.py` | Interrupts HELP rendering to catch damage to main-program scratch memory. |
| `test_spec.py` | Compares the specification's tables and documented constants with the assembled data, and title/menu text columns with the source. Screen layout and acceptance scenarios have separate checks or require manual verification. |
| `audit_tetris.py` | Checks collisions, line clears, BCD awards at every level, structures, VBI memory preservation, sound sequences, bounded AI work, pause, developer controls and interrupt phases. Prints JSON evidence and fails on a finding. |
| `test_build.py` | Exercises the platform's build and launch scripts in a temporary directory, including failures and paths with spaces. |

Run the packaging checks with `python tools/test_web_build.py`. With Node.js 24 installed, `node --test tools/test_web_machine.mjs` also checks the player’s input timing, audio scheduling, suspend and resume, and XEX loading errors.

To exercise the packaged page in Chromium, build `dist/`, install the browser test dependencies and run the player test. It starts its own local server and checks the XEX, title, menu, movement, scoring, audio output, restart, touch controls and recovery from a missing XEX. Set `CHROME_EXECUTABLE` to use an installed Chromium browser instead of installing the Playwright browser.

```sh
python tools/build_web.py
python -m pip install -r tools/requirements-web-test.txt
python -m playwright install chromium
python tools/test_web_player.py
```

Run an individual native check with, for example, `python tools/test_ui.py`. The five game/specification scripts print `ALL OK`, the audit reports an empty `detected_issues` list, and the native build tests print `OK` on success.

The Python test machine models the parts of the 6502, ANTIC, GTIA and POKEY that the game uses. It supplies the OS interrupt conventions, renders DLI/WSYNC and player/missile graphics, and records POKEY writes in `Machine.pokey_log`. Use a full emulator or hardware to listen to the sound and check visual output, cycle timing and compatibility across machine configurations. The game targets PAL and does not detect NTSC.

To capture a frame locally, run `python tools/emu.py 120 out.png`. For scripted play, see `Machine.load_labels()`, `label()`, `run()`, `tap()`, `set_key()`, `set_stick()`, `set_consol()` and `screenshot()`. To test developer mode, call `m.set_consol(option=True)` before the first `m.run(...)`, then release OPTION. [Test machine](tools/emu.py) · [Example scenarios](tools/test_game.py)

## Source and design notes

- The game lives in [tetris.asm](tetris.asm). The [implementation guide](HANDOFF.md) covers the memory map, display lists, player/missile graphics, gameplay, AI, audio and OS interrupts.
- The [game specification](SPEC.md) records rules, screen layout, timing, piece and level tables, sound effects and acceptance scenarios.
- The [four standalone visual prototypes](design/) preserve the design history. The first explores GTIA mode 10, the second uses ANTIC mode 4 with a custom character set, the third supplies the final layout and the fourth demonstrates colored active and NEXT pieces.
- See the [decision records](docs/ADR/) for the history of fixes and the [contributor notes](CLAUDE.md) for the development workflow.

The game carries the [MIT license](LICENSE). Atari800 and its built-in AltirraOS have separate terms. See the [browser emulator sources and license notices](web/vendor/README.md), the [Archivo Black typeface license](web/type/OFL.txt) and the [test font attribution and permission notice](tools/assets/README.md).
