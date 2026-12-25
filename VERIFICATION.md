# Verification: Ronin: Beyond Earth (G06)

| | |
|---|---|
| Reviewer | verify agent, wave 2 (independent: did not build the game) |
| Date | 2026-12-25 |
| Reviewed | version 0.1.0, commit `272f46b` (branch `master`, 9 commits, clean tree) |
| Result | fixes released as 0.1.1 (commits `3904f9a` to the commit that adds this file) |
| Verdict | **verified with issues** |

The builder's claims hold: a fresh clone imports, passes every test, launches and plays; the twelve
screenshots are real captures of the current build (ten of them reproduced pixel for pixel); the
timings and the release archive reproduce. Playing through the interface with real input events
found one real interaction bug the 83 tests had missed (a double click on a star with docked fleets
never opened its chart, which every campaign meets at Sol), two smaller interface defects and a gap in
save validation. All four are fixed in 0.1.1 with regression tests. What remains open is listed at the
end; none of it blocks play.

## Environment

- Windows 11 Pro 10.0.26300, Git Bash; a shared machine (other agents' builds ran at the same time:
  the processor was at 100% during the first runs and 36 to 71% busy when sampled later).
- Godot 4.5.1.stable.official.f62fdbde1, always through the studio's isolation helper
  (`bash "$GODOT_ISO" ...`, user data in the project's `.godot-home/`).
- NVIDIA GeForce RTX 5070 Ti, driver 621.40, OpenGL 3.3 (GL Compatibility renderer).
- `tools/mem-guard.sh 3` before every heavy step: always "go" (21 to 31 GB available).
- Every Godot process the review started exited by itself (headless runs, `--quit-after`, tour and
  capture scripts that quit when done). No servers or ports were used.

## 1. Newcomer path on 0.1.0 (fresh clone)

`git clone` of the project into a git-ignored scratch folder, then the README's steps there.

| Command (in the clone) | Result |
|---|---|
| `bash "$GODOT_ISO" --headless --path . --import` | exit 0, no errors, 13.8 s |
| `bash tests/run.sh` | **RESULT: 83 passed, 0 failed, 619 checks, 40.2 s, exit code 0.** One engine `ERROR:` line, the expected one (test_settings feeds a damaged file). Same tests and checks as the committed `tests/last-run.txt`; only timings differ (claimed 25.0 s; the processor was at 100%). |
| `bash "$GODOT_ISO" --path . --quit-after 900` and `tools/winshot.ps1` | window opened on the title screen (no CONTINUE: no autosave yet), log holds only the engine banner, exited by itself |
| `bash "$GODOT_ISO" --path . --resolution 1600x900 -- --ronin-shots=<scratch>/tour` | 12 captures in 16 s, no errors. Frame times with the processor at 100%: standard still mean 1.56 ms (worst 4.22), moving 4.19 (6.17), zoomed on Sol moving 6.21 (8.69), huge still 1.07 (2.55), huge moving 4.43 (5.67); claimed means 0.70 to 2.76 ms |
| pixel comparison of the 12 committed PNGs with that fresh tour (review script `imgdiff.gd`) | `03` to `12`: **0 pixels differ**. `01-title`: 2.277% (the backdrop turns slowly, and the fresh clone had no autosave yet, so no CONTINUE line); `02-new-campaign`: 0.369% (the same, behind the dimmed card) |
| `bash "$GODOT_ISO" --headless --path . -s res://examples/headless_campaign.gd -- --seed=2026 --size=1 --cycles=200` | the same game as printed in `examples/README.md` (victory LONG BASELINE at cycle 128, 23 colonies, 15 outposts, 18 of 18 technologies, 2514 credits); only the timing differs (mean cycle 12.30 ms) |
| same script with `-- --bench` (processor at 100%) | means small 10.13 ms, standard 9.81, large 17.56, huge 33.77 (worst 100.29); generation 64, 78, 172, 760 ms. Claimed means 7.16, 8.22, 10.54, 21.39 ms |
| `git archive --format=zip --prefix=ronin-beyond-earth-0.1.0/ -o <scratch>/check.zip 272f46b` | SHA-256 `3100f7c6092bd88f6ad2430c127983532ebebf49462132dc0a513d61366bd179`, the same as the archive in `builds/ronin-beyond-earth/`; `SHA256SUMS.txt` there matched every file |

## 2. Playing through the interface with real input

Review scripts drove the real main scene with `Input.parse_input_event`, so clicks and keys passed
through Godot's own GUI routing (the project's tests call `_unhandled_input` directly).

`ui_input.gd` (headless): every check passed on 0.1.0 and again on 0.1.1. A click on NEW CAMPAIGN opens
the charter card; typing `4711` in the seed field; BEGIN; Enter ends a cycle; R opens research and Esc
closes it; Esc pauses and Enter on the pause menu activates RESUME without ending a cycle; Tab selects
a fleet; a click on END CYCLE; wheel zoom over the chart; a click and a second click on a star without
fleets open its chart; a right click sets a course; holding the right arrow pans; typing R, P, L in the
designer's class name stays in the field; Esc leaves the designer; the SETTINGS music slider writes
`user://settings.cfg` (0.25) and sets the Music bus to -12.04 dB; no engine errors.

`session.gd` (headless): a campaign (seed 4711) played only by clicks and keys to cycle 61: explore
(Tab, X), research (a click on a technology box, RESEARCH THIS), build (V, BUILD), a course by right
click, colonise KHIABA III by double click and COLONISE WITH (1 colony to 2), two decision cards answered
by clicking an option, SAVE GAME and SAVE HERE, LOAD restoring slot 1 field for field (cycle 62 before,
61 after), a damaged slot 2 listed DAMAGED and refused ("The save is damaged: its checksum does not
match its contents."), and a gift: P, GIFT 25 moved 25 credits to the Tavhar (1563 to 1538) and was
remembered (+2.5). Set-up, labelled as such: this player met nobody in 60 cycles, so first contact
was forced for the gift step, as the project's own diplomacy tests do.

On 0.1.0 this session failed at cycle 5: "a double click on KHIABA opens its chart", with COLONY 1
docked there. That led to the main bug below. After the fix all 16 checks pass, including a double
click on Sol with three fleets docked and a click on the fleet marker above Sol.

## 3. Simulation and saves

| Check (review script) | Result |
|---|---|
| Long round trips (`saves.gd` part 1): every 10 cycles (30 on the huge galaxy) the state is encoded as a save, decoded and its digest compared with the original's | seed 3 small, 300 cycles, 30 round trips; seed 2026 standard, 300 cycles, 30; seed 4242 standard with every victory on, LONG BASELINE at cycle 140, 14; seed 11 huge, 120 cycles, 4. **0 refused, 0 digest mismatches, 0 engine errors** |
| Saves with orders pending (part 2): saved at cycle 26 right after the scripted player gave that cycle's orders, before the cycle ended; the saved copy and the original both played to cycle 67 | seeds 5, 82 and 2026: identical states, 0 errors |
| Crafted, checksum-valid saves (part 3) | 15 impossible states accepted by the loader (a derelict at star -1, a proposal from civilisation -1, a battle side without `colony` and `dealt`, a design owned by another civilisation, a live ship in a dead fleet, two homeworlds, a colony and an outpost on one planet, credits near the 64-bit limit, a 100,000-character design name, a log entry for civilisation 9, tier-4 research without prerequisites, a slip at a star without a yard, a dead player in an unfinished game, BBCode in the log, every ship at 0 hull). Each played 3 cycles and saved again with **0 engine errors**: the simulation is robust to them |
| The same crafted contents shown by the interface (`ui_input.gd`) | the battle side without `colony`: **script error** "Invalid access to property or key 'colony'" at `reports_sheet.gd:152`; unknown log kinds and civilisation 9 in the log sheet: no error. The fire log is a RichTextLabel with BBCode off |
| Validator ranges against legitimate play | memory caps (at most 60), plague and flare lengths (3 to 4) and the other ranges cover what long games produce |
| Spiral arms (`arms.gd`): share of stars within an arm's band against a featureless disc | seed 2026 standard 0.398 against 0.220 (1.81 times; 4 arms, pitch 14.0 degrees); seed 1969 standard 1.97; seed 2026 huge 1.84; seed 7 huge 2.20 (2 arms, 11.1 degrees); seed 54 large 1.93. The arms exist but are tightly wound and read weakly |
| Audio (`audio.gd`), an independent click measure (largest second difference of the waveform) | music 0.0275, cues 0.0019 to 0.1574: consistent with tonal content, no discontinuities. A 2 ms loudness-rise measure is not meaningful for the 55 and 82.5 Hz drones (it fires at zero crossings), so the builder's own thresholds were kept |

## 4. Code review

- **Architecture.** The simulation is plain RefCounted code over packed arrays with a fixed phase
  order and seeded PCG32 streams; the interface only calls `Orders` functions, the same ones the AI
  uses. Clear and testable; the save-reload-continue test and the review's 78 round trips back the
  determinism claim on one machine.
- **Performance hot spots.** `fleets_at`, blockade and route checks are linear scans per call; for a
  turn-based game at these sizes they cost a few milliseconds a cycle (measured above). Rendering uses
  one MultiMesh for stars; frame times stayed under 9 ms even with the processor at 100%.
- **Security boundaries.** No networking, no `OS.execute` or `shell_open`, no file paths outside
  `user://` (except the folder given on the command line in capture mode). Saves are read with
  `bytes_to_var` (objects never decoded), are size-capped at 64 MiB, checksummed, and validated field
  by field before anything reaches the game; writes go through a read-back temporary file and keep a
  `.bak`. The gap found (battle sides) is fixed; cross-reference
  checks remain partial (open issue below).
- **Licences.** Code MIT, original assets CC BY 4.0, fonts (Space Mono, Jost) SIL OFL 1.1 with their
  licence texts in `assets/fonts/`, vendored Ronin Sim and RoninCapture MIT; all listed in
  `THIRD_PARTY_NOTICES.md`. Nothing found without a licence.
- **Open-source files.** LICENSE, ASSETS_LICENSE, README, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY,
  CHANGELOG, ROADMAP, THIRD_PARTY_NOTICES, ARCHITECTURE, a CI workflow: all present.
- **Design bar.** The 1960s chart direction is held throughout: matte black, cream hairlines, mono
  figures, one orange accent, restrained civilisation colours, no glows or gradients, no default
  theme left. Weak points: the spiral arms read weakly, and a few overlaps on the chart (lane lines
  through star names, a distance-ring label under the mission brief's edge at cycle 1).
- **Smaller notes.** `tests/run.sh` said the exit code was 1 on failure (it is the failure count;
  fixed). The README's first import lacked `--headless`, which opens the editor window (fixed). The
  runner accepts an expected engine error by count, not by content (open, low). QUIT and QUIT TO
  TITLE ask no confirmation (open, low).

## 5. Screenshots checked

Every listed PNG was opened and compared with its caption.

| File | Real | Note |
|---|---|---|
| `01-title.png` | yes | Matches its caption. Re-captured for 0.1.1 with the tour's command (version label); differs from the builder's only in that label and the turning backdrop |
| `02-new-campaign.png` | yes | Matches. Re-captured for 0.1.1 the same way |
| `03-galaxy-fog.png` | yes | Matches; reproduced pixel for pixel before and after the fixes |
| `04-system-chart.png` | yes | Matches; pixel for pixel |
| `05-ship-designer.png` | yes | Matches; pixel for pixel |
| `06-research.png` | yes | Matches; pixel for pixel |
| `07-diplomacy.png` | yes | Matches; pixel for pixel |
| `08-encounter-report.png` | yes | Matches; pixel for pixel |
| `09-late-galaxy.png` | yes | Matches; pixel for pixel |
| `10-event-card.png` | yes | Matches; pixel for pixel |
| `11-pause-menu.png` | yes | Matches; pixel for pixel |
| `12-huge-galaxy.png` | yes | Matches; pixel for pixel. The huge galaxy reads as a ringed disc more than an obvious spiral |
| `review-double-click-sol.png` | yes | Taken by the reviewer (`tests/review_capture.gd`): Sol's chart opened by two real clicks on the star with three fleets docked |
| `review-sheet-refusal.png` | yes | Taken by the reviewer: the designer's title line shows "A design named PATHFINDER already exists." in the alert colour |

The two review captures came out byte for byte the same in two hashed runs (SHA-256
`e258ca3a...92f8` and `904f7472...72bb`).

## 6. Fixes (0.1.1)

| Commit | Fix |
|---|---|
| `3904f9a` | **Docked fleets picked at their marker.** Docked fleets are drawn 11 px above their star but were picked within 11 px of the star's centre, so a click on such a star selected a fleet and a double click never opened its chart (Sol at the start of every campaign; any world a colony ship reached). `GalaxyView.marker_position` now gives the drawn position and the pick uses it (radius 8 px). **Order answers on sheets:** the HUD's message line is drawn under sheets, so an order refused on a sheet was only heard as the error sound; each sheet now writes the answer in its title line. **END CYCLE over a sheet:** the button stays in view above sheets but did nothing there; it now closes the sheet and ends the cycle (Enter still does nothing in a sheet). Tests added to `test_ui`. |
| `d933217` | **Save validation:** battle sides must carry `colony` and `dealt`, which the reports sheet reads; the crafted save above is now refused ("The save's reports are malformed: a battle side is malformed"). Test added to `test_save`. |
| `00ded18` | README import with `--headless`; `tests/run.sh` exit-code comment; ARCHITECTURE notes; `docs/DECISIONS.md` R1 to R6. |
| `a24bef3` | `tests/review_capture.gd` and the two review screenshots. |
| `ac1903f` | `test_ui`: a gift through the diplomacy sheet (the gift order was listed as untested). |
| `9988a91` | Version 0.1.1: title label, CHANGELOG, re-captured `01` and `02`, STATUS, manifest. |

Each new test was first run against the unfixed 0.1.0 clone: `test_mouse_on_the_chart` failed with
"a double click on a star with docked fleets opens its chart: got , want system", the sheet test
failed (the sheet had no answer line), and `test_wrong_types_and_values_are_refused` failed with "a
battle side without its colony flag is refused". So the tests catch the bugs they were written for.
(The gift test was added later; it exercises an order that already worked.)

## 7. After the fixes

| Command (project folder unless noted) | Result |
|---|---|
| `bash tests/run.sh` | **RESULT: 85 passed, 0 failed, 635 checks, 30.2 s, exit code 0** (13 suites; the one expected `ERROR:` line). `tests/last-run.txt` |
| `bash scratch/review/run.sh session.gd` and `ui_input.gd` | 16 of 16 and 29 of 29 checks pass, including the double click on Sol, END CYCLE over the research sheet, the refusal written on the designer, and the crafted battle side now refused by the loader |
| tour into scratch, then `imgdiff.gd` | `03` to `12`: 0 pixels differ from the builder's captures |
| tour into `docs/screenshots` (the README command) after the version change | `03` to `12` byte-identical (git shows no change); `01` and `02` changed: version label and backdrop. Frame times: standard still mean 0.71 ms (p95 0.99, worst 1.17), moving 1.78 (2.37, 3.32), zoomed on Sol moving 2.78 (3.46, 4.38), huge still 0.68 (1.06, 1.70), huge moving 2.62 (3.79, 4.46) |
| `bash "$GODOT_ISO" --path . --resolution 1600x900 -s res://tests/review_capture.gd -- --out=.../docs/screenshots` | the two review captures; "3 fleets docked at Sol; after the double click the open sheet is 'system'". Two of three runs printed Godot's "ObjectDB instances leaked at exit" warning when the capture script quit (not with `--verbose`, and not in the game's own runs) |
| `bash "$GODOT_ISO" --headless --path . -s res://examples/headless_campaign.gd -- --bench` (processor 62 to 71% busy) | means small 6.79 ms (p95 11.76, worst 18.00), standard 9.22 (14.42, 19.15), large 11.97 (19.90, 24.75), huge 27.50 (40.03, 44.48) |
| `git archive --format=zip --prefix=ronin-beyond-earth-0.1.1/ -o <scratch>/candidate.zip HEAD` at `9988a91`, unzipped, then `bash tests/run.sh` inside it | **RESULT: 85 passed, 0 failed, 635 checks, 27.6 s, exit code 0** |
| `bash "$GODOT_ISO" --path . --quit-after 600` inside the unzipped archive | exit 0 after 600 frames; the log holds only the engine banner |

The release archive in `builds/ronin-beyond-earth/` is built from the final commit (the one that adds
this file, which differs from `9988a91` only in this file and in the wording of one line of
`ronin.project.json`). That archive was checked the same way; the result is in
`builds/ronin-beyond-earth/BUILD.txt`.

## 8. Open issues

| Severity | Issue |
|---|---|
| medium | No human play session. Game feel and balance are checked only by the scripted player and the review's scripted real-input campaign, which found an interaction bug the 83 tests had missed; more such issues may remain. |
| low | QUIT and QUIT TO TITLE ask for no confirmation; orders given since the last autosave (end of the previous cycle) are lost. |
| low | The save validator checks types, sizes and ranges but not cross-references; the 15 crafted impossible states above load and play without engine errors, so the risk is limited to hand-edited files. |
| low | Determinism across operating systems is untested: the galaxy is regenerated with the platform's floating-point maths and checked against a fingerprint, so a save moved between operating systems could be refused. |
| low | The spiral arms read weakly (1.8 to 2.2 times a featureless disc near the arms); the huge galaxy looks like a ringed disc. A design decision for the owner (DECISIONS R6). |
| low | Minor overlaps on the chart: lane lines through star names; a distance-ring label under the mission brief's edge at cycle 1. |
| low | No native builds (export templates are not installed) and the GitHub Actions workflow has never run. |
| low | The test runner accepts an expected engine error by count, not by content, so in `test_damaged_file_gives_defaults` a different error could take the expected one's place unnoticed. |

## 9. Verdict

**Verified with issues.** The build, the tests, the launch, the screenshots and the timings reproduce
as claimed. The defects found by playing through the interface are fixed in 0.1.1 and covered by
tests. The open issues are low except the absence of a human play session.

## Review scripts

The one-off review scripts named above (`run.sh`, `ui_input.gd`, `session.gd`, `saves.gd`, `arms.gd`,
`audio.gd`, `imgdiff.gd`, `regions.gd`) are kept, git-ignored, in `scratch/review/` of the reviewed
working copy; run them with `bash scratch/review/run.sh <script>`. They are not part of the repository
or the release. Their lasting checks were turned into tests (`test_ui`, `test_save`) and into
`tests/review_capture.gd`. The fresh clone, the unzipped archives and the captured images were deleted.
