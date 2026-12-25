# Architecture

Ronin: Beyond Earth is a Godot 4.5.1 project in GDScript. The code is split into a simulation that
knows nothing about nodes or the screen, and a presentation layer (rendering, interface, sound) that
reads the simulation and sends it orders.

```
               orders (Orders.*)                         reads arrays
   ui/  ───────────────────────────►  sim/  ◄──────────────────────── render/
 (sheets, HUD,      Session            GameState (Packed arrays)        GalaxyView, SystemChart,
  overlays)   ◄── reports, log ───     TurnResolver.end_turn()          Blueprint, TechChart, ...
                                       Galaxy, Economy, Combat,
   game/ main.gd: title, game flow,    Diplomacy, Events, CivAI,         audio/ Synth (generated
   input, capture tour                 Autopilot, SaveIO                 at start-up), Sound
```

## Folders

| Folder | What is in it |
|---|---|
| `src/sim/` | The simulation: `RefCounted` classes and static functions over packed arrays. No nodes, no rendering, no clock, no global random state. |
| `src/game/` | `main.gd` (root node: title, new game, sheets, overlays, input, the screenshot tour), `session.gd` (one running game: the state, the selection, orders), `settings.gd` (autoload, `user://settings.cfg`). |
| `src/render/` | Drawing: the galaxy chart (a `MultiMesh` of star glyphs plus `_draw` for lanes, territory and fleets), map labels, the system chart, blueprints, emblems, the research chart, the battle chart. |
| `src/ui/` | The interface: HUD, mission brief, the eight sheets (system, fleets, designer, research, diplomacy, ledger, reports, log), overlays (event card, pause, settings, saves, game over, new campaign), the title screen, the theme. |
| `src/audio/` | `synth.gd` generates the music loop and the cues as sample buffers; `sound.gd` (autoload) plays them on the Music and Sfx buses. |
| `addons/` | Vendored Ronin Sim (PCG32 random numbers) and RoninCapture (screenshots). |
| `tests/` | The headless runner and thirteen suites. |
| `examples/` | `headless_campaign.gd`: a whole game without a window, and a timing benchmark. |

## The state

`GameState` (`src/sim/game_state.gd`) holds the whole game in parallel packed arrays, one array per
field, indexed by entity number: stars and planets (in `Galaxy`), colonies (`col_*`), outposts
(`out_*`), ship designs (`des_*`), fleets (`fl_*`), ships (`sh_*`), the build queue (`bq_*`), and per
empire research, stocks, the ledger, knowledge of each star and diplomatic relations. Per-pair and
per-star tables are flat arrays indexed by `e * count + i` (`st.idx(e, s)`).

Derived tables (which star belongs to whom, fleet strength, supply range) are rebuilt by
`st.refresh()` at fixed points, never stored in saves.

## One cycle

Play is turn-based. The player gives orders (each order is a function in `src/sim/orders.gd` that
checks it and returns a result with a message); the AI empires use the same functions. "End cycle"
calls `TurnResolver.end_turn(st)`, which always runs the same phases in the same order:

1. open decisions left unanswered take their default answer;
2. each AI civilisation plans (`CivAI.plan`): research, designs, building, fleets, treaties;
3. standing orders (fleets exploring on their own pick their next target);
4. movement along lanes, with supply;
5. battles at every star where hostile fleets meet (`Combat.resolve`), then sieges;
6. surveys, construction;
7. economy (production, consumption, growth, administration, debt) and trade;
8. the Long Baseline Array projects, supply, diplomatic drift;
9. events (`Events.roll`);
10. victory and defeat.

Nothing in that order depends on the wall clock or on frame timing, so a seed plus a list of orders
always gives the same game. `test_save.gd` saves mid-game, reloads, plays both copies on, and compares
a digest of every array.

## Randomness

All randomness comes from Ronin Sim's `RoninRng` (PCG32). Galaxy generation uses one seeded generator
with a named stream per step (`galaxy.positions`, `galaxy.lanes`, ...). During play, `st.rng(purpose,
entity)` returns a fresh generator whose stream is keyed by the seed, the purpose, the cycle and the
entity (for example the events of one empire in one cycle), and battles use the stateless
`hash_unit(...)` per shot. No generator state is carried from one cycle to the next, so none is saved,
and two games with the same seed diverge only where their orders differ.

## The galaxy

`Galaxy.generate(seed, size)`:

1. stars placed by rejection sampling of a logarithmic spiral density with two to four arms (drawn from
   the seed), with a minimum spacing;
2. spectral classes drawn with the main-sequence frequencies from LeDrew (2001); temperature and
   luminosity from the class;
3. planets and belts per star from the class and the habitable zone; home systems get at least five
   planets and a belt;
4. lanes: from Godot's Delaunay triangulation, the relative neighbourhood graph edges up to 2.4 times
   the median length plus every minimum-spanning-tree edge, then a few short Delaunay edges (up to 1.2
   times the median, three in ten) to add loops. Every lane is a Delaunay edge, so lanes never cross;
   the spanning tree keeps every star reachable;
5. adjacency stored in compressed rows (`adj_start`, `adj_star`), routes found with A*.

Tests check that the same seed gives the same galaxy, that every star is reachable, that no two lanes
cross, and that home systems are far enough apart.

## Economy

Stocks are integers. Fractional income is carried per empire and resource (`emp_carry`), so nothing is
lost to rounding. Every change to a stock is booked in a ledger by kind (produced, consumed, spent,
traded, events), and the tests check that for every empire and resource
`stock change = produced - consumed - spent + traded + events` on every cycle.

## Rendering

* **Galaxy chart** (`GalaxyView`): one `MultiMeshInstance2D` draws every star as a glyph whose core size
  and tint follow its class, with a ring once surveyed; a small shader divides the vertex position by the camera zoom so glyphs keep
  a constant size on screen. Lanes, territory hatching, fleets and the selection are drawn with
  `_draw` from the state arrays. Fog of war: unknown stars are faint dots, charted stars show their
  name, surveyed stars their system. `MapLabels` letters names in screen space, thinned so they never
  overlap.
* **System chart**, **blueprint**, **research chart**, **battle chart** and **emblems** are `Control`
  nodes that draw themselves with `_draw` from the state.
* The renderer is `gl_compatibility` (OpenGL 3.3); 2D multisampling is off because that renderer does
  not support it.

## Interface

`main.gd` owns four `CanvasLayer`s: the chart (1), the title (2), sheets (3) and overlays (4). Each
layer has a root `Control` that carries the theme built in code by `theme_builder.gd` (hairline
borders, no rounded corners, Space Mono and Jost). Sheets are full-screen panels opened by keys; only
one is open at a time. Overlays (cards) stack; Esc closes the top one.

Every order's answer (`Session.said`) goes to the HUD's short message line at the bottom of the chart.
A sheet covers that line, so each sheet also writes the answer in its own title line. The HUD's top
bar stays in view above a sheet: its END CYCLE button closes the sheet and ends the cycle, while the
Enter key does nothing while a sheet is open. On the chart, a docked fleet's marker is drawn above its
star and picked there (`GalaxyView.marker_position`), so a click on the star itself selects the star.

## Saves

`SaveIO` (`src/sim/save_io.gd`) writes:

| Bytes | Content |
|---|---|
| 8 | `RBESAVE1` |
| 4 | format version (little-endian u32, currently 1) |
| 8 | payload size (u64) |
| 32 | SHA-256 of the payload |
| n | the state as Godot's binary `Variant` encoding (`var_to_bytes`, never with objects) |

The galaxy itself is not stored: it is regenerated from its seed and checked against a fingerprint.
Writing goes to `<file>.tmp`, which is read back and compared byte for byte; the previous save is
copied to `<file>.bak`; then the temporary file is renamed over the save. Loading refuses missing,
oversized, truncated, foreign, damaged (checksum), newer-version and wrong-typed files, and checks the
size and range of every field before anything reaches the game. Tests cover each case.

## Tests

`tests/run_tests.gd` is a `SceneTree` script. It loads every suite in `tests/suites/`, runs each
`test_*` method, catches engine errors through a `Logger` (Godot 4.5), and fails a test that logs an
unexpected error. It prints one line per test and exits with the number of failures. `tests/run.sh`
saves the output to `tests/last-run.txt`.

The interface suite instantiates `scenes/main.tscn` headless and drives it through the same functions
and input events a player triggers (keys, mouse buttons, mouse motion).

## Screenshots

The `RoninCapture` autoload does nothing unless the game is started with `-- --ronin-shots=<dir>`. In
that case `main.gd` runs `_tour()`: it plays a real campaign (seed 2026) through the interface and the
scripted player (`Autopilot`), saves twelve frames, measures frame times and quits.
