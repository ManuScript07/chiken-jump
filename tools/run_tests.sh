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
	local name="${1%%:*}" label="${1//:/_}" code=0 args=()
	local log="$LOGS/$label.log" profile="$LOGS/$label"
	[[ "$1" == *:* ]] && args=(-- "${1#*:}")
	mkdir -p "$profile" || return 1
	# Native Windows Godot uses APPDATA, including when started by Git Bash.
	if [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then
		profile="$(cygpath -am "$profile")" || return 1
	fi
	XDG_DATA_HOME="$profile" APPDATA="$profile" LOCALAPPDATA="$profile" timeout 180 "$GODOT" --headless --path . --fixed-fps 60 \
		--script "res://tests/$name.gd" "${args[@]}" >"$log" 2>&1 || code=$?
	# Godot can exit with zero after a script error, so check the output too.
	# save_file_tests deliberately loads a truncated ConfigFile.
	local errors='^FAIL|SCRIPT ERROR|Parse Error|^ERROR:'
	local expected='^$'
	if [[ "$name" == save_file_tests ]]; then
		expected='^ERROR: ConfigFile parse error at <string>:0: Unexpected EOF while parsing simple tag\.'
	fi
	if [ "$code" -ne 0 ] || grep -E "$errors" "$log" | grep -vE "$expected" >"$log.errors" || ! grep -qE 'PASS|RESULT: 0 failures' "$log"; then
		echo "FAILED  $1 (exit $code)"
		grep -E -A3 "$errors" "$log" | head -n 40
		return 1
	fi
	# These belong to whoever plays. A test that is started by hand must not touch them.
	local saves
	saves="$(cd "$LOGS/$label" && find . -name challenges.cfg -o -name journal.cfg -o -name options.cfg -o -name arcade_record.cfg -o -name ghost_record.cfg)"
	if [ -n "$saves" ]; then
		echo "FAILED  $1 (writes to the saves of the player: $(basename -a $saves | tr '\n' ' '))"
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
