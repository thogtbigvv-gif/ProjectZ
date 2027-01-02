#!/usr/bin/env bash
# Runs every suite in parallel. Fails on failed checks and on any engine error or warning.
#   tests/run.sh [suite ...]      GODOT=/path/to/godot tests/run.sh
set -u
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
suites=("$@")
# The longest first, so that no core waits for the last one.
[ ${#suites[@]} -eq 0 ] && suites=(floors events winter season long_night shut_in save scavenging population horde renewal economy home house functions knowledge crafting day_plan consistency design subtitles appearance sister together rest interaction inventory_screen loot footprints combat moves skills practice windows district story zombie sound day_night touch furniture condition session project player camera inventory items iso performance)
limit="${LIMIT:-150}"                                # seconds; a suite that hangs has failed
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
"$godot" --headless --path . --import >"$logs/import" 2>&1
run() { timeout "$limit" "$godot" --headless --fixed-fps 60 --path . tests/run_tests.tscn -- "$1" >"$logs/$1" 2>&1; }
export -f run
export limit godot logs
# As many side by side as there are cores. Performance is timed alone, below.
printf '%s\n' "${suites[@]}" | grep -vx performance | xargs -P "$(nproc)" -I{} bash -c 'run {}'
for suite in "${suites[@]}"; do
	[ "$suite" = performance ] && "$godot" --headless --fixed-fps 60 --path . tests/run_tests.tscn -- performance >"$logs/performance" 2>&1
done
status=0
grep -E 'ERROR|WARNING' "$logs/import" && status=1
for suite in "${suites[@]}"; do
	echo "== $suite"
	grep -vE '^$|^Godot Engine' "$logs/$suite"
	grep -q 'RESULT: [1-9][0-9]* checks, 0 failed' "$logs/$suite" || status=1
	grep -qE 'ERROR|WARNING|leaked' "$logs/$suite" && status=1
done
[ $status -eq 0 ] && echo "ALL SUITES PASSED" || echo "SOMETHING FAILED"
exit $status
