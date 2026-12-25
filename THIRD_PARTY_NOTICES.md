# Third-party notices

Everything in this repository that was not written for it, with its licence. Nothing else is bundled,
and the game downloads nothing at run time.

## Engine

| Component | Version | Licence | Notes |
|---|---|---|---|
| Godot Engine | 4.5.1-stable (official, standard build) | MIT, https://godotengine.org/license | Not bundled. The game is a Godot project and needs the engine to run. Godot's own third-party components are listed in its `COPYRIGHT.txt`. |

## Vendored addons

| Addon | Folder | Source | Licence |
|---|---|---|---|
| Ronin Sim 0.1.0 | `addons/ronin_sim/` | RONIN Labs `godot-addons/ronin-sim`, copied unchanged from commit `fcf609918b3274d4b13e34d5a46e8ac7baf0325b`. The upstream repository has moved on since (its HEAD read `cad028557520b7740125e17f729d88386e891d67` on 2026-12-25); this copy was not updated. | MIT, `addons/ronin_sim/LICENSE.md`, Copyright (c) 2026 RONIN Labs and the Ronin Sim contributors |
| RoninCapture | `addons/ronin_capture/ronin_capture.gd` | RONIN Labs studio tool `tools/godot/ronin_capture.gd`, copied unchanged (byte-identical on 2026-12-25). Used only when the game is started with `--ronin-shots=<dir>`. | MIT, RONIN Labs |

The game uses `RoninRng` (PCG32 and the stateless `hash_u32` / `hash_unit`) from Ronin Sim. The other
Ronin Sim classes are present but unused.

## Fonts

| Font | Files | Copyright | Licence |
|---|---|---|---|
| Space Mono (Regular, Bold) | `assets/fonts/SpaceMono-Regular.ttf`, `assets/fonts/SpaceMono-Bold.ttf` | Copyright 2016 The Space Mono Project Authors (https://github.com/googlefonts/spacemono) | SIL Open Font License 1.1, full text in `assets/fonts/OFL-SpaceMono.txt` |
| Jost (variable) | `assets/fonts/Jost-Variable.ttf` | Copyright 2020 The Jost Project Authors (https://github.com/indestructible-type) | SIL Open Font License 1.1, full text in `assets/fonts/OFL-Jost.txt` |

Both fonts come from the Google Fonts GitHub repository (`google/fonts`, branch `main`):
`ofl/spacemono/SpaceMono-Regular.ttf`, `ofl/spacemono/SpaceMono-Bold.ttf` and `ofl/jost/Jost[wght].ttf`
(saved as `Jost-Variable.ttf`), each with its folder's `OFL.txt`. The font data is unmodified.

## Original assets

The game's own music, sounds, icon, drawings and texts are original and licensed CC BY 4.0; see
[ASSETS_LICENSE.md](ASSETS_LICENSE.md) and [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).

## Data and references

Star-class frequencies (O 0.00003 %, B 0.12 %, A 0.61 %, F 3.0 %, G 7.6 %, K 12 %, M 76 %) are facts
quoted from Wikipedia's "Stellar classification" article, which cites G. LeDrew, "The Real Starry
Sky", Journal of the Royal Astronomical Society of Canada, 2001. No text or table was copied.
