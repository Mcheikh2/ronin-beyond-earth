#!/usr/bin/env bash
# Runs every test suite headless and saves the output to tests/last-run.txt.
# The exit code is the runner's: 0 when every check passed, else the number of failed tests (at most 125).
# Usage: bash tests/run.sh            (uses $GODOT_ISO if set, else $GODOT, else "godot")
set -u
cd "$(dirname "$0")/.."
if [ -n "${GODOT_ISO:-}" ]; then
	RUN=(bash "$GODOT_ISO")
else
	RUN=("${GODOT:-godot}")
fi
"${RUN[@]}" --headless --path . --import > /dev/null 2>&1
"${RUN[@]}" --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt 2>&1
code=$?
tail -n 25 tests/last-run.txt
echo "exit code: $code"
exit $code
