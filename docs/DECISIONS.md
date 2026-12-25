# Decisions

Choices made while building Ronin: Beyond Earth, with the reason for each. The project was built by one
agent working alone on 2026-12-25, so these were not discussed with anyone; they are recorded so they
can be questioned.

## Name

**D1. The name "Ronin: Beyond Earth" is kept as given, with a flagged risk.** The subtitle is the same
as Firaxis' *Sid Meier's Civilization: Beyond Earth* (2014), also a space strategy game. Nothing else
is shared (no names, factions, rules or art). The owner should decide whether to rename before any
public release. Renaming touches `project.godot` (`config/name`), the title screen and the documents.

## Game design

**D2. Turn-based "cycles", not real time.** A cycle resolves every empire's moves at once in a fixed
order. This makes the game reproducible from its seed and orders, makes every result explainable in a
report, and keeps micromanagement low, which is one of the genre's most common complaints (see
`research/ronin-beyond-earth.md` in the studio repository).

**D3. An original universe.** The Meridian Directorate (humans), the Vell Choir, the Oruun Exchange,
the Tavhar Hegemony and the Quiet Builders (whose Sentinels guard rich systems) were written for this
game. Nothing comes from FreeOrion, Endless Sky, Open Realms of Stars or commercial games.

**D4. Opinion is a visible sum.** Every alien's opinion of you is a list of named modifiers
(temperament, how the species sees humans, a shared language, shared borders, treaties, war,
common enemies, wariness of your power, and fading memories such as gifts, broken treaties, ships
destroyed or a race to the archive). Treaties have thresholds that the diplomacy sheet shows ("they need +25").

**D5. Answers to the snowball.** Administration costs grow with the number of colonies; aliens grow
wary of the strongest empire; Sentinels guard the richest systems; plague travels along trade routes;
events keep firing at a steady rate all game. These are rules, not AI bonuses.

**D6. Victory paths can be switched off per campaign; defeats cannot.** The new-campaign card has a
checkbox per victory (Long Baseline, Concord, Dominance). The 200-cycle autoplay test switches them all
off so the game is guaranteed to run its full length.

**D7. Laboratory grants.** Research can be bought with taxes (off, 10, 20 or 30 % of colony taxes, at
two credits per point). It gives credits a use in the middle game and a lever for the science victory.

**D8. The mission brief checks the game state, not screens.** Each of the seven first steps is ticked
when the state shows it was done (a fleet exploring, a project chosen, a ship laid down...). A step,
once done, stays done. When all seven are done the card folds to one line.

**D9. Home systems always have at least five planets and an asteroid belt**, and homes are placed far
apart. Every campaign then starts with something to do at home, and Sol's system chart always shows a
belt.

## Simulation

**D10. State in packed arrays inside `RefCounted` classes; no node per entity.** Wave-1 studio games
showed that one node per entity does not scale past a few thousand objects in GDScript. The rendering
reads the arrays.

**D11. Ronin Sim vendored unchanged for random numbers.** Godot documents its own
`RandomNumberGenerator` algorithm as an implementation detail. Ronin Sim (MIT, studio wave 1) has a
PCG32 with pinned sequences. Copied from commit `fcf609918b3274d4b13e34d5a46e8ac7baf0325b` without
edits; only `RoninRng` is used.

**D12. Keyed random streams instead of a saved generator.** During play each decision draws from a
generator keyed by (seed, purpose, cycle, entity), or from a stateless hash (battle shots). Nothing
about the generators needs saving, and a reloaded game continues identically, which a test checks.

**D13. Real star statistics.** Spectral classes are drawn with the main-sequence frequencies quoted by
Wikipedia from LeDrew (2001), so three stars in four are red dwarfs and habitable worlds are rare. This
makes exploration matter.

**D14. Lanes from the Delaunay triangulation.** Relative-neighbourhood edges (capped at 2.4 times the
median length), every minimum-spanning-tree edge, and a few short Delaunay edges for loops. Any subset
of a Delaunay triangulation is planar, so lanes never cross, and the spanning tree keeps every star
reachable. Both properties are tested.

**D15. Integer stocks with fractional carries and a ledger.** Stocks are whole numbers; fractions are
carried per empire and resource. Every change is booked by kind, and the tests check
`change = produced - consumed - spent + traded + events` for every empire, resource and cycle.

**D16. The AI watches its own volatiles.** In testing, the Tavhar starved of volatiles (their colony
ships need them) and stalled. The AI now prefers outposts on volatile sources when its stock runs low
(`CivAI.volatiles_low`).

## Saves and settings

**D17. A custom binary save format with a checksum and full validation.** Magic, version, size,
SHA-256, then `var_to_bytes` without objects. Every field is checked for type, size and range before
anything reaches the game, so a damaged or hostile file cannot crash it or inject objects. The galaxy
is regenerated from its seed and compared with a fingerprint instead of being stored.

**D18. Atomic writes with a read-back and a backup.** Write `<file>.tmp`, read it back and compare,
copy the old save to `<file>.bak`, then rename. A crash at any point leaves either the old or the new
save intact.

**D19. `SaveIO.save_dir` is a static variable** so the tests write to their own folder and never touch
a player's saves.

**D20. Settings fall back to the default for a damaged value instead of clamping it.** A corrupted
window-mode number clamped to the top of the range would switch the game to exclusive full screen;
falling back to the default (windowed) is safer.

## Presentation

**D21. A 1960s mission-planning chart.** Matte black, cream and white hairlines, Space Mono for
tabular figures, Jost for headings and prose, one sodium-orange accent for the player, and muted
colours for the other civilisations. No nebulae, glows, gradients or rounded cards.

**D22. Fonts: Space Mono and Jost (SIL OFL 1.1), bundled.** Space Mono has fixed-width figures for
tables; Jost is a geometric sans in the spirit of the period's technical lettering.

**D23. The `gl_compatibility` renderer, without 2D multisampling.** Required by the studio brief for
broad hardware support. Godot 4.5.1 warns that 2D MSAA is not supported by that renderer, so it is
off. The chart's hairlines are one-pixel primitive lines, which need none; the emblems and the research
and battle charts ask for antialiasing per line.

**D24. Star glyphs in one `MultiMesh` with a constant screen size.** A shader divides the vertex
position by the zoom, so thousands of stars cost one draw call and stay crisp at every zoom.

**D25. All sound is synthesised in code at start-up.** No audio files to license or ship. The
generator is deterministic, so the tests measure the exact buffers the game plays (peak, DC offset,
clicks at loop seams and note ends, loudness).

**D26. Anchors are always set together with offsets.** `set_anchors_preset()` on a control already in
the tree keeps its old rectangle; the HUD and title screen came out with zero size in the first
capture. Every full-rect or corner layout now uses `set_anchors_and_offsets_preset()`.

**D27. Canvas layers: chart 1, title 2, sheets 3, overlays 4,** each with a root control carrying the
theme (themes do not pass through a `CanvasLayer`). The first capture showed the title text drawn over
the new-campaign card when the title sat above the overlays.

## Process

**D28. No binary release.** Godot export templates are not installed on the build machine, so the
release is a source archive of the final commit with checksums.

**D29. Screenshots come from a scripted tour of the real game.** Started with `--ronin-shots`, the game
plays a seeded campaign through its own interface and the scripted player, captures twelve frames and
measures frame times with vsync off. During the 70-cycle fast-forward it skips autosaves and sounds
(`_quiet`), which is the only difference from normal play.
