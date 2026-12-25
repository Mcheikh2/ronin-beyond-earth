# Changelog

All notable changes are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.1] - 2026-12-25

Fixes from the independent review (wave 2); the evidence is in [VERIFICATION.md](VERIFICATION.md).

### Fixed

- A click on a star with fleets docked there (Sol at the start of every campaign, any world a colony
  ship had reached) selected a fleet, so a double click never opened that star's chart. Docked fleets
  are now picked at their marker, which is drawn just above the star.
- An order refused on a sheet (a class name already taken, for example) was only heard as the error
  sound, its message hidden under the sheet. Each sheet now writes the answer in its title line.
- The END CYCLE button stays in view above an open sheet but did nothing there. It now closes the
  sheet and ends the cycle (Enter still does nothing while a sheet is open).
- A crafted save whose battle report lacked a side's colony flag or damage figure was accepted and
  then raised a script error in the reports sheet. Such saves are now refused with a message.
- README: the first-time import runs with `--headless`; `tests/run.sh`: the exit code is the number
  of failed tests.

### Added

- Interface tests for the fixes and for a gift through the diplomacy sheet (85 tests, 635 checks).
- `tests/review_capture.gd` and two review screenshots taken with real input events.

## [0.1.0] - 2026-12-25

First playable slice.

### Added

- Procedural spiral galaxy in four sizes (260 to 2400 stars) with real star-class frequencies,
  planets of nine types, asteroid belts and a planar hyperlane graph; fog of war in four levels.
- Galaxy chart with zoom, pan and a constant-size star field in one MultiMesh; system chart per star.
- Ship designer (four hulls, fifteen modules), fleets with supply, merge, split, explore and survey.
- Economy with four resources, colonies, outposts, administration costs, debt and bankruptcy; a ledger
  that accounts for every change.
- Research programme of eighteen technologies in five fields, laboratory grants, and the Long Baseline
  Array victory project.
- Three alien civilisations with their own AI, treaties (non-aggression, trade, research, alliance),
  war and peace, gifts, trade routes and prices.
- Turn-based battles with full reports; Quiet Builder Sentinels; ten kinds of event with decision cards.
- Victories (Long Baseline, Concord, Dominance) and defeats (homeworld lost, bankruptcy, outpaced).
- Title screen, new-campaign card, pause menu, settings (volumes, window mode, resolution, interface
  scale), three save slots plus autosave, mission brief of seven steps.
- Versioned binary save format with checksum, full validation, atomic write and backup.
- Music loop and eleven cues synthesised in code.
- 83 headless tests (galaxy, ships, economy, combat, diplomacy, events, orders, victory, save, a
  200-cycle autoplay, audio, settings, interface); a capture tour for screenshots and frame timing;
  a headless campaign example and benchmark.
