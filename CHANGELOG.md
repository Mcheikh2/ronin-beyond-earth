# Changelog

All notable changes are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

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
