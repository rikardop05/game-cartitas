#!/usr/bin/env bash
# Shared Godot test battery for CI (.github/workflows/ci.yml) and the pre-push hook.
# Runs run_tests, every tests/smoke_*.gd (glob, so new smokes are picked up automatically),
# the HUD/board regressions and the generation probe. A check fails when the exit code is
# non-zero, the expected "OK" marker is missing, OR the output has a "SCRIPT ERROR" /
# "Parse Error" line (Godot can exit 0 with a script error).
#
# Usage: tools/run_battery.sh            (GODOT_BIN, else ./godot, else the Windows console exe)
# Env:   GODOT_BIN=path   BATTERY_LOG=file   BATTERY_TIMEOUT=seconds per check (default 1500)
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -n "${GODOT_BIN:-}" ]; then
	GODOT="$GODOT_BIN"
elif [ -f "$ROOT/godot" ]; then
	GODOT="$ROOT/godot"
else
	GODOT="$ROOT/Godot/Godot_v4.7-stable_win64_console.exe"
fi
if [ ! -f "$GODOT" ]; then
	echo "battery: Godot not found at '$GODOT'. Set GODOT_BIN." >&2
	exit 2
fi
# Hermetic user data: Godot resolves user:// from APPDATA (Windows) / XDG_DATA_HOME (Linux, macOS
# uses HOME), so the whole battery runs against an empty, throwaway user dir. The player's real
# save (orientation, locale, progress...) can then neither change a result nor be modified by a
# test, and the game starts from its known defaults (portrait, pt, gyro on). No game code changes.
# BATTERY_REAL_USER_DATA=1 opts out (debugging only).
SANDBOX=""
if [ "${BATTERY_REAL_USER_DATA:-0}" != "1" ]; then
	SANDBOX="$(mktemp -d -t cartitas-userdata.XXXXXX)"
	trap 'rm -rf "$SANDBOX"' EXIT
	if command -v cygpath >/dev/null 2>&1; then
		SANDBOX_NATIVE="$(cygpath -w "$SANDBOX")"
	else
		SANDBOX_NATIVE="$SANDBOX"
	fi
	export APPDATA="$SANDBOX_NATIVE" XDG_DATA_HOME="$SANDBOX_NATIVE" XDG_CONFIG_HOME="$SANDBOX_NATIVE" XDG_CACHE_HOME="$SANDBOX_NATIVE"
fi
LOG="${BATTERY_LOG:-$(mktemp -t cartitas-battery.XXXXXX)}"
TIMEOUT="${BATTERY_TIMEOUT:-1500}"
CRASH_RETRY="smoke_back_nav"   # checks allowed one retry on a native crash (exit 139); see O-41
: > "$LOG"
failed=()
passed=0

run() { # name, ok-regex, godot args...
	local name="$1" ok="$2"; shift 2
	local out code
	out=$(timeout "$TIMEOUT" "$GODOT" --path "$ROOT" "$@" 2>&1)
	code=$?
	{ echo "== $name (exit $code)"; echo "$out"; } >> "$LOG"
	# O-41: smoke_back_nav hits a native Godot 4.7 SIGSEGV under load (no script error; about 1 in 3
	# with 12 copies in parallel, never seen in isolation). One retry, only for that exit, said aloud.
	if [ "$code" -eq 139 ] && [[ " $CRASH_RETRY " == *" $name "* ]] && ! echo "$out" | grep -qE "SCRIPT ERROR|Parse Error"; then
		echo "  RETRY $name (engine crash, exit 139; see O-41)"
		out=$(timeout "$TIMEOUT" "$GODOT" --path "$ROOT" "$@" 2>&1)
		code=$?
		{ echo "== $name RETRY (exit $code)"; echo "$out"; } >> "$LOG"
	fi
	if [ "$code" -ne 0 ] || echo "$out" | grep -qE "SCRIPT ERROR|Parse Error" || ! echo "$out" | grep -qE "$ok"; then
		failed+=("$name"); echo "  FAIL  $name (exit $code)"
		echo "$out" | grep -E "SCRIPT ERROR|Parse Error|FAIL|failed" | head -8 | sed 's/^/        /'
	else
		passed=$((passed + 1)); echo "  ok    $name"
	fi
}

echo "battery: Godot=$GODOT log=$LOG userdata=${SANDBOX:-REAL}"
run "run_tests" "RESULTS: [0-9]+ tests, 0 failed" --headless --script res://tests/run_tests.gd
for smoke in "$ROOT"/tests/smoke_*.gd; do
	n=$(basename "$smoke" .gd)
	run "$n" "OK" --headless --script "res://tests/$n.gd"
done
run "repro_hud_bounds" "GREEN" --headless --script res://tests/repro_hud_bounds.gd
run "regression_board_layout" "REGRESSION BOARD LAYOUT OK" --headless --script res://tests/regression_board_layout.gd
run "repro_board_capture" "BOARD CAPTURE REGRESSION OK" --headless --script res://tests/repro_board_capture.gd
run "probe_generation" "OK" --headless --script res://tests/probe_generation.gd
# Fast sweep (canonical portrait + landscape envelopes); the full 4-envelope sweep is run by hand.
run "probe_portrait_envelopes" "PROBE PORTRAIT ENVELOPES OK" --headless --script res://tests/probe_portrait_envelopes.gd -- --fast

if [ "${#failed[@]}" -gt 0 ]; then
	echo "battery: ${#failed[@]} failed (${failed[*]}), $passed passed. Log: $LOG" >&2
	exit 1
fi
echo "battery: all $passed checks passed."
exit 0
