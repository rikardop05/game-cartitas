#!/usr/bin/env bash
# Exports the Android APK signed with the RELEASE key and verifies the signature.
#   tools/export_android_release.sh [output.apk]   (default build/android/ClawAndCrown-release.apk)
# Required env (never commit these, never store them in the repo):
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH      absolute path of the .jks, OUTSIDE the repository
#   GODOT_ANDROID_KEYSTORE_RELEASE_USER      key alias
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD  keystore/key password
# Godot 4 reads these three variables itself, so the password never goes into export_presets.cfg
# or .godot/export_credentials.cfg. Optional: GODOT_BIN, APKSIGNER (path to apksigner(.bat)).
# Full walkthrough (creating the key, backups, verification): docs/android-release-signing.md
# Note: the export talks to adb (Godot's Android exporter polls devices); do not run it while
# another agent is using a phone over adb.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT_BIN:-$ROOT/Godot/Godot_v4.7-stable_win64_console.exe}"
OUT="${1:-$ROOT/build/android/ClawAndCrown-release.apk}"

fail() { echo "export_android_release: $*" >&2; exit 1; }

[ -f "$GODOT" ] || fail "Godot not found at '$GODOT' (set GODOT_BIN)."
for v in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
	[ -n "${!v:-}" ] || fail "$v is not set (see docs/android-release-signing.md)."
done
KS="$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
[ -f "$KS" ] || fail "keystore not found at '$KS'."
# The keystore must live outside the repository, so it can never be committed or exported.
ks_abs="$(cd "$(dirname "$KS")" && pwd)/$(basename "$KS")"
case "$(echo "$ks_abs" | tr '[:upper:]' '[:lower:]')" in
	"$(echo "$ROOT" | tr '[:upper:]' '[:lower:]')"/*) fail "the keystore is inside the repository ($ks_abs); move it out." ;;
esac

if [ -z "${APKSIGNER:-}" ]; then
	SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$LOCALAPPDATA/Android/Sdk}}"
	APKSIGNER="$(ls -d "$SDK"/build-tools/*/apksigner.bat "$SDK"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1)"
fi
[ -n "$APKSIGNER" ] && [ -f "$APKSIGNER" ] || fail "apksigner not found (set APKSIGNER or ANDROID_HOME)."

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
echo "export_android_release: exporting preset 'Android' (release) to $OUT ..."
log=$("$GODOT" --headless --path "$ROOT" --export-release "Android" "$OUT" 2>&1)
code=$?
echo "$log" > "$(dirname "$OUT")/export-release.log"
errs=$(echo "$log" | grep -E "^ERROR:|SCRIPT ERROR" | grep -v "No loader found for resource: res://addons/godot_mcp/")
if [ "$code" -ne 0 ] || [ ! -f "$OUT" ] || [ -n "$errs" ]; then
	echo "$errs" | head -15 >&2
	fail "EXPORT FAILED (exit $code); log: $(dirname "$OUT")/export-release.log"
fi

echo "export_android_release: verifying the signature ..."
certs=$("$APKSIGNER" verify --verbose --print-certs "$OUT" 2>&1) || { echo "$certs" >&2; fail "apksigner verify FAILED"; }
echo "$certs" | grep -E "^Verified using|Signer #1 certificate DN|Signer #1 certificate SHA-256"
echo "$certs" | grep -q "CN=Android Debug" && fail "the APK is signed with the DEBUG key; check the env variables."
echo "export_android_release: OK, release-signed APK at $OUT ($(du -h "$OUT" | cut -f1))"
exit 0
