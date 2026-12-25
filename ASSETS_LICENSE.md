# Assets licence

The original assets of Ronin: Beyond Earth are licensed under the
**Creative Commons Attribution 4.0 International licence (CC BY 4.0)**:
https://creativecommons.org/licenses/by/4.0/

You may share and adapt them for any purpose, including commercially, as long as you give appropriate
credit ("Ronin: Beyond Earth, RONIN Labs and contributors, CC BY 4.0"), link to the licence, and say
whether you changed them.

## What counts as an asset here

* The music loop and the eleven sound cues. They are not files: `src/audio/synth.gd` generates them
  when the game starts. The generated sound is the asset; the generator code is under the MIT licence
  like the rest of the code.
* `icon.svg`.
* The drawings the game produces at run time (galaxy and system charts, blueprints, emblems, the
  research chart) as images, for example the screenshots in `docs/screenshots/`.
* The written setting: the names and descriptions of the Meridian Directorate, the Vell Choir, the
  Oruun Exchange, the Tavhar Hegemony, the Quiet Builders and their Sentinels, and the event texts.

Every asset is listed in [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).

## What is not covered

* The fonts in `assets/fonts/` keep their own licence, the SIL Open Font License 1.1 (see the
  `OFL-*.txt` files next to them).
* The code (everything ending in `.gd`, the scenes and the project file) is under the MIT licence in
  [LICENSE](LICENSE).
* Vendored addons keep their own licences; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
