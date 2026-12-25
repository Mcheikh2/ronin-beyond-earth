# Ronin: Beyond Earth

A turn-based space exploration and strategy game (a small "4X") for Godot 4.5.1, written in GDScript.
You run the Meridian Directorate, the planning office that opened the hyperlanes from Sol. You survey a
procedural spiral galaxy, design ships, settle and mine worlds, research, and meet three alien
civilisations. The whole game is drawn as a 1960s mission-planning chart: matte black ground, cream
hairlines, tabulated figures and one sodium-orange accent.

![The galaxy chart late in a campaign, with the Directorate's and the Tavhar's territory](docs/screenshots/09-late-galaxy.png)

Status: **playable slice** (version 0.1.1). The full loop (explore, expand, research, meet, fight,
win or lose) is playable with keyboard and mouse and is covered by 85 automated tests. There is no
binary release: the game runs from source in Godot 4.5.1. See [STATUS.md](STATUS.md) for what is and is
not done, and [VERIFICATION.md](VERIFICATION.md) for the independent review of 0.1.0 and its fixes.

## Why

Open-source space strategy games exist (FreeOrion, Open Realms of Stars), but none is a small, readable
Godot 4 project, and the genre's usual complaints (thin diplomacy, numbers you cannot trace, events that
dry up after the opening) are rarely answered. This game aims at three things:

* **Every number can be traced.** An alien's opinion of you is a list of named modifiers. A battle
  report lists every shot with its roll and its chance to hit. The ledger shows each resource's income
  line by line.
* **Same seed, same orders, same game.** All randomness comes from seeded PCG32 streams. Tests check
  that a saved and reloaded game continues exactly as the original would have.
* **A chart, not a nebula wallpaper.** The galaxy, the star systems, the ship blueprints and the
  research programme are drawn as technical drawings that stay legible at any zoom.

**For whom:** players who like quiet, legible strategy games, and Godot developers who want a tested
reference for a procedural galaxy, a turn-based simulation over packed arrays, and a versioned save
format.

## Screenshots

| | |
|---|---|
| ![Title](docs/screenshots/01-title.png) | ![Galaxy in fog at cycle 1](docs/screenshots/03-galaxy-fog.png) |
| Title screen over a slowly turning backdrop galaxy | Cycle 1: only the lanes next to Sol are charted |
| ![System chart of Sol](docs/screenshots/04-system-chart.png) | ![Ship designer](docs/screenshots/05-ship-designer.png) |
| Sol's system chart: orbits, planets, the asteroid belt, the yard | Ship designer: a blueprint of the PICKET class and its figures |
| ![Research programme](docs/screenshots/06-research.png) | ![Diplomacy](docs/screenshots/07-diplomacy.png) |
| Research as a PERT chart, cycle 71 | Diplomacy with the Tavhar Hegemony: opinion as a sum of reasons |
| ![Encounter report](docs/screenshots/08-encounter-report.png) | ![Event card](docs/screenshots/10-event-card.png) |
| Battle report: hull per round and every shot's roll | A decision card raised by an event |

All twelve captures, with the command that made them, are listed in
[docs/screenshots/README.md](docs/screenshots/README.md).

## What is in the game

* **Procedural galaxy.** Four sizes (260, 520, 1000 or 2400 stars) on a logarithmic spiral. Star
  classes follow real main-sequence frequencies (three stars in four are red dwarfs). Hyperlanes form a
  planar graph that never crosses itself and reaches every star. Systems hold planets of nine types
  and asteroid belts; home systems always have at least five planets and a belt.
* **Fog of war.** Each star is unknown, charted (seen down a lane), visited or surveyed. Only surveyed
  systems show their planets.
* **Zoom from galaxy to system.** Mouse-wheel zoom on the galaxy chart; double-click a star (or press V)
  for its system chart with orbits, planets, belts and colonies.
* **Ships and fleets.** Four hulls and fifteen modules. The designer checks power, slots and technology
  and shows speed, hull, attack, screens, sensors, supply, cost and upkeep. Fleets move along lanes,
  carry limited supply outside your territory, and can merge, split, explore and survey on their own.
* **Economy.** Credits, ore, volatiles and isotopes; colonies grow and pay taxes; outposts extract from
  worlds nobody can live on and from belts. Administration costs rise with the number of colonies. Debt for four cycles
  in a row is bankruptcy.
* **Research.** Eighteen technologies in five fields, a tier-4 victory project, laboratory grants that
  turn taxes into research.
* **Alien civilisations.** The Vell Choir, the Oruun Exchange and the Tavhar Hegemony, each with its own
  temperament, habitable worlds and AI. They expand, research, trade, make treaties and go to war,
  with each other as well as with you.
* **Diplomacy and trade.** Non-aggression, trade, research and alliance treaties; war, truce and peace;
  gifts. Trade routes pay both sides; prices follow supply and demand, with market shocks.
* **Encounters and events.** Turn-based battles with a full report; the Quiet Builders' Sentinels guard
  rich systems; ten kinds of event (derelicts, migrants, plague along trade routes, stellar flares,
  rich seams, signals, treaty and peace offers, market shocks, Sentinel awakenings) keep firing all game.
* **Victory and defeat.** Win by the Long Baseline Array (science), a Concord of every civilisation you
  met (alliance), or Dominance (60 % of settled worlds for five cycles). Lose if Earth falls, if you go
  bankrupt, or if a rival finishes the Array first. Victory paths can be switched off per campaign.
* **Mission brief.** Seven first steps, each ticked off by what you actually do; F1 hides it.
* **Saves.** Three slots plus an autosave every cycle, each with a backup. Damaged, truncated, foreign
  or newer files are refused with a clear message.
* **Settings.** Master, music and effects volume, window mode, resolution and interface scale.
* **Sound.** A 32-second looping score and eleven interface cues, all synthesised in code at start-up.

## Install and launch

Requirements: [Godot 4.5.1](https://godotengine.org/download/archive/4.5.1-stable/) (standard build,
not .NET) and a GPU with OpenGL 3.3. No other dependency: the two addons it uses are vendored in
`addons/`.

```sh
git clone <this repository> ronin-beyond-earth
cd ronin-beyond-earth
godot --headless --path . --import    # first time only: imports fonts and icons
godot --path .                        # plays the game
```

Or open `project.godot` in the Godot 4.5.1 editor and press F5.

No exported binaries are provided: Godot export templates were not available where this was built.

## Controls

| Key or mouse | Action |
|---|---|
| Left click | Select a star, or a fleet by its marker (a docked fleet's marker sits just above its star; click a stack again to step through it) |
| Double click on a star, or V | Open the system chart |
| Right click on a star | Send the selected fleet there |
| Mouse wheel, `=` / `-` | Zoom in and out around the cursor |
| Left or middle drag, arrow keys | Pan the chart |
| Tab / Shift+Tab | Next / previous own fleet |
| X | Selected fleet explores on its own (needs a survey lab) |
| S | Survey the star the selected fleet is at |
| Enter, or the END CYCLE button | End the cycle (the button also works over an open sheet, which it closes; Enter does not) |
| F, D, R, P, L, E, O | Fleets, Designer, Research, Diplomacy, Ledger, Reports, Log |
| N | Open the waiting decisions |
| H or Home | Centre on Sol |
| G | Frame every star charted so far |
| F1 | Show or hide the mission brief |
| Esc | Close the top card or sheet; otherwise the pause menu |

## Configuration and files

Everything is written under Godot's user data folder (`user://`; on Windows
`%APPDATA%\Godot\app_userdata\Ronin- Beyond Earth`, as Godot replaces the colon):

* `settings.cfg`: volumes, window mode, resolution, interface scale, tutorial on or off. A damaged or
  out-of-range value falls back to its default.
* `saves/slot1.rbe` to `slot3.rbe` and `saves/autosave.rbe`, each with a `.bak` copy of the save it
  replaced.
  The format is described in [ARCHITECTURE.md](ARCHITECTURE.md#saves).

## Tests

```sh
bash tests/run.sh
# or: godot --headless --path . -s res://tests/run_tests.gd
```

85 tests in 13 suites (galaxy, ships, economy, combat, diplomacy, events, orders, victory, save,
autoplay, audio, settings, interface), in about half a minute. The output is saved to `tests/last-run.txt`
and the exit code is non-zero when any test fails. One suite deliberately feeds a damaged settings
file, so one engine `ERROR:` line in the log is expected and labelled as such.

To watch the simulation without a window:

```sh
godot --headless --path . -s res://examples/headless_campaign.gd -- --seed=2026 --size=1 --cycles=200
godot --headless --path . -s res://examples/headless_campaign.gd -- --bench
```

## Platforms

Built and tested on Windows 11 with Godot 4.5.1 (OpenGL 3.3 compatibility renderer). Linux and macOS
should work, since the game uses no platform code, but they have not been tried.

## Limitations

* No binary builds (no export templates here); run it from source.
* Late in a long game, stockpiles grow without a use once every technology is researched.
* The AI decides cycle by cycle from scored rules (at war, a fleet strikes the nearest enemy colony it
  can beat); it makes no long-term plans.
* No multiplayer, no modding interface beyond editing the data tables in `src/sim/rules.gd`.
* English only. The layout was checked at 1600x900 only; other sizes are handled by Godot's
  stretch mode and the interface-scale setting but were not captured.
* The name shares its subtitle with *Sid Meier's Civilization: Beyond Earth* (2014); see
  [docs/DECISIONS.md](docs/DECISIONS.md).

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). Security reports: [SECURITY.md](SECURITY.md). Plans:
[ROADMAP.md](ROADMAP.md).

## Licence

Code: [MIT](LICENSE). Original assets (the synthesised music and sounds, the icon, the drawings):
[CC BY 4.0](ASSETS_LICENSE.md), listed in [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md). Fonts:
Space Mono and Jost under the SIL Open Font License 1.1. Every third-party part is listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
