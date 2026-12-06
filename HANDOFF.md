# Atari XL/XE Tetris implementation guide

[tetris.asm](tetris.asm) is the authoritative description of the game. If this guide and the code disagree, check the code and correct the guide. The [README](README.md) covers play, controls, building and testing. [CLAUDE.md](CLAUDE.md) records maintenance conventions, and the [decision records](docs/ADR) describe changes and fixes. [SPEC.md](SPEC.md) specifies how to build a comparable game, with complete tables for pieces, starting patterns, speeds, line targets and sounds.

## Files

The entire game is in [tetris.asm](tetris.asm), written in 6502 assembly for MADS. It contains variables and tables, the title screen, menu and HELP, `RunGame`/`FrameStep`, the `StSpawn`, `StPlan`, `StFall` and `StClear` states, collision and rotation, scoring, three difficulty settings, levels with line targets, the AI demo, pause handling, rendering, input, POKEY sound and interrupts.

[design/](design) contains four standalone static prototypes and its own [make.bat](design/make.bat). [design.asm](design/design.asm) uses GTIA mode 10 and the chunky font in [font35.inc](design/font35.inc). [design2.asm](design/design2.asm) uses ANTIC mode 4, player/missile graphics (PMG) and [charset4.inc](design/charset4.inc). These were the two early designs. [design3.asm](design/design3.asm) established the Graphics 0 layout. [design4.asm](design/design4.asm) supplied the colored active piece and NEXT preview. The exact positions and colors are defined in the game source. The game uses the operating system's resident character set. Both font includes belong exclusively to the prototypes.

[tools/](tools) contains the headless test harness and tests, documented in the [README](README.md).

## Memory map

| Region | Address | Contents |
|---|---|---|
| Zero page | `$80–$92` | Pointers, temporary variables and frame counter |
| Code and data | From `$2000` to below `$5000` | Program, tables, `Board`, `Comp` and `PrevComp` |
| PMG | `$5000–$57FF` | Single-line resolution, P0–P3 starting at `$5400`, `$5500`, `$5600` and `$5700` |
| Game screen | `$6000–$640F` | 26 rows × 40 columns in mode 2, also used for HELP |
| Menu text | `$6A00–$6BFF` | Title-screen and menu rows |
| Display lists | `$7000` and `$7100` | Game (`GameDL`) and menu (`MenuDL`) |
| Character set | `$E000–$E3FF` | OS ROM font |

`Board`, `Comp` and `PrevComp` each occupy 240 bytes (10 × 24). `ClearGameScr` clears five full pages, `$6000–$64FF`. Keep the area beyond the 1,040 visible bytes ending at `$640F` free. A MADS assertion keeps code and data below PMG memory. Get the current routine and variable addresses from a freshly assembled `tetris.lab`.

## Game screen

- `GAMESCR=$6000` holds 26 rows of 40 characters in ANTIC mode 2 (Graphics 0). `GameDL` at `$7000` specifies eight blank scanlines, an LMS instruction for the first text row, 25 more rows and a jump back to the start. All DLI bits are clear.
- The ROM character set uses `CHBASE=$E0`. A settled cell is an inverse space (`$80`). Empty cells and active piece cells contain zero in text memory. PMG draws the active piece. The well has 10 × 24 visible cells in columns 15–24 and rows 0–23. The walls occupy columns 14 and 25, with the floor on row 24.
- NEXT has its label at row 0, column 32. Its frame spans columns 31–36 and rows 1–6, enclosing a 4 × 4 area. The piece is centered in spawn rotation 0 at the same scale as in the well. EXPERT hides the label, frame and piece.
- The status panel places labels and values in column 30. LEVEL occupies rows 9/10, SCORE 12/13, LINES 15/16, ROWS 18/19 and TIME 21/22.
- The control hints put actions in column 2 and controls in column 3. MOVE/STICK uses rows 2/3, ROTATE/FIRE 5/6, DROP/DOWN 8/9, HARD/SPACE 11/12, PAUSE/P 14/15, MENU/ESC 17/18 and SOUND/S 20/21. The demo indicator blinks on row 0 above the controls. DEV appears on row 24 when enabled.
- `DrawMessage` uses row 25 for either the difficulty or the current message. During normal play `DM_difficulty` draws `TxtDifficulty` at column 10, including the space after the colon, then calls `SkillName` for the same EASY, ADVANCED or EXPERT text the menu uses and writes it at column 22. Pause, demo, level-complete and game-over messages take precedence. When a temporary message clears and regular play resumes, the change in `LastMsgStamp` triggers a redraw of the full difficulty line.
- `WELL_COL`, `NEXT_COL`, `PAN_COL`, `HINT_COL` and `MSG_ROW` control the layout.

## Player/missile graphics and color

- Quad-width P0 colors the control hints, and quad-width P1 colors the status panel. Double-width P2 draws the active piece during `ST_FALL` and `ST_PLAN`. Double-width P3 draws NEXT. `Vbi` sets `DMACTL=$3E`, `GRACTL=3` and `PRIOR=1`.
- The control hints use `$B0`, the panel `$20`, text and settled cells `$0C`, and the background `$00`. A lit text pixel over a player takes the player's hue and the text luminance. This gives the hints a green tint and the panel a warm tint. Settled cells are gray.
- `PieceCol` contains `$9A,$EE,$48,$B8,$34,$76,$1A` for I, O, T, S, Z, J and L respectively (turquoise, yellow, violet, green, red, blue and orange). With the active text cells blank, the player supplies both saturated color and luminance.
- When `BoardDirty` is set, `UpdatePiecePM` prepares the 32-byte `PcBuf`, `PcRow`, HPOS and color. On `NextDirty`, `DrawNext` prepares `NxBuf`, HPOS and color. The vertical blank interrupt (VBI) clears the old P2 rows and copies both buffers to PMG RAM. Copying in the main loop used to cause visible color tearing. `SetGameScreen` hides the previous game's P2/P3 before enabling PMG. The first render of the new game waits for the controls to be released.

## Title screen, menu and HELP

The title screen and menu use `MenuDL` at `$7100` and text starting at `$6A00`. The title uses mode 7, the subtitle and items use mode 6, and the hints use mode 2. Five menu entries (`MENU_IT0` through `MENU_IT4`) offer START GAME, LEVEL, SKILL, HELP and DEMO. `MenuSel` indexes the selected entry. A display list interrupt (DLI) creates the title rainbow. HELP displays two pages, controls and scoring, on the game text screen with PMG disabled. ESC from either page returns directly to the menu.

## Game logic

- EASY starts on an empty board and shows NEXT. ADVANCED uses starting structures and shows NEXT. EXPERT uses structures and hides NEXT. All three complete a level when the player clears the required number of rows.
- The menu allows starting levels 1–15, and play advances to level 20. Holding OPTION during startup enables `DevMode`, with starting levels 1–20. N prepares the next level without awarding its bonus. G fills the top two rows and forces a spawn that triggers game over.
- `SpeedTab` gives the number of frames to fall one row. `TargetTab` gives each level's line target. Once the target is met, `LevelDoneSeq` plays a fanfare and starts a 150-frame sequence. During the first 48 frames it counts up 1,000 × level points. At the end of the sequence it prepares the empty board or structure for the next level. Level 20 repeats. `StartLevel` sets the speed and target, clears `RowsInLevel` and loads the structure.
- `FillPattern` uses `Pat1` through `Pat12`. Levels above 12 cycle through patterns 7–12. It adds `(Level-1)/12` filler rows at the bottom, using integer division and an internal cap of six. In the reachable levels 13–20 this adds one `FillerA` row. Each pattern starts with its row count followed by rows of ten characters from top to bottom. A `#` marks a brick. Every pattern leaves a gap in each row, and some rows are asymmetric.
- `Board` holds settled cells. `Comp` holds the composed board including the falling piece and flashing rows, and `PrevComp` holds the last drawn state (sizes in the memory map above). Array sizes and loop bounds use `BOARD_SIZE`. MADS assertions guard the 10 × 24 dimensions and the eight-bit index, which the fixed tables and screen layout assume. `BuildComp` adds the falling piece or flashing rows. `DrawBoard` draws only changed rows. Piece types range from 0 to 6. `EMPTY=8`, `WHITE=7` (a hidden flashing row) and active piece cells with the `ACTIVE=$10` bit set in `Comp` all render as blank text cells.
- `BoardDirty` and `ValuesDirty` avoid redundant composition and panel writes. `SetGameScreen` sets both flags, and `RenderGame` skips parts that have stayed the same. The message and banner cache their contents and blink phase.
- `StSpawn` initializes a piece at X=3/Y=0 in rotation 0 and checks for collision. `StFall` handles movement and gravity. `StClear` flashes the rows three times over 24 frames while counting up the score, removes the rows and checks the level target. The demo inserts `StPlan` between spawning and falling (see [Input and demo](#input-and-demo)).
- Rotation advances one orientation and tries horizontal kicks in the order `0,-1,+1,-2,+2`. Delayed auto-shift uses a 12-frame initial delay and a four-frame repeat interval. Soft drop advances every two frames. After a spawn the player must release down before it can accelerate the new piece.
- Clearing one, two, three or four lines earns 40, 100, 300 or 1,200 points multiplied by the current level. Soft drop scores one point per cell and hard drop scores two. `Score` uses three packed BCD bytes, `Lines` uses two, and `TimeSec` and `TimeMin` are BCD. `Level`, `RowsInLevel` and `RowsTarget` are binary. `FrameStep` counts 50 frames per second and stops the clock during pause and game over. The game assumes PAL timing without detecting PAL or NTSC.
- `StartClearScore`/`StartScoreAnim` prepare the bonus in ten-point units. `ScoreTick` spreads it evenly across 24 frames for rows or 48 frames for a level. A Bresenham-style accumulator in ten-point units avoids division and reaches the exact total. After row removal `ScoreLines` updates only the line counters and `ValuesDirty`. `AddScore` sets the flag on every increment. `ScoreFlush` pays out the remainder.
- `AddUnits` accepts up to 99 units per call because the tens enter BCD as one digit. `ScoreTick` splits a larger frame increment, such as 100 for a four-line clear at level 20, into two calls.
- Only the level bonus beeps. With sound enabled, `ScoreTick` writes `$21/$A8` on channel 0 for one frame in every three and silences the channel at the end. With `AUDCTL=0` (64 kHz clock), the pure tone on PAL is 63,337 / (2 × 34) ≈ 931 Hz.
- `GameOverSeq` fills the well from the bottom and waits for FIRE, up, hard drop or START. ESC leaves the game. In a demo it waits 150 frames after the fill and returns automatically. Game over ignores pause. During level completion, pausing freezes the countdown and bonus accumulation and silences the beep. PAUSED alternates between normal and inverse video every 32 frames, with its cache keyed to bit `$20` of the counter. Other blinking messages use bit `$10`.

## Input and demo

- `ReadInputs` reads `PORTA`, `TRIG0`, `CONSOL` and `SKSTAT`/`KBCODE` directly and derives held and newly pressed inputs. It handles the masked Atari S scan code (`KEY_S=$3E`) separately from gameplay inputs. A new press toggles `SoundMuted`, so it cannot confirm the title, advance HELP, leave a demo or pause play. On the title screen and in the menu it resets the idle timer. The game takes randomness from `RANDOM`.
- The demo starts after 750 idle frames on the title screen or menu, or when the player selects DEMO. `MenuScreen` returns A=1 for either menu route. The demo uses the selected level and difficulty. `AiPlan` starts the search. `AiPlanStep` and `Evaluate` score heights, holes, unevenness and full rows, adding random noise. `AiStep` simulates inputs. `StPlan` evaluates at most one candidate per step. `AiSearchX/Rot` survive rendering, which overwrites `Test*`. `AiPlanStep` removes the hypothetical piece from `Board` before returning. Time and input keep advancing during the search. The active piece stays at its spawn position and gravity begins in `StFall`.
- Any navigation or gameplay input or START, SELECT or OPTION returns the demo to the menu. S and unmapped keys leave it running.

## Interrupts, sound and the operating system

The game drives graphics, sound and input directly. It depends on OS interrupt vectors `VVBLKI` and `VDSLST`, the `XITVBV` VBI exit and the resident ROM font. BASIC is unnecessary. The headless harness supplies the [Altirra OS replacement character font](tools/assets/README.md). `Vbi` updates the display list, DLI mode, colors, PMG and the four-channel `SoundTick` sequencer. During play the DLI simply restores the registers and returns. Both interrupt handlers execute `CLD` before arithmetic. Sound uses the private `SndRead` pointer and saves the channel on the stack, preserving the main loop's working pointers and `tmp*`.

`SoundMuted` starts at zero when the XEX is loaded and survives changes of screen and new games. When muting, `SilenceAll` clears the four POKEY channel controls and discards active sequences. `PlaySfx` suppresses new effects and `ScoreTick` skips its direct level-bonus tone while muted. Scoring and game timing continue. `ToggleSound` saves the OS key-click byte (`NOCLIK=$02DB`) in `SavedNoClik` before writing `$FF` to `NOCLIK`. It restores the saved byte when sound is enabled again. `SoundTick` checks `SoundMuted` at VBI entry so an interrupt cannot restart a tone while `SilenceAll` is clearing the channels. Subsequent effects and remaining count-up ticks can sound again.

The browser handles S in [web/app.js](web/app.js) using the same output mute as the Sound button. Muting stops scheduled Web Audio samples immediately. The setting survives an emulator restart in the same page.
