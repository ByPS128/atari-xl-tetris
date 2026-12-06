# Reviewing Tetris and merging fixes into the color game

September 11, 2026

## Change

The review of the Tetris source produced fixes that were merged into the latest color version. Work took place on the [`feature/tetris-current-review-fixes` branch](https://github.com/ByPS128/atari-asm-apps/tree/a7823529f645e385efc45d87296252728da25fb7/src/tetris), which combined `origin/main` at [`199b92c`](https://github.com/ByPS128/atari-asm-apps/commit/199b92cefe348874cbf33f45371dc964405347d7) with the fixes at [`ebe0654`](https://github.com/ByPS128/atari-asm-apps/commit/ebe0654df0e0fef1b741f76d77d02671cb4ce945) in merge [`a782352`](https://github.com/ByPS128/atari-asm-apps/commit/a7823529f645e385efc45d87296252728da25fb7). Merge [`711a9fe`](https://github.com/ByPS128/atari-asm-apps/commit/711a9fe9c64e24e3a18ac68d848e2165471fd2d8) brought the result into `main`. It preserved the color game, the newer HELP screens and animated scoring. The game already had the ported Graphics 0 layout and the new level model. On this date README, HANDOFF, CLAUDE and SPEC were checked against `tetris.asm` and described the merged version.

### Why the first fixes appeared to restore the older look

The previous fixes started from local `main` at [`92c29b3`](https://github.com/ByPS128/atari-asm-apps/commit/92c29b3f59cf96ba6ceaaef8a453b54204af0f69) without checking the remote branch. After `git fetch origin`, local `main` was two commits ahead (Snake fixes) and 17 behind `origin/main`. The review therefore started from the old gray game. The Tetris tree at [`199b92c`](https://github.com/ByPS128/atari-asm-apps/commit/199b92cefe348874cbf33f45371dc964405347d7) matched the last color branch at [`5bb129b`](https://github.com/ByPS128/atari-asm-apps/commit/5bb129bf985b447524cc11b889351124035c4739), confirming the merge had preserved color. The earlier audit also reported a HELP crash as a new finding in the current game. A later commit in the history had already fixed it. The maintenance guide consequently began requiring a branch and upstream check before starting repairs.

| Feature preserved in the original history | Original commit |
|---|---|
| HELP crash fix using private zero-page workspace for VBI sound | [`418507b`](https://github.com/ByPS128/atari-asm-apps/commit/418507b4a0c6e2867946ca09ade2d9487c419be3) |
| Colored active piece and NEXT via P2/P3 | [`bd223f2`](https://github.com/ByPS128/atari-asm-apps/commit/bd223f249f063bc0afd20c2ea8e3471437faa4f5) |
| Copy P2/P3 data into PMG RAM during VBI | [`043652f`](https://github.com/ByPS128/atari-asm-apps/commit/043652faf65d56ad7b529e4619ae49f9148bf44c) |
| PAUSED toggles every 32 frames | [`ab1fdac`](https://github.com/ByPS128/atari-asm-apps/commit/ab1fdacb606acdd791716437b2da8d70d5a5d0ce) |
| Saturated colors through blank text cells and full PMG luminance | [`6b83d21`](https://github.com/ByPS128/atari-asm-apps/commit/6b83d21a652c883bc6d1e652fe5439a2686169ca) |
| Two HELP pages, with scoring on the second | [`19a33e3`](https://github.com/ByPS128/atari-asm-apps/commit/19a33e37229705b66ce718e944c2c93e24caafb8) |
| Gradual count-up of points for cleared rows | [`a8b3c2b`](https://github.com/ByPS128/atari-asm-apps/commit/a8b3c2b463376f8cfb285e9f57a7bcbee9ca8846) |
| Gradual count-up of the level bonus | [`fba79b7`](https://github.com/ByPS128/atari-asm-apps/commit/fba79b7a04dbeda23989bd2f65a4683a07af1818) |
| Level beep with one frame of tone and two of silence | [`853126f`](https://github.com/ByPS128/atari-asm-apps/commit/853126f981d38b2bcc49eb7580732866d485c27a) |
| Standalone prototypes and their build in `design/` | [`5bb129b`](https://github.com/ByPS128/atari-asm-apps/commit/5bb129bf985b447524cc11b889351124035c4739) |

At the time, the `tools/DefaultPAL.pal` palette was unchanged. `PieceCol` retained the values `$9A,$EE,$48,$B8,$34,$76,$1A`.

## Implementation decisions

| Area | Implementation at delivery | Verification |
|---|---|---|
| VBI workspace | Consolidated two independently developed fixes into one private `SndRead` pointer and saved the channel on the stack | Text during VBI, registers and zero page, 13 sound sequences and `test_irq` |
| Long-running AI search | `AiPlanStep` evaluates at most one candidate and input is read between steps | Brief ESC press, no more than 48 candidates and restoration of `Board` |
| Pausing during level completion | Freeze the countdown and animated bonus and silence the beep. Game over ignores pause. | Pause for 160 frames and then finish the level |
| Rendering cost | `BoardDirty` and `ValuesDirty` plus caches for the message and banner | An unchanged `RenderGame` took 22 instructions and wrote nothing to text memory |
| Colored pieces and caching | Rebuild `PcBuf` whenever the board changes. Show P2 in both `ST_FALL` and `ST_PLAN`. | All 28 rotations, seven colors, NEXT, locking and EXPERT |
| Pause blinking and caching | Include bit `$20` in the message cache key for PAUSED and `$10` for DEMO and level messages | PAUSED alternates between normal and inverse video every 32 frames |
| Animated score and caching | Run `ScoreTick` on each active flashing step. `ScoreLines` invalidates the panel. | Increments arrive at the exact intervals, the line count is correct and the score reaches its exact total |
| Build | Build the game with `make.bat` and four prototypes with `design/make.bat`. Both stop at the first failure. | Five tests covered failure of each of the five assemblies and paths containing spaces |
| Difficulty name overran P0 | Use ADV. on the game screen and retain ADVANCED in the menu and HELP | The ADVANCED screenshot showed the full in-game label inside the green stripe |

The merge also preserved the common code for clearing menu items, the removal of dead data and assertions for dimensions and the memory boundary. On an empty board the longest AI search step took 5,697 instructions. The total search workload changed little. After abbreviating the difficulty name, the XEX was 10,683 bytes. These measurements counted executed instructions. Atari cycle timing was outside their scope. VBI continues servicing PMG even while the text display stays unchanged.

## Verification

- Built the game and all four prototypes with MADS.
- `test_game.py` exercised the menu, both HELP pages, three difficulties, row clearing, level completion, pause, ESC, game over and demo. It checked game states and compared the on-screen well with `Board`.
- `test_piece_pm.py` checked P2/P3 data and registers, all seven colors and 28 rotations, NEXT centering, movement, rotation, falling, locking, `ST_PLAN` and hidden P3 in EXPERT.
- `test_ui.py` checked the 32-frame PAUSED blink, HELP and scoring, the 24-frame row count-up, the 48-frame level bonus and a beep every three frames.
- `test_irq.py` issued frequent VBIs during HELP drawing and verified intact text and a successful return.
- `audit_tetris.py` exercised 10,976 boundary collisions, 120 row clears against a reference, 60 combinations of structures, difficulty and level, 100 conversions and 80 animated score awards with valid BCD after every frame. It also checked sound/VBI, memory, AI, DEV and pause. It reported `detected_issues: []` and exited with code 0.
- `test_build.py` exercised success and failure for both build scripts.
- Inspected screenshots of the game and all seven piece colors using the original DefaultPAL palette, ran `git diff --check` and compared changes against `origin/main` as it stood at delivery.

The harness modeled part of the CPU and graphics hardware and checked POKEY writes for sound. Verification at delivery did not include listening tests or timing measurements on a real Atari or in Altirra.

## References

All revisions and branch snapshots below belong to [atari-asm-apps](https://github.com/ByPS128/atari-asm-apps).

- [`61b7820`](https://github.com/ByPS128/atari-asm-apps/commit/61b7820c4e30ec2b60658006a748567ba6bc7509) described the baseline and reproduced the findings. [`ebe0654`](https://github.com/ByPS128/atari-asm-apps/commit/ebe0654df0e0fef1b741f76d77d02671cb4ce945) added fixes and regressions, [`a782352`](https://github.com/ByPS128/atari-asm-apps/commit/a7823529f645e385efc45d87296252728da25fb7) merged them with the color game, [`cf9e88e`](https://github.com/ByPS128/atari-asm-apps/commit/cf9e88e32b90841e3b1410518013da630dc0e362) introduced the ADV. abbreviation, [`d9907b8`](https://github.com/ByPS128/atari-asm-apps/commit/d9907b8c1e3a1ca51ac3a370b144531d9a522449) documented ignored artifacts and the recovery procedure, and [`711a9fe`](https://github.com/ByPS128/atari-asm-apps/commit/711a9fe9c64e24e3a18ac68d848e2165471fd2d8) merged the result into `main`.
- The [`feature/tetris-review-fixes` backup](https://github.com/ByPS128/atari-asm-apps/tree/ebe0654df0e0fef1b741f76d77d02671cb4ce945/src/tetris) at [`ebe0654`](https://github.com/ByPS128/atari-asm-apps/commit/ebe0654df0e0fef1b741f76d77d02671cb4ce945) held the fixes applied to the older gray game.
- The last color game before the review was [`199b92c`](https://github.com/ByPS128/atari-asm-apps/commit/199b92cefe348874cbf33f45371dc964405347d7), also present in the tree at [`5bb129b`](https://github.com/ByPS128/atari-asm-apps/commit/5bb129bf985b447524cc11b889351124035c4739). To inspect that baseline separately, first save outstanding work in a checkout of the original repository. Run `git switch -c feature/tetris-colored-baseline 199b92c` there and build from `src/tetris` with `./make.bat`.
- The original local `main` was [`92c29b3`](https://github.com/ByPS128/atari-asm-apps/commit/92c29b3f59cf96ba6ceaaef8a453b54204af0f69).
