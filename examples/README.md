# Examples

## `headless_campaign.gd`

Plays a whole campaign without a window: the scripted player (`Autopilot`) runs the Directorate
against the AI civilisations, through the same simulation the game uses.

```sh
godot --headless --path . -s res://examples/headless_campaign.gd -- --seed=2026 --size=1 --cycles=200
godot --headless --path . -s res://examples/headless_campaign.gd -- --seed=7 --size=3 --victories=0
godot --headless --path . -s res://examples/headless_campaign.gd -- --bench
```

Options: `--seed`, `--size` (0 small, 1 standard, 2 large, 3 huge), `--civs` (1 to 3), `--cycles`,
`--victories` (a bit mask: 1 Long Baseline, 2 Concord, 4 Dominance; 0 switches them off).
`--bench` plays 100 cycles on every galaxy size and prints the time each cycle took to resolve.

Output of the first command on the build machine (2026-12-25):

```
STANDARD galaxy, 520 stars, seed 2026: generated in 63 ms; 127 cycles resolved, mean 9.40 ms, p95 15.11 ms, worst 17.94 ms
cycle 128. player: 23 colonies, 15 outposts, 18 of 18 technologies, 2514 credits
  TAVHAR: alive, 20 colonies, met yes
  ORUUN: alive, 12 colonies, met yes
  VELL: alive, 19 colonies, met yes
VICTORY (LONG BASELINE): The Long Baseline Array is complete. The Directorate hears the Quiet Builders' archive first.
```
