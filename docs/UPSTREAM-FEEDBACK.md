# Feedback for the studio's addons

Friction met while using the vendored addons, for their maintainers. Neither addon was modified here.

## Ronin Sim (`addons/ronin_sim/`, commit fcf6099)

1. **`RoninRng.hash_u32` / `hash_unit` take at most three keys.** A battle shot depends on four values
   (battle seed, side, round, shot index), so the game packs two of them into one integer
   (`side * 64 + round`). That is safe only while rounds stay under 64. A four-key or
   `PackedInt64Array` variant would remove the packing.
2. **No helper for "a generator keyed by purpose, cycle and entity".** The game builds one by hand
   (`GameState.rng()`: `fnv1a64(purpose)` mixed with `turn * 1000003 + entity` as the stream). This is a
   common need in turn-based games; a documented `RoninRng.keyed(seed, purpose, a, b)` would avoid
   every project inventing its own mixing.
3. Only `RoninRng` was needed. The other classes (clock, grid, replay, snapshot) are vendored with it
   and unused, which is harmless but adds about twelve files to the project. A note in the README on
   which files can be left out would help.

## RoninCapture (`addons/ronin_capture/ronin_capture.gd`)

1. **Frame timing is left to each game.** The game had to disable vsync itself during the tour and
   write its own frame-time recorder (mean, p95, worst over N frames). A small
   `RoninCapture.measure(frames)` returning those figures would make performance numbers comparable
   across the studio's games.
2. **Absolute output path with spaces works** (the studio root contains spaces), which was worth
   knowing; the header could say so.
