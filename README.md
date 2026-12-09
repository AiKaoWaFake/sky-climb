# Sky Climb: Doodle Jump reimagined (CPE222 final project)

**[Read the full project report (PDF)](docs/SkyClimb_Final_Report.pdf)**

A Doodle Jump-style vertical climbing game written entirely in Verilog for the **Digilent Nexys A7-100T** with VGA output (640x480 @ 60 Hz). No soft processor.

## Flow
Main Menu -> **New Game** -> Solo / Multiplayer -> (player count 2-5) -> name entry for each player -> gameplay.
- **Solo** is the default. A blank name becomes `PLAYER 1`; multiplayer blanks become `PLAYER 1..5`. Names are max 10 characters.
- **Multiplayer:** players take turns, Player 1 first. After a death the game waits on the death screen; BTNC starts the next player's turn and the order loops forever. Each player keeps name and accumulated score; the game resets for every turn.
- **Solo:** only Player 1 plays; after dying BTNC restarts (no player switching).
- **Pause** (BTNU) -> Continue or Main Menu. **Resume** (main menu) restarts gameplay from **Player 1** and keeps all names and scores (the in-progress run is banked into the score). **New Game** clears names and scores.
- The scoreboard (pause and game-over screens) shows only active players, highest score first; ties keep the lower player ID first. Scores accumulate across turns.

## Controls
| Input | Menus / name entry | Gameplay |
|---|---|---|
| BTNU / BTND / BTNL / BTNR | Move cursor / change count | BTNL/BTNR backup steering, BTNU pause, BTND re-zero tilt (it also auto-zeroes at the start of every turn) |
| BTNC | Select / type letter / OK | (restart after death in solo) |
| **Tilt the board** (ADXL362) | - | Move left / right, speed follows the tilt (screen wraps around) |
| SW0 | - | Flip the tilt direction if left/right feel reversed |
| SW1 | - | Tilt axis: 0 = sensor X, 1 = sensor Y (use the one that matches how you tilt the board) |
| SW2 | - | Debug: LEDs show the raw accelerometer Y (left 8) and X (right 8) in binary |
| CPU RESET | Reset everything (also clears names, scores and high score) | |

Name entry is a Game Boy-style grid (A-Z, 0-9, `.`, `-`, DEL, OK) with a movable cursor.
7-segment display: left 4 digits = best run, right 4 digits = current run score.
LEDs: `[6:0]` active effects (boost, spring, jetpack, parachute, shield, star, x2), `[7]` wind warning, `[8]` event warning, `[9]` hazard warning (flashing), `[15:10]` HP in half-hearts.

## Features
- 3 HP (half-hearts), instant death if you fall, high score, menu / pause / death screens
- 5 stages in random order (never the same twice): Grassland, Clouds (moving + breakable platforms), Space (random low/high gravity), Stormy (wind gusts), Glacier (slippery + falling ice shards)
- 9 power-ups: HP potion (+0.5), heart container (+1), jump boost, spring shoes, jetpack, parachute, shield, invincibility star, score x2
- 7 rare events with a warning and cooldown: fog, alien lasers, bird flock (teleports you up/down), meteor shower, earthquake, reversed controls, bonus rain
- Difficulty grows with the score (`src/difficulty.v`): platforms thin out from 800 points (every gap stays below the lowest jump height), hazards spawn faster with shorter warnings, and events can stack (2 from 1500, 3 from 2500)
- Power-ups are rare (1 in 32 platforms) and show as icons under the hearts; falling hazards flash a danger sign first
- All graphics (player, platforms, items, hazards, icons, stage backgrounds) are PNG files converted to ROM contents, so they can be redrawn without touching the Verilog

## Build (Vivado, Nexys A7-100T = xc7a100tcsg324-1)
**GUI:** open Vivado, Tools > Run Tcl Script... > `scripts/build.tcl`. It creates the project in `project/` with every source, memory file, constraint and testbench already set up; then click Generate Bitstream.

**Batch (builds the bitstream too):**
```
vivado -mode batch -source scripts/create_project.tcl
```
or create a project manually, add `src/*.v` and `constraints/nexys_a7_100t.xdc`, set `top` as the top module, then generate the bitstream and program the board. Connect a VGA monitor to the board's VGA port.
The XDC pins (including the ADXL362 on E15/F14/F15/D15) match the Digilent Nexys A7-100T master XDC.

## Sprites
See `docs/SPRITES.md` (PNG -> `.mem` with `python tools/png2mem.py`) and `docs/POWERUPS.md` (power-up audit). Add the `mem/*.mem` files to the Vivado project as Design Sources.

## Simulation (Icarus Verilog)
```
cd sim && ./run_tests.sh
```
- `tb_directed.v`: damage / invincibility blink / shield, item pickups, jetpack, glacier sliding, wind, pause
- `tb_core.v`: a bot plays 30000 frames (checks for X values and restart; all events and most hazards appear)
- `tb_progress.v`: difficulty scaling (score thresholds, platform gaps at three levels, event stacking limits, spawn rates)
- `tb_session.v`: 42 checks of the whole menu/multiplayer flow (names, DEL, 10-char limit, rotation, banking, ranking with ties, pause/resume, new game)
- `tb_accel.v`: ADXL362 behavioural model checks the SPI reads of both axes, the filtered tilt, dead zone, clamp, calibration, invert and axis select
- `tb_render.v`, `tb_sprites.v`, `tb_screens.v`: render the full top level to `.ppm` frames (menu, play, pause, all sprites; examples in `docs/`)

## Module overview (`src/`)
| Module | Purpose |
|---|---|
| `top` | Board I/O, wiring, LED mapping |
| `clock_gen`, `vga_sync` | 25 MHz pixel enable, VGA timing, 60 Hz `frame_tick` |
| `input_debounce` | Synchronizer + debounce + edge pulse |
| `accel_spi`, `tilt_ctrl` | ADXL362 SPI reader (1 MHz SPI, alternately reads X and Y) and tilt to target speed (low-pass filter, dead zone, auto-zero, invert) |
| `session_ctrl` | MENU / MODE / COUNT / NAME / PLAY / PAUSE / DEAD, turn rotation, gated `game_tick` (pause freezes the game) |
| `player_data`, `scoreboard` | Shared names (5 x 10 chars) and banked scores; live totals, ranking (ties -> lower ID), BCD rows |
| `lfsr_rng` | 32-bit LFSR random numbers |
| `stage_mgr` | Random stage choice and per-stage rules (gravity, friction, wind, platform mix, shards) |
| `event_mgr` | Rare events with warning and cooldown |
| `player_ctrl` | Physics FSM: bounce, gravity, horizontal velocity, friction, wind, scrolling |
| `platform_mgr` | Platform array, spawning in reach, moving / breakable types, landing |
| `powerup_mgr` | Items and timed effects |
| `hazard_mgr` | One module for ice shards, lasers, meteors and birds |
| `collision_detect` | Rectangle overlap and landing detection |
| `hp_score_mgr`, `bin2bcd_seq` | HP, hits, score, high score, binary to BCD |
| `renderer`, `font_txt`, `rom_sprites` | Pixel pipeline, ROM sprites / character / background tiles (see `docs/SPRITES.md`), 24 dynamic text slots, naming grid |
| `seg7_driver` | 7-segment multiplexing |

All logic runs on the single 100 MHz clock (pixel clock is a clock enable). Per-frame object updates are processed one object per clock after each `game_tick`.

## Status
Built with Vivado 2024.2 and tested on a Nexys A7-100T with a VGA monitor: graphics, tilt control, buttons, scoring, 7-segment display and LEDs all work. All testbenches pass in Icarus Verilog (92 self-checking checks plus a 30,025-frame bot run).

## References and credits
All Verilog, Python scripts and pixel art in this repository were written or drawn by the team; no third-party code is included.
- Digilent Nexys A7 Reference Manual and master XDC (pin assignments in `constraints/` are based on it)
- Analog Devices ADXL362 data sheet (accelerometer registers and SPI commands)
- VESA 640x480 @ 60 Hz timing (25.175 MHz pixel clock; the design uses 25 MHz)
- Doodle Jump (Lima Sky): game concept inspiration only, no code or assets used
- AI coding assistant (Claude) helped draft and debug the code; the team reviews and must understand all of it

## Documents
`docs/SkyClimb_Final_Report.pdf` is the full project report; `docs/presentation/` has the slides and the proposal (PDF). The slides use the Press Start 2P font by CodeMan38 (SIL Open Font License).

## Team
10 Baht Por P: <br>
Wasuphon Chaosahnguan<br>
Wuttipatara Arpanakapan<br>
Siyon Duendensirikul<br>
Theerin Boonputtham<br>
Achira Tinnakorn<br>
CPE222 Digital Electronics and Logic Design.
