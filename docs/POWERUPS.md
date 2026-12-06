# Power-up reference (audit of the existing 9 items)

Game ticks run at 60 Hz (so 60 ticks = 1 s). Items spawn on a new platform with a 1-in-8 chance (every platform during the Bonus Rain event); at most 3 items exist at once. Pickup = player (24x24) overlaps the item (16x16) via `collision_detect`.

| # | Power-up | Effect | Activation | Duration | Verilog modules |
|---|---|---|---|---|---|
| 1 | HP potion | +0.5 HP (1 half-heart), max 3 HP | Touch | Instant | `powerup_mgr` (pickup, `hp_add`) -> `hp_score_mgr` (HP clamp) |
| 2 | Heart container | +1 HP (2 half-hearts), max 3 HP | Touch | Instant | `powerup_mgr` -> `hp_score_mgr` |
| 3 | Jump boost | Next bounce launches at 22 px/frame (normal 14) | Touch, consumed at the next platform landing | 1 bounce | `powerup_mgr` (`boost`, `v0`) -> `player_ctrl` (`land`) |
| 4 | Spring shoes | Next 3 bounces launch at 18 px/frame | Touch, one charge per landing | 3 bounces | `powerup_mgr` (`spring`, `v0`) -> `player_ctrl` |
| 5 | Jetpack | Flies up at 9 px/frame, gravity off | Touch | 150 ticks (2.5 s) | `powerup_mgr` (`jet_t`) -> `player_ctrl` (`jet`) |
| 6 | Parachute | Fall speed capped at 3 px/frame | Touch | 240 ticks (4 s) | `powerup_mgr` (`para_t`) -> `player_ctrl` (`para`) |
| 7 | Shield | Absorbs the next hit (then 1 s invincibility blink) | Touch | Until a hit is absorbed (no timeout) | `powerup_mgr` (`shield`) <-> `hp_score_mgr` (`shield_use`) |
| 8 | Invincibility star | No damage from any hazard | Touch | 300 ticks (5 s) | `powerup_mgr` (`star_t`) -> `hp_score_mgr` |
| 9 | Score x2 | Doubles points gained from climbing | Touch | 600 ticks (10 s) | `powerup_mgr` (`x2_t`) -> `hp_score_mgr` |

Timers freeze while paused (`game_tick` only runs in PLAY). Picking up the same effect again restarts its timer (no stacking). All effects reset on a new run (`game_init`).

## Bugs and incomplete functionality

| | Finding | Status |
|---|---|---|
| B1 | Spawn probability was uneven: star and score x2 appeared half as often as the other seven items | **Fixed** (`powerup_mgr`: type = floor(r*9/16)+1, near-uniform) |
| B2 | Heart container is identical to two HP potions: max HP is fixed at 3 hearts, so it cannot add a heart | Open (design limit) |
| B3 | HP potion / heart container picked up at full HP is silently wasted (no feedback) | Open |
| B4 | Parachute only slows the fall; it does not prevent the instant fall-death, and has no on-screen canopy | Open |
| B5 | Jetpack, parachute, shield and star have no visual on the character, only a small HUD square with no remaining-time bar; the shield never times out | Open |
| B6 | Only 3 item slots: during Bonus Rain new items are skipped when all slots are full | Open (by design) |
| B7 | Sprite overlap: if an item and a hazard sprite overlap, the hazard's transparent pixels hide the item pixels beneath (one sprite read per pixel) | Open (cheap trade-off, see SPRITES.md) |

## Difficulty scaling (`src/difficulty.v`)
Everything is driven by the run's score and resets every run / every player turn.

| Score | Platforms (`pl`, 0-15) | Hazards (`hl`, 0-15) | Events at once |
|---|---|---|---|
| 0 | gaps 44-79 px (avg 61) | rare, long warnings | 1 |
| 120 per level | - | +1 level per 120 points: spawn requests faster, events start sooner, warnings shorter | 1 |
| 800-2900 | +1 level per 150 points; gaps grow to 89-109 px (avg 98) | - | - |
| 1500 | - | - | up to 2 (events start about 5 s apart) |
| 2500 | - | - | up to 3 |

Reachability: jump height is 196 px normally and 130 px in high-gravity Space, so the largest gap (109 px) is always reachable. On Clouds a breakable platform sits at most 80 px above its predecessor and the platform after it at most 100 px, so skipping it is always possible. 12 platforms are kept so the top of the screen is always covered.
Hazards: 6 hazard slots (was 3); laser/bird requests every 100 ticks at level 0 down to 25 at level 15, meteors every 32 down to 10, ice shards 0.1/s up to 1.9/s, laser warning 56 down to 26 ticks. Requests wait for a free slot.

Power-up spawn rate: 1 in 32 new platforms (was 1 in 8); every new platform during the Bonus Rain event.
