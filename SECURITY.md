# Security policy

## Supported versions

| Version | Supported |
|---|---|
| 0.1.x | yes |

## What matters here

Ronin: Beyond Earth is an offline, single-player game. It opens no network connection and runs no
code from files. The parts that read untrusted input are:

* **Save files** (`user://saves/*.rbe`), which players may exchange. `SaveIO` checks the magic,
  version, size and SHA-256 checksum, decodes with `bytes_to_var` (never `bytes_to_var_with_objects`),
  and validates the type, size and range of every field before the game sees it.
* **The settings file** (`user://settings.cfg`), which is local and written by the game itself. It is
  parsed by Godot's `ConfigFile`, then every value is type- and range-checked and falls back to its
  default. It is not meant to be exchanged; treat a settings file from someone else like any other
  configuration file from an unknown source.

A save or settings file that crashes the game, hangs it, makes it allocate without limit, or makes it
run code is a security bug. So is anything that writes outside Godot's user data folder.

## Reporting

Please do not post a working exploit in a public issue. Open an issue titled "Security: private
report requested" (without details) and a maintainer will arrange a private channel, or use the
repository host's private vulnerability reporting if it is enabled.

Include the Godot version, your operating system, the file that triggers the problem (or how to make
it), and what happens. We aim to answer within two weeks. Fixes are released with a note in
`CHANGELOG.md` and credit to the reporter if they want it.
