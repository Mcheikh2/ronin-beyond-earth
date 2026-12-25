# Screenshots

Twelve captures of the running game (Godot 4.5.1, GL Compatibility renderer, Windows 11), taken by the
game's own capture tour on 2026-12-25 in a 1600x900 window. Nothing was drawn or edited by hand.

Command, from the project folder (Git Bash, with the studio's isolated Godot wrapper):

```sh
bash "$GODOT_ISO" --path . --resolution 1600x900 -- --ronin-shots="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-beyond-earth/docs/screenshots"
```

With a plain Godot install: `godot --path . --resolution 1600x900 -- --ronin-shots="<absolute folder>"`.
The tour (`_tour()` in `src/game/main.gd`) starts a campaign on seed 2026 through the title screen and
the new-campaign card, opens screens through the same functions their keys call, and fast-forwards 70
cycles with the scripted player (`Autopilot`) making the Directorate's choices.

| File | What it shows |
|---|---|
| `01-title.png` | Title screen. The backdrop is a real generated galaxy (seed 1969, 520 stars, 714 lanes) with the four home stars ringed. CONTINUE describes the autosave left by an earlier tour run. |
| `02-new-campaign.png` | The new-campaign card ("The Directorate's charter"): seed, galaxy size, number of civilisations, which victories count, the mission brief. |
| `03-galaxy-fog.png` | Cycle 1 of the campaign: Sol with its three fleets, the directorate's territory hatched in orange, the neighbouring stars charted down their lanes and every other star a faint unknown dot. HUD with stocks and income, sheet index, mission brief, selection panel, log. |
| `04-system-chart.png` | Sol's system chart: orbits to scale on a log axis, seven planets with type, size and habitability, the asteroid belt (hatched band), Earth selected, the planet table, Earth's colony and the shipyard. |
| `05-ship-designer.png` | Ship designer with the PICKET class loaded: frigate hull blueprint with module codes and leader lines, hull buttons (MONITOR locked), slot choices, and the figures of the drawing. |
| `06-research.png` | Research programme at cycle 71 as a PERT chart: 18 technologies in five fields, known, available and locked boxes, Cultural Exchange in progress, the Long Baseline victory project, laboratory grants. |
| `07-diplomacy.png` | Diplomacy at cycle 71 with the Tavhar Hegemony (the only civilisation met so far): relation, opinion as a list of reasons, treaties with the opinion each still needs, war, gifts. |
| `08-encounter-report.png` | Encounter report of the battle at Traulshaen (cycle 58, the Directorate against Quiet Builder Sentinels): sides, hull per round, round summaries and the fire log with every roll. |
| `09-late-galaxy.png` | Cycle 71, framed on every star charted so far (key G): the Directorate's territory in orange, the Tavhar's in rose, surveyed systems ringed, fleets on lanes. The mission brief is complete and folded. |
| `10-event-card.png` | A decision raised by an event at cycle 52: the Migrant Flotilla, with its two choices and the default if left open. |
| `11-pause-menu.png` | Pause menu (Esc) over the chart at cycle 71. |
| `12-huge-galaxy.png` | A new campaign on a HUGE galaxy (2400 stars, seed 2026), zoomed out to the whole spiral with distance rings: everything but Sol's lanes is still unknown. |

The tour also measured frame times; the figures are in `ronin.project.json` (`performance`) and in
`STATUS.md`.

The twelve were captured again by the reviewer with the same command for version 0.1.1, after the
review fixes (VERIFICATION.md). `03` to `12` came out byte for byte the same as the builder's
captures; `01` and `02` differ only in the title's version label (v0.1.1) and the slowly turning
backdrop.

## Review captures

Two captures taken by the reviewer (independent review, wave 2) with `tests/review_capture.gd`, which
runs the real main scene in a 1600x900 window and sends the clicks and keys through
`Input.parse_input_event`, as a player's would reach the game:

```sh
bash "$GODOT_ISO" --path . --resolution 1600x900 -s res://tests/review_capture.gd -- --out="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-beyond-earth/docs/screenshots"
```

| File | What it shows |
|---|---|
| `review-double-click-sol.png` | Sol's system chart at cycle 1 of seed 2026, opened by two clicks on the star itself while the Directorate's three fleets are docked there. Before the review fix those clicks selected a fleet and the chart never opened. |
| `review-sheet-refusal.png` | The ship designer after SAVE CLASS with the name of a class already in service (PATHFINDER): the refusal, "A design named PATHFINDER already exists.", is written in the sheet's title line in the alert colour. Before the fix it was only heard, as the error sound. |
