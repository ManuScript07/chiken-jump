#!/usr/bin/env bash
# Runs every test that needs no display, several at a time.
#   tools/run_tests.sh                   all headless tests
#   tools/run_tests.sh course_tests ...  selected tests
#   tools/run_tests.sh campaign_walkthrough:workshop   a test with an argument
# GODOT sets the engine binary, JOBS the number of parallel tests.
set -uo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-godot}" GODOT_MCP_RUNTIME=0
JOBS="${JOBS:-2}"
LOGS="$(mktemp -d)"
export LOGS

# These compare rendered pixels or need an audio device. See docs/DEVELOPMENT.md.
needs_device=" carousel_render_tests corner_lighting_tests music_tests render_quality_tests render_regression_tests room_render_tests room_surface_tests shadow_antialiasing_tests ui_art_tests "

run_one() {
	local name="${1%%:*}" log="$LOGS/$1.log" code=0 args=()
	[[ "$1" == *:* ]] && args=(-- "${1#*:}")
	mkdir -p "$LOGS/$1"
	# Each test gets its own user:// folder.
	XDG_DATA_HOME="$LOGS/$1" timeout 180 "$GODOT" --headless --path . --fixed-fps 60 \
		--script "res://tests/$name.gd" "${args[@]}" >"$log" 2>&1 || code=$?
	# Godot can exit with zero after a script error, so check the output too.
	if [ "$code" -ne 0 ] || grep -qE '^FAIL|SCRIPT ERROR|Parse Error' "$log" || ! grep -qE 'PASS|RESULT: 0 failures' "$log"; then
		echo "FAILED  $1 (exit $code)"
		grep -E -A3 '^FAIL|SCRIPT ERROR|Parse Error' "$log" | head -n 40
		return 1
	fi
	echo "ok      $1"
}
export -f run_one

if [ "$#" -gt 0 ]; then
	names=("$@")
else
	names=(automated_walkthrough)
	# The pilot walks through every chapter on its own, so no run is too long.
	while read -r chapter; do names+=("campaign_walkthrough:$chapter"); done < <(sed -n 's/^id = "\(.*\)"$/\1/p' assets/campaign.tres)
	for file in tests/*_tests.gd; do
		name="$(basename "$file" .gd)"
		[[ "$needs_device" == *" $name "* ]] || names+=("$name")
	done
fi

if printf '%s\n' "${names[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one "$1"' _ {}; then
	echo "All ${#names[@]} tests passed."
	rm -rf "$LOGS"
else
	echo "Some tests failed. Logs: $LOGS"
	exit 1
fi
