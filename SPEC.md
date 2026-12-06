# Tetris for Atari XL/XE

This specification reconstructs the game from `tetris.asm`. A new implementation should play by the same rules, run at a similar pace and reproduce the screen layouts. The game data are included so the reader can implement them directly. Routine names identify where each requirement originates.

The specification describes existing features. Validate any new implementation against the acceptance scenarios in section 12. For future changes to this project, the source code is authoritative. Update the specification alongside it. Implementations may produce different XEX binaries and random sequences.

## 1. Deliverable and platform

Build a playable 6502 assembly game for Atari XL/XE that MADS assembles into `tetris.xex`. Timing targets PAL at 50 Hz. The game includes a title screen, menu, help, three skill settings, twenty levels, an autonomous demo and POKEY sound. Its visual features include the system font, a thin well border, saturated colors for the active piece and NEXT preview, gray locked cells, green instructions on the left and a warm-colored panel on the right.

Use the Atari OS ROM for the font and OS interrupt handling. The game controls graphics, sound and input hardware directly and has no BASIC dependency. Include a RUN address for the XEX loader. The original implementation has no separate NTSC timing adjustment.

Deliver the game source, build command, controls and reproducible verification scenarios. For a new implementation, assert expected results and check graphics and sound in a full emulator or on Atari hardware.

## 2. Screens and navigation

```mermaid
flowchart LR
    T[Title screen] -->|game input or console key| M[Menu]
    T -->|750 idle frames| D[Demo]
    M -->|750 idle frames or DEMO| D
    M -->|HELP| H[Help]
    H -->|next mapped input| H2[Scoring]
    H -->|ESC| M
    H2 -->|mapped input or ESC| M
    M -->|START GAME or START| G[Game]
    G -->|row target reached| L[Level complete]
    L -->|150 frames| G
    G -->|spawn collision| O[Game over]
    O -->|confirm| M
    G -->|ESC| M
    G -->|P or START| P[Paused]
    P -->|P or START| G
    P -->|ESC| M
    D -->|input or game over| M
```

“Game input” means a navigation or gameplay action from section 3. S changes sound independently and keeps the current screen open. Unmapped keys neither confirm a selection nor interrupt the demo. When changing screens, wait for the inputs to be released so a confirmation cannot also act on the next screen. Returning from a game goes directly to the menu.

### Title screen

Display `TETRIS` in ANTIC mode 7 with animated rainbow bands, the subtitle `ATARI XL/XE EDITION` and the blinking prompt `PRESS START OR FIRE`. The instructions explain the row target, ADVANCED starting structures, hidden NEXT in EXPERT and how to wait for the demo. A navigation or gameplay input or START/SELECT/OPTION confirms the title, although the prompt mentions only START/FIRE. S toggles sound and resets the idle timer.

### Menu

List `START GAME`, `LEVEL`, `SKILL`, `HELP` and `DEMO` in that order. Initially select START GAME, level 1 and EASY. Preserve level and skill on return. After a game or demo, select START GAME. After HELP, keep HELP selected.

Up and down move the selection, wrapping at both ends. On LEVEL or SKILL, left and right cycle the value backward or forward. FIRE starts a game, opens HELP, starts DEMO (section 10) or advances the selected value. START begins a game from any item. SELECT always advances the level and OPTION always cycles the skill. Normally levels 1–15 are selectable and wrap at both ends. Draw the selected item in a light color and the others in green. Blink the `>` cursor beside the selection every eight frames.

### HELP

Use a separate text screen on a black background with player/missile graphics (PMG) disabled. The first page, `TETRIS - HELP`, contains SKILL, LEVELS and CONTROLS. Explain all three skills, ROWS x/y, level speed, the game-over condition and controls. The second page, `TETRIS - SCORING`, covers line, drop and level points. A new navigation or gameplay input or START/SELECT/OPTION advances from page 1 to page 2 and from page 2 to the menu. S toggles sound on either page without advancing. ESC returns to the menu from either page. Suspend the demo idle timer throughout HELP. Appendix E gives the text.

## 3. Input

Use joystick port 1. Mask KBCODE with `$3F` and use bit 2 of SKSTAT to detect a pressed key. SELECT, OPTION and START are Atari console keys.

| Game action | Joystick | Keyboard or console key | Masked KBCODE |
|---|---|---|---|
| Left | Left | Left arrow | `$06` |
| Right | Right | Right arrow | `$07` |
| Rotate, up input | Up | Up arrow, X | `$0E`, `$16` |
| Rotate, FIRE input | FIRE | Z, RETURN | `$17`, `$0C` |
| Soft drop | Down | Down arrow | `$0F` |
| Hard drop | — | Space | `$21` |
| Pause | — | P or console START | `$0A` for P |
| Toggle sound | — | S | `$3E` |
| Return to menu | — | ESC | `$1C` |
| Next level, DEV only | — | N | `$23` |
| Game over, DEV only | — | G | `$3D` |

Toggle sound once per new S press, including during pause, demo, level completion and game over. Holding S toggles once until it is released and pressed again.

Distinguish a new press from held input. Rotation, hard drop, pause and menu actions respond to a new press. Horizontal movement repeats while held. Combine simultaneous keyboard and joystick actions. Left takes priority over right. Pressing up and FIRE together rotates at most once per step.

## 4. Well, pieces and movement

The well is ten cells wide and 24 cells high, with every row visible. The top-left cell is (0,0). X increases to the right and Y increases downward. A cell is empty or contains part of a locked piece. Keep the active piece separate from the settled board until it locks. The seven types, in order, are I, O, T, S, Z, J and L. Appendix A lists the cells in each of their four rotations.

Prepare NEXT when a game starts. At spawn, promote NEXT to the active piece, draw a new NEXT and set the active piece to rotation 0 at X=3, Y=0. If any occupied cell in its shape lies outside the well or overlaps a settled cell, begin game over. Test the actual cells. A negative origin is valid when all four cells lie inside the well.

Draw a random value from 0–7, rejecting 7 until a value from 0–6 is obtained. If the result matches the previous NEXT, make exactly one further draw from 0–6 and accept it, even if it matches again. Repeats are possible. There is no seven-piece bag and implementations may use different random sequences.

- **Horizontal movement.** Move one cell on a new press, repeat after 12 further steps held and then every four steps. Reset the counter on release. A blocked move leaves the position unchanged.
- **Rotation.** Advance to `(rotation+1) mod 4`. Try horizontal offsets `0,-1,+1,-2,+2` in order, taking the first valid one. Keep Y fixed. If all fail, preserve position and rotation and play the rejection sound. All rotation inputs turn in the same direction.
- **Gravity.** After the interval for the current level, try to move down one cell. Lock immediately if blocked. There is no additional lock delay.
- **Soft drop.** After two steps holding down, try to move down one cell. Award one point and reset the full gravity interval on success. Each new piece must first see down released, so holding it across a spawn cannot accelerate the new piece. A blocked soft drop locks the piece. Gravity continues between soft-drop attempts.
- **Hard drop.** In one step, move to the lowest reachable position, award two points per cell traveled and lock immediately.

For a falling piece, process horizontal movement, rotation, hard drop, soft drop and gravity in that order. A hard drop ends the step. A successful soft drop skips gravity. Drop points also apply in the demo.

## 5. Clearing rows and scoring

After locking, find full rows. If there are none, spawn the next piece. A single piece normally clears one to four rows. Play LINE when rows are found or TETRIS for four. Hold the next piece for 24 frames and toggle row visibility every four frames (three flash cycles). Remove the full rows, slide the rows above them down and fill the top with empty cells. Process any further full rows before spawning.

| Rows cleared together | Points multiplied by the current level |
|---|---:|
| 1 | 40 |
| 2 | 100 |
| 3 | 300 |
| 4 | 1200 |

Distribute the line bonus over the 24 flashing frames in ten-point units. Let N be the total number of units. Each frame add N to the accumulator, then subtract 24 and award one unit as often as it allows. A 40-point bonus adds ten on frames 6, 12, 18 and 24. The final total must be exact. The count-up is silent. The sound for detecting a line still plays.

Add the number of cleared rows to both total LINES and the current level's ROWS. Drop points have no level multiplier. Completing a level separately awards 1000 × its number. Display six score digits and four LINES digits with leading zeros. The original BCD counters roll over at those widths. The game has no combos, back-to-back or T-spin bonuses, hold, ghost piece or saved high scores.

## 6. Skills and levels

| Skill | Beginning of each level | NEXT |
|---|---|---|
| EASY | Empty well | Visible |
| ADVANCED | Structure from Appendix B | Visible |
| EXPERT | Same structure as ADVANCED | Hidden, including frame and label |

Level number determines gravity speed and row target independently of skill. Appendix C gives the complete table. Start each game at the selected level with zero score, LINES, elapsed time and ROWS. NEXT and the active piece use rotation 0 initially at every skill.

Complete a level when ROWS reaches or exceeds its target. The target counts cleared rows and does not require an empty well. Play a two-voice fanfare, award the bonus and show `LEVEL COMPLETE - GET READY` for 150 frames. Distribute the bonus evenly over the first 48 frames in ten-point units, using the line-bonus accumulator method with divisor 48. Beep during the count-up (section 11). Then clear the entire well, increment the level up to 20, set its speed and target, reset ROWS to zero and insert the structure in ADVANCED/EXPERT. Discard excess rows above the previous target. Preserve score, total LINES, elapsed time and the prepared NEXT. Completing level 20 starts level 20 again without a victory screen.

Place patterns 1–12 at the bottom of the well with the listed rows in top-to-bottom order. For levels above 12, subtract six repeatedly until the pattern number is at most 12. Thus 13→7, 14→8, …, 18→12, 19→7 and 20→8. In levels 13–20, place one filler row `#.##.###.#` under the pattern. All remaining cells above it are empty.

## 7. Pause, time, game over and DEV

P or START toggles pause in a regular game. Show `PAUSED - PRESS P TO CONTINUE` and toggle its inverse video every 32 frames, half as often as DEMO (16). Freeze game states, gravity, horizontal repeat, line flashes and elapsed time. The vertical blank interrupt (VBI), graphics and sound sequencer continue. ESC also works while paused. The clock uses mm:ss. Fifty active steps add one second, 60 seconds add one minute, and 99:59 rolls over. It includes demo play, row clears and level completion.

Pausing during level completion freezes the 150-frame countdown and bonus, and silences the count-up beep. Resume at the same point. Game over ignores pause and continues animating. ESC interrupts either sequence. VBI and the sound sequencer keep running.

Game over starts only when a spawn is invalid. Play a descending sound. Fill all 24 rows from the bottom upward, one row every two frames. Stop the elapsed-time clock. After the animation, show `GAME OVER - PRESS FIRE OR START` and wait for a new FIRE, up, hard drop or START, including keyboard equivalents. ESC returns to the menu even during the fill. In the demo show only `GAME OVER`, wait 150 frames after the fill and return to the menu automatically.

Holding OPTION as the XEX starts enables DEV for this run. The menu then offers levels 1–20 and the game displays `DEV`. N advances one level up to 20 and immediately prepares the well, target and speed without a bonus or fanfare. G triggers game over through a blocked spawn. Both keys are inactive outside DEV, and demo play ignores the development shortcuts.

## 8. Game screen

Use Graphics 0 / ANTIC mode 2 with the system ROM font, 40 columns by 26 rows of 8×8 pixels each. Eight blank scanlines precede the text. All positions below use zero-based text coordinates and exclude the top blank band.

| Element | Column(s) | Row(s) |
|---|---|---|
| Left and right walls | 14 and 25 | 0–23 |
| Well cells | 15–24 | 0–23 |
| Floor including corners | 14–25 | 24 |
| NEXT label | 32 | 0 |
| NEXT frame | 31–36 | 1–6 |
| NEXT interior | 32–35 | 2–5 |
| LEVEL label/value | 30 | 9/10 |
| SCORE label/value | 30 | 12/13 |
| LINES label/value | 30 | 15/16 |
| ROWS label/value | 30 | 18/19 |
| TIME label/value | 30 | 21/22 |
| MOVE / STICK | 2 / 3 | 2 / 3 |
| ROTATE / FIRE | 2 / 3 | 5 / 6 |
| DROP / DOWN | 2 / 3 | 8 / 9 |
| HARD / SPACE | 2 / 3 | 11 / 12 |
| PAUSE / P | 2 / 3 | 14 / 15 |
| MENU / ESC | 2 / 3 | 17 / 18 |
| SOUND / S | 2 / 3 | 20 / 21 |
| DEMO (demo only) | 2 | 0 |
| DEV (DEV only) | 2 | 24 |
| DIFFICULTY: label / EASY, ADVANCED or EXPERT | 10 / 22 | 25 |
| Demo / pause / level / game-over message | 1 / 6 / 7 / 4 | 25 |
| Game over in demo | 15 | 25 |

Each occupied cell is a solid 8×8 square. Use a gray text block for settled cells and colored PMG players over blank characters for the active piece and NEXT. An empty cell is a space. Draw thin frame lines with the system font. The internal codes are `$80` for a solid block, `$51` and `$45` for the top-left and top-right corners, `$5A` and `$43` for the bottom-left and bottom-right corners, `$52` for a horizontal line and `$7C` for a vertical line.

Center NEXT using the occupied bounding box of rotation 0. On each axis, offset it by `floor((4-size)/2)` from the inside edge. Use the same cell size as in the well. During normal play show `DIFFICULTY: EASY`, `DIFFICULTY: ADVANCED` or `DIFFICULTY: EXPERT` on the bottom row. Use normal video, leave a space after the colon and spell out the difficulty as in the menu and HELP. The left control strip keeps its action hints. A pause, demo, level-complete or game-over message replaces the entire bottom line while active. Restore the current difficulty when regular play resumes. Display ROWS as two digits, a slash and two target digits, LEVEL as two digits and TIME as mm:ss.

Use `$00` for the black background and `$0C` for text and settled cells. The left PMG strip uses `$B0` and the right panel `$20`. In high-resolution text, a lit pixel takes its hue from the player and its luminance from the text. The other pixels take the player's color. This gives green instructions and a warm panel. The active piece and NEXT use blank characters with PMG drawing the entire square, so the player supplies both hue and luminance.

| Type | Color | COLPM register |
|---|---|---|
| I | Turquoise | `$9A` |
| O | Yellow | `$EE` |
| T | Purple | `$48` |
| S | Green | `$B8` |
| Z | Red | `$34` |
| J | Blue | `$76` |
| L | Orange | `$1A` |

P0 is quadruple width, covering columns 1–8 and rows 1–23. P1 is quadruple width, covering columns 29–36 and rows 8–23. P2 and P3 use double width. P2 follows the active piece and P3 shows the centered NEXT. Keep PMG color off the settled cells and walls. Use single-line DMA with players ahead of the playfield. Row r starts at `16+8*r` and column c has HPOS `48+4*c`. The piece's four local columns use masks `$C0,$30,$0C,$03`. Each cell row occupies eight scanlines.

The main program prepares a 32-byte buffer for each piece. The VBI clears the previous P2 data and copies the new buffers to PMG RAM. Keep P2 visible while the AI plans and while paused. Hide it on lock. Hide P3 in EXPERT. The game display list has no display list interrupt (DLI). On entering the game screen, hide P2 and P3 before enabling PMG so the previous game's piece and NEXT cannot appear before the first draw.

In demo play, blink `DEMO` and the bottom message `DEMO PLAY - MOVE STICK OR PRESS A KEY` using inverse video. Toggle every 16 frames. The level-complete message blinks at the same rate. The demo prompt says any key. Navigation and gameplay inputs interrupt play. S changes the sound setting while the demo continues.

## 9. Title and menu graphics

Use a separate display list. Start with 24 blank scanlines. The mode 7 title is 16 scanlines high and 20 characters wide, with `TETRIS` starting at column 7. After eight blank scanlines, show the mode 6 subtitle from column 0. Leave 16 blank scanlines before the five mode 6 menu items. Separate items by eight blank scanlines. Start the item text at column 3, values at column 12 and the cursor at column 1. Follow with four mode 2 instruction rows and a separate credit line.

Set the menu background and border to `$92`, ordinary items to `$CA`, the selection to `$0E` and the subtitle to `$28`. Disable PMG. The title rainbow uses these 32 hexadecimal colors in order.

`1A,1C,2A,2C,3A,3C,4A,4C,5A,5C,6A,6C,7A,7C,8A,8C,`
`9A,9C,AA,AC,BA,BC,CA,CC,DA,DC,EA,EC,FA,FC,0A,0E`

Apply one successive color per scanline for 16 scanlines. Advance the starting palette index every two frames and wrap after 32 colors. Restore the normal color after the title.

## 10. Automatic demo

Count idle frames on the title screen and in the menu. Any held gameplay or console input resets the counter. Pressing S also resets it while keeping the title or menu open. After 750 idle frames, start a new AI-controlled game at the selected level and skill with zero score and time. Selecting DEMO in the menu starts it the same way. Check real user input before the AI step and leave immediately on a navigation or gameplay input. S toggles sound while the AI continues playing. The demo plays by the same rules as a human.

On spawn, evaluate candidate placements. The counts of distinct rotations for I,O,T,S,Z,J,L are `2,1,4,2,2,4,4`. Try X from −2 through 9. If the piece fits at Y=0, drop it straight down to the lowest valid position and temporarily add it to the board. For each column, measure the height from its first occupied cell to the floor and count its occupied cells. Compute the following values.

- `Agg` is the sum of column heights.
- `Holes` is the sum of (height − occupied cell count), the holes under blocks.
- `Bump` is the sum of absolute differences between adjacent column heights.
- `MaxH` is the tallest column.
- `FullL` is the number of full rows on the trial board.

Before scoring, subtract `10*FullL` from Agg and `FullL` from MaxH. Minimize `1000 + 3*Agg + 12*Holes + 2*Bump + 6*MaxH - 24*FullL` plus random noise from 0 to 31 per candidate. Keep the first candidate in a tie. Restore the actual board after every trial placement.

Evaluate at most one candidate per game step. Between steps, check user input and advance elapsed time. The active piece stays visible at its spawn position during the search. Start gravity after selecting a target. Always remove the trial placement before returning from a step, rendering or exiting the demo. Preserve the rotation and X under evaluation across rendering and input reads. Four rotations yield at most 48 candidates, including invalid starting positions.

After the search, set the AI action counter to 14. On a step with a nonzero counter, decrement it and skip the action. At zero, make one move and reset the counter to a random value from 6–9. Rotate toward the target first, then move horizontally. On reaching the target, randomly choose a hard drop or continuous down input. Gravity runs throughout this waiting and movement phase, and stays suspended during the preceding search. The AI does not plan complex routes under overhangs and may fail to reach the selected target. It is intentionally an imperfect player whose survival time depends on chance.

## 11. Sound and technical requirements

Start the XEX with sound on. A new S press toggles sound on every screen. Keep the chosen setting through level changes, demos and new games. On mute, immediately silence all four POKEY channels, discard the active effects and suppress both new effects and the level-bonus beep. Suppress the Atari OS key click while muted and restore its previous setting on unmute. The game and score continue on schedule. After unmuting, play newly triggered effects and future count-up ticks without replaying discarded effects. The effects and tones described below assume sound is on.

Use four 8-bit POKEY channels with `AUDCTL=0` and `SKCTL=3`. Appendix D lists the `(AUDF,AUDC,length)` triples for each effect. A new effect replaces the previous effect on the same channel. Other channels continue. Start the two fanfare sequences together on channels 2 and 3, numbered from zero.

Run the sequencer once per VBI. If an active channel's counter is nonzero, decrement it. At zero, read the next triple, write AUDF and AUDC and set the counter to its length. A zero length ends the effect and silences the channel. The interval until the next register write is `length+1` VBI ticks. The lengths are not milliseconds. Silence every channel on leaving the game.

Play MOVE after a successful horizontal move, ROT after a successful rotation, NOROT after a rejected rotation and SOFT after a successful soft drop. Play DROP when a piece locks without completing any rows. Use LINE/TETRIS on detecting full rows, FANF1/FANF2 at level completion, OVER at game over, MENU for menu movement or value changes, SELECT for confirmation and PAUSE when toggling pause.

With sound enabled, the main loop drives the level-bonus beep directly on channel 0 with AUDF=`$21`, AUDC=`$A8` (approximately 930 Hz on PAL). Play one frame of tone every third active frame, with two frames of silence between. Silence the channel when the final bonus points are awarded, on pause and on returning to the menu. This beep operates independently of the Appendix D sequences.

For an equivalent native implementation, reserve zero page for pointers and temporary values. Reserve RAM for three 10×24 arrays holding settled cells, the composited image and the previous image. The reference uses zero page `$80–$92`, code and data from `$2000` to below `$5000`, PMG at `$5000–$57FF`, the game screen at `$6000–$640F` (cleared through `$64FF`), the menu at `$6A00–$6BFF`, display lists at `$7000`/`$7100` and the ROM font at `$E000–$E3FF`. Other addresses are valid if the regions do not overlap and behavior is preserved.

Install the VBI through VVBLKI and exit through XITVBV. Install the DLI through VDSLST, restore its registers and return with RTI. Clear the decimal flag before arithmetic in the interrupt handlers so BCD operations cannot corrupt them. Synchronize game steps with the VBI. Each frame, the VBI sets the display list and colors to maintain the correct picture with the OS running. Switch the display list and DLI mode together on screen changes. Each new game must initialize its state independently of prior RAM contents. The sound interrupt must preserve the main program's workspace. The reference has a private zero-page pointer `SndRead` and saves the original channel number on the stack. Sharing general pointers or temporaries requires saving and restoring them.

Avoid rewriting a stable image each frame. Mark the board and individual values dirty when their data change. Update messages and the banner when their content or blink phase changes. Force a complete redraw on entering the game screen. The prepared layout and tables assume a 10×24 well. Check these assumptions and the 8-bit index range with assembler assertions.

The build must stop on the first failure and return a nonzero exit code. The reference `make.bat` assembles the game XEX and its labels. `design/make.bat` separately assembles the four prototypes. Both scripts work when launched from another working directory.

## 12. Acceptance scenarios

Use these scenarios to verify a new implementation. `tools/test_game.py` checks game states and the rendered well and saves screen images. `tools/audit_tetris.py` adds targeted assertions for rules, interrupts, sound data and DEV. `tools/test_build.py` checks build control flow. `tools/test_piece_pm.py` checks P2/P3, `tools/test_ui.py` checks HELP, blinking and scoring, and `tools/test_irq.py` checks HELP under frequent VBIs. Check actual POKEY sound and the full picture separately in a full emulator or on Atari hardware. `tools/test_spec.py` compares the specification data (Appendices A–F, keyboard mappings, piece colors, rainbow and beep) with the reference implementation.

| ID | Setup and action | Expected result |
|---|---|---|
| A01 | Start the XEX and confirm the title screen | The menu has five items and shows level 01/EASY. The same press cannot start a game immediately. |
| A02 | Navigate the menu and change both values across their limits | Level cycles through 1–15 and skill through EASY/ADVANCED/EXPERT. START always begins a game. |
| A03 | Open HELP, advance through its pages and try ESC on each | Two readable pages with PMG disabled. The second covers scoring. Return to the menu with HELP selected. |
| A04 | Start EASY | All 10×24 settled cells are empty. The active piece and NEXT are visible. ROWS reads 00/05 and LINES is zero. |
| A05 | Try pieces near walls, the floor and obstacles | No occupied cell crosses a boundary or overlaps another. Rotation tries its horizontal offsets in the specified order. Spawn is valid. |
| A06 | Hold a horizontal direction and down, then spawn the next piece | Horizontal autorepeat follows its specified timing. Soft drop starts only after the new piece has seen down released. The previous piece's fast drop does not carry over. |
| A07 | Hard drop in an empty well | Reach the lowest valid position, lock immediately and add 2 × distance to the score. |
| A08 | Prepare separate cases with 1, 2, 3 and 4 full rows | The rows flash for 24 frames, the remaining rows settle correctly, the score increases by 40/100/300/1200 × level and both row counters agree with the clear. |
| A09 | On level 1 with ROWS=4, complete one row | Award 1000 in addition to the line score. After the sequence, level is 2, ROWS is 00/07 and the gravity interval is 36. |
| A10 | Complete level 20 | Level 20 restarts with ROWS 00/20 and gravity interval 2. Score and time continue. |
| A11 | Start ADVANCED and EXPERT on the same level | Both have the same starting structure. EXPERT also hides the NEXT frame and label. |
| A12 | Verify every structure and levels 13–20 | The structures match Appendix B. Levels above 12 cycle through patterns 7–12 and place the filler row at the bottom. |
| A13 | Press P/START during a fall, wait and resume. Try ESC while paused. | The piece and clock stay still during pause and resume from the same state. ESC returns to the menu. |
| A14 | Block a spawn | Game over fills from the bottom upward and stops the clock. Confirmation after the fill returns to the menu. |
| A15 | Leave the title or menu idle for 750 frames | A labeled demo begins. The AI makes normal moves and a mapped input ends it. |
| A16 | Press an unmapped key in the demo, then Space | The first key leaves the demo running. Space ends it. |
| A17 | Start with and without OPTION, then try N and G | DEV enables levels 1–20 and the shortcuts. Normal play ignores N and G. |
| A18 | Repeatedly start a game, leave by ESC or game over, then start again | Graphics stay correct. Each game starts with a fresh board, score and timers. A press never carries across screens. |
| A19 | Capture each screen | Positions, colors, NEXT scale, hidden NEXT in EXPERT and all 26 rows match the specification. |
| A20 | Trigger every sound, including both fanfare voices together | Channels and triples match. Sounds overlap according to channel and produce the expected audible result in a full emulator or on Atari hardware. |
| A21 | Interrupt a text write with VBI while sound is active. Vary the VBI phase. | Writes reach screen memory. Code and tables stay intact. The main loop's workspace and registers are restored. |
| A22 | Press ESC for three frames during AI planning | Return to the menu. Board is restored before abandoning the candidate. |
| A23 | Pause during the fanfare, wait and resume | The level, countdown and bonus hold steady, the count-up is silent and PAUSED blinks every 32 frames. The sequence completes after resuming. |
| A24 | Force each game and prototype assembly invocation to fail in turn | Return a nonzero exit code and stop assembling after the failure. The game's make.bat assembles only the game. |
| A25 | Repeatedly render an unchanged game state | No writes reach the text screen. Changing a piece, score or message updates the corresponding area, while the VBI continues servicing PMG. |
| A26 | Exercise all seven types and 28 rotations through movement, falling, locking and AI planning | The active piece and NEXT have the correct shape and color. The well has no gray stripe. Locked cells appear gray. |
| A27 | Observe the line and level bonuses | A 40-point line pays out on frames 6/12/18/24 without count-up beeps. The level bonus finishes after 48 frames, beeping every third frame. |
| A28 | Select DEMO in the menu, including by pressing up from START GAME, and confirm with FIRE | The demo uses the selected level and skill. The confirming press cannot end it. A later gameplay input returns to the menu with START GAME selected. |
| A29 | Toggle S on the title screen, in HELP, during the demo and during play. Hold the key, pause, complete a level and start a new game. | One press changes sound once, keeps the current screen open and silences active effects, new effects and count-up tones. Scoring and timing follow their normal rules. New games retain the setting. Unmuting restores new sound events and the previous OS key-click setting. |
| A30 | Start a game at each skill. Pause and resume, complete a level, then inspect the demo and game-over screens. | Normal play shows the full difficulty on row 25, with the label at column 10 and the name at column 22. Each temporary message occupies the line on its own. Resuming normal play restores the current difficulty. |

When stepping tests, count VBIs separately from image capture. The reference harness advances one additional frame in `screenshot()`. Control the test random generator with a seed or a supplied sequence. Check layout in individual images. When building a contact sheet, size the cells for the tallest screen so the shorter menu cannot cause game images to be cropped.

## 13. Where requirements come from

| Subject | Routines or data in the reference `tetris.asm` |
|---|---|
| Title, menu and HELP | TitleScreen, MenuScreen, DrawMenuItems, HelpScreen, HelpTab |
| Input | ReadInputs, KeyMapCode/KeyMapBit, KEY_S, ToggleSound, WaitRelease |
| Pieces and movement | PieceTab, RandomPiece, StSpawn, StFall, Fits, TryRotate, HardDrop |
| Rows and scoring | LockPiece, FindFull, StClear, RemoveFullRows, ScoreLines, AddScore |
| Levels and structures | StartLevel, FillPattern, LevelDoneSeq, SpeedTab, TargetTab, Pat1–Pat12 |
| Pause, time and DEV | start, FrameStep, GameOverSeq |
| Graphics | SetGameScreen, DrawNext, DrawValues, InitPMG, Vbi, Dli, GameDL, MenuDL |
| Demo | IdleTick, StPlan, AiPlan, AiPlanStep, Evaluate, AiStep |
| Sound | SoundMuted, SilenceAll, PlaySfx, SoundTick, ScoreTick, SfxChan, Sd* |

The appendices reproduce the data from these tables and form part of the specification. Update them together with the text whenever the source tables change.

## Appendix A. Piece shapes

Each entry gives four `(dx,dy)` offsets relative to the piece origin. Rotations cycle 0→1→2→3→0. Preserve the different offsets within the local grid for geometrically similar rotations of I, S and Z. Rotating O does not change its appearance.

| Type | Rotation 0 | Rotation 1 | Rotation 2 | Rotation 3 |
|---|---|---|---|---|
| I | `(0,1) (1,1) (2,1) (3,1)` | `(2,0) (2,1) (2,2) (2,3)` | `(0,2) (1,2) (2,2) (3,2)` | `(1,0) (1,1) (1,2) (1,3)` |
| O | `(1,0) (2,0) (1,1) (2,1)` | `(1,0) (2,0) (1,1) (2,1)` | `(1,0) (2,0) (1,1) (2,1)` | `(1,0) (2,0) (1,1) (2,1)` |
| T | `(0,1) (1,1) (2,1) (1,0)` | `(1,0) (1,1) (1,2) (2,1)` | `(0,1) (1,1) (2,1) (1,2)` | `(1,0) (1,1) (1,2) (0,1)` |
| S | `(1,0) (2,0) (0,1) (1,1)` | `(1,0) (1,1) (2,1) (2,2)` | `(1,1) (2,1) (0,2) (1,2)` | `(0,0) (0,1) (1,1) (1,2)` |
| Z | `(0,0) (1,0) (1,1) (2,1)` | `(2,0) (1,1) (2,1) (1,2)` | `(0,1) (1,1) (1,2) (2,2)` | `(1,0) (0,1) (1,1) (0,2)` |
| J | `(0,0) (0,1) (1,1) (2,1)` | `(1,0) (2,0) (1,1) (1,2)` | `(0,1) (1,1) (2,1) (2,2)` | `(1,0) (1,1) (0,2) (1,2)` |
| L | `(2,0) (0,1) (1,1) (2,1)` | `(1,0) (1,1) (1,2) (2,2)` | `(0,1) (1,1) (2,1) (0,2)` | `(0,0) (1,0) (1,1) (1,2)` |

## Appendix B. Starting structures

`#` marks an occupied cell and `.` an empty one. Read each block top to bottom. Place its last row on the floor, or directly above the filler row in levels 13–20. All cells above the block are empty. These data apply to ADVANCED and EXPERT.

### Pattern 1 (1 row)

```text
.#......#.
```

### Pattern 2 (4 rows)

```text
#........#
#........#
##......##
###....###
```

### Pattern 3 (6 rows)

```text
....##....
..........
#........#
##......##
###....###
####..####
```

### Pattern 4 (6 rows)

```text
..#....#..
.##....##.
###....###
#.#....#.#
#........#
###.##.###
```

### Pattern 5 (7 rows)

```text
##......##
#........#
#..####..#
#..#..#..#
#..####..#
#........#
####..####
```

### Pattern 6 (8 rows)

```text
.#......#.
.#......#.
.#..##..#.
.#..##..#.
.#......#.
##......##
##.####.##
##.#..#.##
```

### Pattern 7 (8 rows)

```text
###....###
..#....#..
..........
.###..###.
.#......#.
.#......#.
##..##..##
#...##...#
```

### Pattern 8 (9 rows)

```text
#........#
#.##..##.#
#.#....#.#
#........#
#.######.#
#........#
##.#..#.##
#..#..#..#
#.##..##.#
```

### Pattern 9 (10 rows)

```text
....##....
....##....
.#......#.
.##....##.
.##.##.##.
.##....##.
.#......#.
##......##
#.#.##.#.#
#.#....#.#
```

### Pattern 10 (11 rows)

```text
#.#....#.#
###....###
..........
.########.
.#......#.
.#.####.#.
.#......#.
.########.
..........
##.#..#.##
#..#..#..#
```

### Pattern 11 (12 rows)

```text
#........#
##......##
#.#....#.#
#..#..#..#
#...##...#
#..#..#..#
#.#....#.#
##......##
#........#
#.######.#
#........#
###.##.###
```

### Pattern 12 (14 rows)

```text
.#.#..#.#.
.#.#..#.#.
.#.#..#.#.
.###..###.
..........
########..
..........
..########
..........
##.####.##
#..#..#..#
#.##..##.#
#........#
###.##.###
```

Filler row for levels 13–20

```text
#.##.###.#
```

The reference code also defines `FillerB = ##.#.#.##.` to alternate between multiple filler rows. With a maximum level of 20, the second filler row is never used.

## Appendix C. Speeds and targets

| Level | Frames per row | Seconds per row at 50 Hz | Row target | ADVANCED/EXPERT pattern | Filler rows |
|---|---:|---:|---:|---:|---:|
| 1 | 40 | 0.80 | 5 | 1 | 0 |
| 2 | 36 | 0.72 | 7 | 2 | 0 |
| 3 | 32 | 0.64 | 9 | 3 | 0 |
| 4 | 28 | 0.56 | 11 | 4 | 0 |
| 5 | 24 | 0.48 | 12 | 5 | 0 |
| 6 | 20 | 0.40 | 13 | 6 | 0 |
| 7 | 17 | 0.34 | 14 | 7 | 0 |
| 8 | 14 | 0.28 | 15 | 8 | 0 |
| 9 | 12 | 0.24 | 16 | 9 | 0 |
| 10 | 10 | 0.20 | 17 | 10 | 0 |
| 11 | 8 | 0.16 | 18 | 11 | 0 |
| 12 | 7 | 0.14 | 18 | 12 | 0 |
| 13 | 6 | 0.12 | 19 | 7 | 1 |
| 14 | 5 | 0.10 | 19 | 8 | 1 |
| 15 | 4 | 0.08 | 20 | 9 | 1 |
| 16 | 4 | 0.08 | 20 | 10 | 1 |
| 17 | 3 | 0.06 | 20 | 11 | 1 |
| 18 | 3 | 0.06 | 20 | 12 | 1 |
| 19 | 2 | 0.04 | 20 | 7 | 1 |
| 20 | 2 | 0.04 | 20 | 8 | 1 |

## Appendix D. Sound sequences

Channels 0–3 correspond to POKEY AUDF1/AUDC1 through AUDF4/AUDC4. In each `AUDF/AUDC/length` triple, register values are hexadecimal and length is decimal. Every sequence ends with `0/0/0`, omitted from the table. Section 11 specifies the counter timing.

| Effect | Channel | Triples in playback order |
|---|---:|---|
| MOVE | 0 | `$40/$A4/2` |
| ROT | 0 | `$30/$A6/2, $20/$A6/2` |
| DROP | 1 | `$60/$88/2, $FF/$86/3, $FF/$83/3` |
| SOFT | 1 | `$70/$A2/1` |
| LINE | 2 | `$60/$A8/3, $50/$A8/3, $40/$A8/3, $30/$A8/3, $20/$AA/5` |
| TETRIS | 2 | `$60/$AA/3, $48/$AA/3, $40/$AA/3, $30/$AA/3, $24/$AA/3, $1E/$AC/4, $18/$AC/8` |
| FANF1 | 2 | `$3C/$A8/8, $2F/$A8/8, $28/$A8/8, $1D/$AA/6, $28/$A6/4, $1D/$AC/24, $1D/$A6/10, $1D/$A3/10` |
| FANF2 | 3 | `$79/$A6/8, $5F/$A6/8, $50/$A6/8, $3C/$A8/6, $50/$A4/4, $3C/$A8/24, $3C/$A4/10, $3C/$A2/10` |
| OVER | 2 | `$28/$A8/10, $2F/$A8/10, $3C/$A8/10, $50/$A8/10, $79/$AA/25, $FF/$88/10, $FF/$85/10, $FF/$82/10` |
| MENU | 0 | `$28/$A4/1, $20/$A4/1` |
| SELECT | 0 | `$20/$A6/3, $10/$A8/5` |
| PAUSE | 1 | `$40/$A6/3, $60/$A6/3` |
| NOROT | 0 | `$80/$C4/3` |

## Appendix E. HELP text and positions

Coordinates are zero-based row/column pairs in the 26×40 text grid. Preserve indentation. ANY KEY refers to the navigation and gameplay inputs in section 3. S keeps the current page open. ESC returns to the menu from either page.

### Page 1 – Controls

| Row | Column | Text |
|---:|---:|---|
| 1 | 13 | `TETRIS - HELP` |
| 3 | 1 | `SKILL` |
| 4 | 1 | `EASY     EMPTY WELL, NEXT PIECE SHOWN` |
| 5 | 1 | `ADVANCED OBSTACLES IN THE WELL AT THE` |
| 6 | 1 | `         START OF EVERY LEVEL` |
| 7 | 1 | `EXPERT   OBSTACLES AND NO NEXT PIECE` |
| 9 | 1 | `LEVELS` |
| 10 | 1 | `EACH LEVEL HAS A ROW TARGET (ROWS X/Y)` |
| 11 | 1 | `AND A FALLING SPEED. CLEAR THE TARGET` |
| 12 | 1 | `TO ADVANCE. THE GAME ENDS WHEN A NEW` |
| 13 | 1 | `PIECE CANNOT ENTER THE WELL.` |
| 15 | 1 | `CONTROLS` |
| 16 | 1 | `STICK OR ARROWS    MOVE LEFT / RIGHT` |
| 17 | 1 | `FIRE, UP, Z, X     ROTATE` |
| 18 | 1 | `DOWN               SOFT DROP` |
| 19 | 1 | `SPACE              HARD DROP` |
| 20 | 1 | `P OR START         PAUSE` |
| 21 | 1 | `ESC                ABANDON GAME` |
| 22 | 1 | `SELECT / OPTION    LEVEL / SKILL (MENU)` |
| 23 | 1 | `S                  SOUND ON / OFF` |
| 24 | 2 | `ANY KEY = NEXT PAGE     ESC = MENU` |

### Page 2 – Scoring

| Row | Column | Text |
|---:|---:|---|
| 1 | 12 | `TETRIS - SCORING` |
| 3 | 1 | `ROWS CLEARED AT ONCE     POINTS` |
| 4 | 1 | `1 ROW                 40 X LEVEL` |
| 5 | 1 | `2 ROWS               100 X LEVEL` |
| 6 | 1 | `3 ROWS               300 X LEVEL` |
| 7 | 1 | `4 ROWS (TETRIS)     1200 X LEVEL` |
| 9 | 1 | `THE MORE ROWS YOU CLEAR WITH ONE` |
| 10 | 1 | `PIECE, THE MORE EACH ROW IS WORTH.` |
| 12 | 1 | `SOFT DROP (DOWN)       1 PER CELL` |
| 13 | 1 | `HARD DROP (SPACE)      2 PER CELL` |
| 14 | 1 | `LEVEL COMPLETE       1000 X LEVEL` |
| 16 | 1 | `LEVEL` |
| 17 | 1 | `EACH LEVEL FALLS FASTER AND NEEDS` |
| 18 | 1 | `MORE ROWS (SEE ROWS X/Y). A HIGHER` |
| 19 | 1 | `START LEVEL MEANS MORE POINTS.` |
| 24 | 2 | `ANY KEY = BACK TO MENU` |

## Appendix F. Title and menu text

The four bottom text rows on the title screen use the following strings in order, at starting columns 5, 1, 2 and 5 in mode 2.

- `CLASSIC TETRIS FOR ATARI XL/XE`
- `CLEAR THE ROW TARGET TO FINISH A LEVEL`
- `ADVANCED: OBSTACLES  EXPERT: NO NEXT`
- `WAIT A WHILE TO WATCH THE DEMO`

The menu displays the following three bottom rows from column 1 and leaves the fourth row blank.

- `STICK/ARROWS MOVE     FIRE/UP/Z ROTATE`
- `DOWN SOFT DROP        SPACE HARD DROP`
- `SELECT LEVEL   OPTION SKILL   ESC MENU`

The title and menu show the credit at column 5 after eight blank scanlines.

`(C) 2026 BYPS - MADS ASSEMBLER`.
