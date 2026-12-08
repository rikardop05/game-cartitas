#!/usr/bin/env bash
# Exports the demo build to build/demo/ClawAndCrown-demo.exe and smoke-boots it headless.
#   tools/export_demo.sh [preset]        preset defaults to "Windows Desktop"
# Env: GODOT_BIN=path to the (console) Godot editor binary.
# Steps: back up the previous exe as .bak -> export-release -> run the exe headless
# (--quit-after 300) and fail on SCRIPT ERROR/ERROR lines -> print exe and pck sizes.
set -u

# Pixel density of the monitor the phone/tablet launchers (*.cmd) are made for:
# ppi = sqrt(width_px^2 + height_px^2) / diagonal_inches (27" 2560x1440 = 109, 24" 1920x1080 = 92).
# Override per run: DEMO_PPI=92 tools/export_demo.sh
DEMO_PPI="${DEMO_PPI:-109}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRESET="${1:-Windows Desktop}"
GODOT="${GODOT_BIN:-$ROOT/Godot/Godot_v4.7-stable_win64_console.exe}"
OUT_DIR="$ROOT/build/demo"
EXE="$OUT_DIR/ClawAndCrown-demo.exe"
PCK="$OUT_DIR/ClawAndCrown-demo.pck"

[ -f "$GODOT" ] || { echo "export_demo: Godot not found at '$GODOT' (set GODOT_BIN)." >&2; exit 2; }
mkdir -p "$OUT_DIR"

# The previous build is only promoted to .bak AFTER a successful export, so a failed or repeated
# run never clobbers the last good backup. A failed export restores the previous exe.
PREV="$OUT_DIR/.prev.exe"
rm -f "$PREV"
[ -f "$EXE" ] && cp -f "$EXE" "$PREV"
restore_prev() { [ -f "$PREV" ] && cp -f "$PREV" "$EXE" && echo "export_demo: previous exe restored" >&2; rm -f "$PREV"; }

echo "export_demo: exporting preset '$PRESET' ..."
exp_log=$("$GODOT" --headless --path "$ROOT" --export-release "$PRESET" "$EXE" 2>&1)
exp_code=$?
echo "$exp_log" > "$OUT_DIR/export.log"
echo "$exp_log" | tail -4
# Known benign: the standard (non-.NET) editor cannot load the C# Godot-MCP plugin enabled in
# project.godot (docs/CSHARP-MCP.md); it is excluded from the export.
exp_errs=$(echo "$exp_log" | grep -E "^ERROR:|SCRIPT ERROR" | grep -v "No loader found for resource: res://addons/godot_mcp/")
if [ "$exp_code" -ne 0 ] || [ ! -f "$EXE" ] || [ -n "$exp_errs" ]; then
	echo "$exp_errs" | head -15 >&2
	restore_prev
	echo "export_demo: EXPORT FAILED (exit $exp_code); full log: $OUT_DIR/export.log" >&2
	exit 1
fi

echo "export_demo: smoke-booting the exe (--quit-after 300) ..."
run_log=$(timeout 180 "$EXE" --headless --quit-after 300 2>&1)
run_code=$?
# Exit-time leak reports ("resources still in use at exit", RID/ObjectDB leaks) are expected when
# --quit-after cuts the loading scene short; they are shown as warnings, not failures.
run_errs=$(echo "$run_log" | grep -E "SCRIPT ERROR|^ERROR:|Parse Error" | grep -vE "still in use at exit|were leaked at exit|Pages in use exist at exit|BUG: Unreferenced static string")
if [ "$run_code" -ne 0 ] || [ -n "$run_errs" ]; then
	echo "$run_errs" | head -15 >&2
	restore_prev
	echo "export_demo: BOOT CHECK FAILED (exit $run_code)" >&2
	exit 1
fi
echo "$run_log" | grep -E "leaked at exit|still in use at exit" | head -3 | sed 's/^/  (exit warning) /'
echo "export_demo: boot check OK (no script errors)"
[ -f "$PREV" ] && mv -f "$PREV" "$EXE.bak" && echo "export_demo: previous build kept as $(basename "$EXE").bak"

# Developer launchers next to the exe: simulate phone/tablet screens on the desktop through
# `-- --window=...` (see Game.DEV_WINDOW_PRESETS). build/ is not versioned, so they are rewritten on
# every export. Relative path (%~dp0) so the folder can be moved or zipped.
write_launcher() { # name, window argument
	printf '@echo off\r\nstart "" "%%~dp0ClawAndCrown-demo.exe" -- --ppi=%s --window=%s\r\n' "$DEMO_PPI" "$2" > "$OUT_DIR/$1.cmd"
}
# Names carry the physical diagonal (inches); the game computes the window size from DEMO_PPI.
rm -f "$OUT_DIR"/Celular*.cmd "$OUT_DIR"/Tablet*.cmd
write_launcher "Celular 6,5 20x9 retrato" "phone20x9"
write_launcher "Celular 6,5 20x9 paisagem" "phone20x9:land"
write_launcher "Celular 6,1 19,5x9 retrato" "phone19_5x9"
write_launcher "Celular 6,1 19,5x9 paisagem" "phone19_5x9:land"
write_launcher "Celular 5,5 16x9 retrato" "phone16x9"
write_launcher "Celular 5,5 16x9 paisagem" "phone16x9:land"
write_launcher "Tablet 10 4x3 retrato" "tablet4x3"
write_launcher "Tablet 10 4x3 paisagem" "tablet4x3:land"
echo "export_demo: wrote the phone/tablet launchers (*.cmd)"

size() { # human readable size of a file, or "-" when missing
	[ -f "$1" ] && du -h "$1" | cut -f1 || echo "- (embedded or absent)"
}
echo "export_demo: exe = $(size "$EXE")  pck = $(size "$PCK")"
exit 0
