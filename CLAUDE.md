# Working on Atari XL Tetris

These conventions apply throughout this repository. When the documentation and [tetris.asm](tetris.asm) disagree, verify the behavior in the source and correct the documentation.

## Documentation

| File | Purpose |
|---|---|
| [README.md](README.md) | Player's guide, controls, build instructions, tests and harness |
| [HANDOFF.md](HANDOFF.md) | Implementation details covering memory, screen, PMG, game logic, AI, sound, interrupts and OS dependencies |
| [SPEC.md](SPEC.md) | Self-contained specification for building a similar game, with data tables and acceptance scenarios |
| [docs/ADR/](docs/ADR) | Decisions and fixes, one file per change |
| [CLAUDE.md](CLAUDE.md) | Maintenance rules and pitfalls |

- Put player-facing information in the README, routines, registers and addresses in HANDOFF, and maintenance rules here. Link to the document that owns each fact. SPEC is deliberately self-contained, including its own text and tables. [test_spec.py](tools/test_spec.py) checks its data tables against the game.
- A behavior change usually affects both README and HANDOFF. When changing behavior, controls, appearance, game tables or the build, search README, HANDOFF, CLAUDE and SPEC for every description of the affected fact and update them together.
- Record each fix or new feature in the same commit in `docs/ADR/adr_YYYY_MM_DD__NNN_<slug>.md`. Use the delivery date, a sequence number within that day and a two- to five-word English slug. Include a title, date and sections for **Change**, **Implementation decisions**, **Verification** and **References** (related commits and files). Preserve historical records and add a new file for a later change.
- Keep changes to development practices here. Document implemented behavior in the project guides. Record future intentions separately. The acceptance scenarios in SPEC state what needs verification. Report actual test coverage separately.

## Choosing the Git baseline

Before starting a fix, inspect `git status` and `git branch -avv`. When the repository has an `origin`, run `git fetch origin` and compare the local branch with `origin/main`. Check the latest commits affecting the game, particularly when the displayed game differs from the player's description. Local `main` can lag behind the current game. Preserve local commits and work in progress. After switching or merging branches, rebuild the XEX and labels. Git leaves ignored build outputs on disk when switching revisions.

Earlier versions lived under `src/tetris` in [atari-asm-apps](https://github.com/ByPS128/atari-asm-apps). Historical commit and branch references in the decision records belong to that repository.

## Building and verifying changes

The [README](README.md) lists the build and test commands, what each test covers and what the harness emulates.

- Work from the repository root with MADS available. After an assembly change, build the current XEX and label file successfully before running tests. Use `mads tetris.asm -o:tetris.xex -t:tetris.lab`, `./make.bat` or the root [Makefile](Makefile). The harness consumes the files on disk.
- After changing game code, the build, the harness, tests or SPEC, run `python tools/run_tests.py`. It runs the game and specification tests, the audit (including DEV and the sound sequencer) and [test_build.py](tools/test_build.py). When changing appearance, also inspect the relevant `out_n_*.png` images. Exercise acceptance scenarios beyond those covered by the suite.
- For a transient visual defect, inspect the first affected frame immediately after the triggering event. Advancing ten frames with `run(10)` can erase the evidence. Keep a regression check for each fix and record the fix in an ADR.
- Verify appearance, sound and timing on an Atari or in a full emulator. The game expects PAL at 50 Hz. The Python harness implements enough OS interrupt behavior to run the game. It captures PNGs and logs POKEY writes. It omits the OS editor and input shadow updates, raises an exception on an ordinary jump into OS ROM and does not synthesize audio or reproduce exact hardware timing.
- The full-emulator reference used during development is Altirra. Launch the newly assembled XEX with [run.bat](run.bat) as described in the README, or open it directly in Altirra. Allow the game to reach the title screen. For an automated visual inspection, capture the desktop (on Windows, `System.Drawing.Graphics.CopyFromScreen`), locate the current emulator window and crop and enlarge its game display. For sound changes, get the player's listening observations before tuning effects. After a sound or animation change, offer a run in Altirra alongside the automated checks.
- [emu.py](tools/emu.py) and [cpu6502.py](tools/cpu6502.py) originally also served [the Snake tests](https://github.com/ByPS128/atari-asm-apps/blob/main/src/snake/test_snake.py). The copy here belongs to Tetris. When porting harness changes back to the original shared version, build Snake's current XEX and labels there and run its tests as well. Report which game you actually tested.
- For documentation-only changes, check the text against the sources and inspect the diff. Keep generated XEX files, listings, labels, screenshots and local reference ADF images out of commits.

## Game invariants

[HANDOFF.md](HANDOFF.md) describes the implementation behind these constraints.

- Preserve Graphics 0 (ANTIC mode 2), 26 × 40 characters, 24 visible well rows, thin walls, the solid `$80` block and a 1:1 NEXT preview in spawn rotation 0.
- If the well dimensions change, adjust the fixed tables and screen layout together. MADS assertions guard the 10 × 24 dimensions and eight-bit index.
- Leave a gap in every row of each starting structure.
- Preserve `AiSearchX/Rot` across rendering, which overwrites `Test*`. Remove the hypothetical piece from `Board` before returning from `AiPlanStep`.
- Set `BoardDirty` and `ValuesDirty` when the data they display changes.
- Keep P2/P3 copies to PMG RAM inside VBI. `SetGameScreen` hides P2/P3 with `PcRow=$FF` and `NxHpos=0` before enabling PMG. The first render comes after `WaitRelease`, so stale values would show the previous game's piece and NEXT while START or FIRE is held.
- Preserve the OS interrupt contract. `Vbi` exits through `XITVBV`. `Dli` restores A, X and Y and ends with `RTI`.
- Read controls through `PORTA`, `TRIG0`, `CONSOL` and `SKSTAT`/`KBCODE`, and randomness through `RANDOM`. The harness leaves the OS input shadow registers alone.
- Keep code and data below the PMG area at `$5000` and leave room for the screen clear through `$64FF`. Take current routine and variable addresses from a freshly built `tetris.lab`.

## Visual design

- The approved layout comes from [design3.asm](design/design3.asm), and the colored pieces come from [design4.asm](design/design4.asm). Preserve these unless the user requests a redesign. Previous alternatives included chunky type, textured blocks and an enlarged NEXT.
- Prototype layout, color and font changes in [design/](design) as a standalone `.asm` file that assembles to an `.xex` the user can run in their emulator. Use the harness PNGs for your own checks and share the playable prototype for review. The visual direction is a restrained text mode with solid blocks. On September 9, 2026 the user also rejected a GTIA bitmap, the mode 4 font and an oversized level number.

## Assembly conventions and pitfalls

- Follow the source style. Write mnemonics in lowercase, labels without trailing colons, constants in uppercase and source comments in ASCII English. Write documentation in English. MADS treats labels as case-insensitive.
- Group address expressions as `<(label+7)` and `>(label+7)`. `:n` repeats an instruction or directive. `:1` and its siblings refer to macro parameters.
- Use the existing `dta d'...',$FF` form and `PUTS` macro for screen strings. `ptr` points to the source, `ptr2` to the destination and `TxtOr` holds the mask. Starting patterns use `dta c'...'` so their bytes compare with the character literal `'#'`. Keep the two encodings distinct.
- `Score`, `Lines`, `TimeSec` and `TimeMin` are BCD. `Level`, `RowsInLevel` and `RowsTarget` are binary. Limit `SED` to BCD calculations and follow them with `CLD`. Both interrupts must clear the decimal flag before doing arithmetic.
- `RenderGame` and other routines overwrite `tmp*`, pointers and `celly`. Sequences spanning these calls keep their counters in `SeqCnt`/`SeqRow`. Sound in VBI uses its private zero-page pointer `SndRead` and saves the original channel on the stack. Preserve the main loop's `ptr`, `ptr2` and `tmp*` in full if accessing them from an interrupt. `SEI` cannot mask an NMI.
