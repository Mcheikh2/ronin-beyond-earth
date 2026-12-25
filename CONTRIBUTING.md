# Contributing

Thank you for wanting to improve Ronin: Beyond Earth. Bug reports, balance notes, fixes and new content
are all welcome. By taking part you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Before you start

* You need Godot **4.5.1** (standard build). Other 4.x versions may work but are not tested.
* Run `godot --headless --path . --import` once after cloning, so Godot registers the scripts'
  class names and imports the fonts.
* Run the tests before and after your change: `bash tests/run.sh` (or
  `godot --headless --path . -s res://tests/run_tests.gd`). All tests must pass, and the run must not
  print new `ERROR:` or `WARNING:` lines. The one expected error is labelled in the output.
* For a bigger change (a new mechanic, a new screen, a save format change) open an issue first so we
  can agree on the shape.

## How the code is organised

Read [ARCHITECTURE.md](ARCHITECTURE.md) first. In short:

* `src/sim/` is the simulation. It must stay free of nodes, rendering, the clock and global random
  state. Every random draw goes through `GameState.rng()` or `RoninRng.hash_*`, so games stay
  reproducible.
* Player actions are functions in `src/sim/orders.gd`, shared by the interface, the AI and the tests.
  Add a new action there, not in a sheet.
* Rules and content (hulls, modules, technologies, species, prices) are data tables in
  `src/sim/rules.gd`.
* The interface (`src/ui/`) and the drawings (`src/render/`) read the state and call orders.

## Style

* Typed GDScript (`var x: int`, `:=`), tabs for indentation, `snake_case` names, `class_name` for
  reusable classes.
* A `##` doc comment on every class and on functions whose purpose is not obvious from the name.
* Plain English in the interface and in documents: short sentences, no jargon a player would not use.
* Keep the art direction: hairlines, the existing palette in `src/ui/pal.gd`, Space Mono and Jost, one
  orange accent. No gradients, glows, emoji or rounded cards.

## Tests

* A rule change needs a test in the matching suite under `tests/suites/` (one `test_*` method per
  behaviour, with `check()` / `eq()` messages that read as sentences).
* A save format change must raise `SaveIO.FORMAT_VERSION`, keep refusing newer files, and extend
  `test_save.gd`.
* Balance changes should keep `test_autoplay.gd` passing (the scripted player must still survive and
  progress for 200 cycles).

## Pull requests

* One topic per pull request, with a description of what changed and why, and the test output.
* Add a line to `CHANGELOG.md` under "Unreleased".
* Screenshots of interface changes help; `docs/screenshots/README.md` explains how to make them with
  the built-in capture tour.

## Licence of contributions

Code you contribute is released under the MIT licence ([LICENSE](LICENSE)); assets (sounds, images,
texts of the setting) under CC BY 4.0 ([ASSETS_LICENSE.md](ASSETS_LICENSE.md)). Only contribute work
you made yourself or that is under a compatible licence, and list any third-party part in
`THIRD_PARTY_NOTICES.md`.
