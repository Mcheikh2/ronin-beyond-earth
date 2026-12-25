# Status: Ronin: Beyond Earth (G06)

Version 0.1.1, 2026-12-25 (0.1.0 plus the fixes from the independent review). Status: **playable slice**.
Review verdict: **verified with issues** (see [VERIFICATION.md](VERIFICATION.md)).

The whole loop is in place and exercised: a campaign starts from the title screen, the player
surveys, researches, designs and builds ships, settles worlds, meets civilisations, fights, answers
events, saves and loads, and the game ends in victory or defeat. It has been driven by automated tests
(including key and mouse events sent to the interface), by the scripted capture tour, and in the
review by a campaign played to cycle 61 through real input events, not by a human play session; the
balance has only been checked through the scripted player.

## Verified (by a test, a script or a capture)

| Area | How it was checked |
|---|---|
| Galaxy: same seed same galaxy, different seeds differ, every star reachable, lanes symmetric and never crossing, routes follow lanes, real class frequencies, homes apart and habitable, generation time | `tests/suites/test_galaxy.gd` (9 tests) |
| Ship designer: scout, settler, picket and monitor figures, technology bonuses, design errors, saving designs | `test_ships.gd` (6) and the interface suite |
| Economy: the ledger accounts for every change, goods never negative, shortages shrink colonies, administration costs, debt, prices follow supply, demand and shocks, trade conserves goods and needs a treaty, research carries over | `test_economy.gd` (8) |
| Encounters: the same state gives the same battle, the stronger fleet wins, the report agrees with the result, sieges, Sentinel relics, a civilisation ends with its last world | `test_combat.gd` (6) |
| Diplomacy states: unmet, contact, opinion as a sum of reasons, treaties in order, AI answers by opinion, proposals wait for the player, war breaks treaties and is remembered, peace brings a truce, allies answer the call, memories fade, Concord rules | `test_diplomacy.gd` (11) |
| Events: they keep coming all game, derelicts, migrants, anomaly surveys pay once | `test_events.gd` (4) |
| Orders: building pays up front and cancelling refunds, construction, colonies and outposts, movement on charted lanes, fleets merge, split, rename and scrap, names cleaned, no orders after the end | `test_orders.gd` (7) |
| Every victory (Long Baseline, Concord, Dominance) and defeat (Earth lost, bankruptcy, rival Array) and the victory switches | `test_victory.gd` (7) |
| Saves: every field round-trips, a loaded game continues identically, damaged, truncated, foreign, newer and wrong-typed files refused (battle sides without their colony flag or damage figure too, since 0.1.1), atomic write and backup, load-menu descriptions | `test_save.gd` (7) |
| 200 cycles of autoplay (seed 2026) with progress checks; the same seed plays the same game; a game with every rule on reaches an ending | `test_autoplay.gd` (3) |
| Audio: no clipping, no DC offset, no clicks at loop seams or note ends, loudness recorded, 16-bit streams | `test_audio.gd` (4) |
| Settings: round trip, missing, damaged and wrong-typed files, bus volumes applied | `test_settings.gd` (5) |
| Interface: title and new campaign, every sheet and overlay opens, keys (Tab, X, R, D, Esc), orders through the sheets, cycles with autosave, save and load, decision cards, game over, mouse (wheel zoom, click, double click, drag, right click), a double click on a star with docked fleets, an order's answer shown on its sheet, END CYCLE over a sheet, a gift through the diplomacy sheet | `test_ui.gd` (8) |
| Every screen renders correctly at 1600x900 | 12 tour captures and 2 review captures in `docs/screenshots/`, each opened and checked |
| A whole campaign without a window, and the timing benchmark | `examples/headless_campaign.gd`, run with the commands in `examples/README.md` |
| Independent review: a fresh clone imports, passes every test and launches; the tour's captures are reproduced pixel for pixel; long save round trips and crafted saves; a campaign played through real input events | [VERIFICATION.md](VERIFICATION.md) |

Last full run: **85 tests passed, 0 failed, 635 checks**, 30.2 s (`tests/last-run.txt`).

## Not verified

- A human play session from start to finish; game feel and balance beyond the scripted player.
- Resolutions other than 1600x900, full-screen modes, and the interface-scale setting on screen
  (the settings are saved and applied in tests, but not captured).
- Linux and macOS, and whether a save made on one operating system loads on another (the galaxy is
  regenerated from its seed with the platform's floating-point maths and checked against a
  fingerprint).
- The GitHub Actions workflow (`.github/workflows/ci.yml`) was written but never run.

## Known limitations

- No exported binaries: Godot export templates are not installed on the build machine. The release is
  a source archive that runs in Godot 4.5.1.
- Late in long games stockpiles grow with nothing to spend them on (seed 7, huge galaxy, victories
  off: 10,065 credits at cycle 201).
- The AI decides cycle by cycle from scored rules and makes no long-term plans.
- QUIT and QUIT TO TITLE ask for no confirmation; orders given since the last autosave (the end of the
  previous cycle) are lost.
- The save validator checks every field's type, size and range but not every cross-reference, so a
  hand-edited file can hold an impossible but harmless state (see `docs/DECISIONS.md`, R6).
- English only; no gamepad support.
- The name shares its subtitle with *Sid Meier's Civilization: Beyond Earth* (2014); see
  `docs/DECISIONS.md` (D1).

## Performance (2026-12-25, Windows 11, NVIDIA GeForce RTX 5070 Ti, OpenGL 3.3 compatibility)

Frame time: time between `_process` calls over about 240 frames, windowed 1600x900, vsync off,
measured by the capture tour. Builder's run, and the reviewer's run of the same tour on 0.1.1:

| Scene | Mean | p95 | Worst | Review run (mean / p95 / worst) |
|---|---|---|---|---|
| Standard galaxy (520 stars), cycle 71, still | 0.71 ms | 1.05 ms | 1.50 ms | 0.71 / 0.99 / 1.17 ms |
| Standard galaxy, camera moving every frame | 1.69 ms | 2.12 ms | 2.71 ms | 1.78 / 2.37 / 3.32 ms |
| Standard galaxy, zoomed on Sol, moving | 2.76 ms | 3.34 ms | 4.18 ms | 2.78 / 3.46 / 4.38 ms |
| Huge galaxy (2400 stars), whole galaxy, still | 0.70 ms | 1.05 ms | 1.46 ms | 0.68 / 1.06 / 1.70 ms |
| Huge galaxy, camera moving every frame | 2.08 ms | 2.50 ms | 3.16 ms | 2.62 / 3.79 / 4.46 ms |

Simulation: time of `TurnResolver.end_turn` (all AI empires, movement, battles, economy, events),
the scripted player's own orders excluded, headless.

| Run | Mean | p95 | Worst | Review run (mean / p95 / worst) |
|---|---|---|---|---|
| 200 cycles, standard, seed 2026, victories off (test suite) | 16.16 ms | not recorded | 35.47 ms | 18.86 ms / not recorded / 42.75 ms |
| 100 cycles, small (260 stars), seed 2026, victories off (`--bench`) | 7.16 ms | 13.86 ms | 18.13 ms | 6.79 / 11.76 / 18.00 ms |
| 100 cycles, standard (520 stars) | 8.22 ms | 13.39 ms | 16.13 ms | 9.22 / 14.42 / 19.15 ms |
| 100 cycles, large (1000 stars) | 10.54 ms | 16.37 ms | 20.60 ms | 11.97 / 19.90 / 24.75 ms |
| 100 cycles, huge (2400 stars) | 21.39 ms | 30.67 ms | 41.67 ms | 27.50 / 40.03 / 44.48 ms |

Galaxy generation: standard 65 ms (520 stars, 693 lanes, 1545 planets), huge 346 ms (2400 stars, 3338
lanes, 7113 planets), from the test log (review runs: 64 to 153 ms and 338 to 929 ms, the higher
figures with the processor at 100%). Music generation at start-up: 538 ms (review runs: 606 to 712 ms).

The machine was shared with other builds while these were measured, so timings vary between runs.
The processor was 36 to 71% busy when sampled around the review runs above. In an earlier review run
with the processor at 100%, the simulation means were 1.2 to 1.7 times the builder's (huge galaxy:
mean 33.77 ms, worst 100.29 ms); frame times stayed under 9 ms in every case.

## Next steps

See [ROADMAP.md](ROADMAP.md): a late-game use for stockpiles, export builds, checks at other
resolutions and on other platforms, then deeper AI and more events. From the review: a confirmation
before quitting with unsaved orders, and a decision on how strongly the spiral arms should read.
