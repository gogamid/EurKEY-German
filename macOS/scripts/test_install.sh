#!/usr/bin/env bash
# Test Install.command and Uninstall.command against a built macOS ZIP.
#
# Usage: bash macOS/scripts/test_install.sh <path/to/EurKEY-German-macOS.zip>
#
# Exercises the extracted-ZIP and checkout layouts, repeated install/uninstall,
# conflicting or unrelated destinations, symlinked destinations and parents,
# unrelated files, arbitrary working directories and paths with spaces.
# Every script runs with a temporary fake HOME; the real HOME is never used.
# macOS only (ditto, plutil, PlistBuddy); refuses to run as root.
set -euo pipefail

if [ "$#" -ne 1 ]; then
	echo "Usage: bash macOS/scripts/test_install.sh <EurKEY-German-macOS.zip>" >&2
	exit 2
fi
if [ "$(uname -s)" != "Darwin" ]; then
	echo "ERROR: this test only runs on macOS." >&2
	exit 2
fi
if [ "$(/usr/bin/id -u)" = 0 ]; then
	echo "ERROR: refusing to run the install test as root." >&2
	exit 1
fi
ZIP_INPUT="$1"
[ -f "$ZIP_INPUT" ] || { echo "ERROR: zip not found: $ZIP_INPUT" >&2; exit 2; }
ZIP="$(cd "$(dirname "$ZIP_INPUT")" && pwd)/$(basename "$ZIP_INPUT")"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MACOS_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# The real HOME must never be used or changed by this test.
REAL_HOME="${HOME:?HOME is not set}"
REAL_TARGET="$REAL_HOME/Library/Keyboard Layouts/EurKEY-German.bundle"

state() {
	if [ -e "$1" ] || [ -L "$1" ]; then
		/usr/bin/stat -f '%HT|%i|%m|%z' "$1"
	else
		echo "absent"
	fi
}
REAL_TARGET_BEFORE="$(state "$REAL_TARGET")"

TEST_ROOT="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/eurkey-german-install-test.XXXXXX")"
WORK="$TEST_ROOT/work dir with spaces"
LOG="$TEST_ROOT/last.log"
mkdir -p "$WORK" "$WORK/somewhere else"

cleanup() {
	local status=$?
	trap - EXIT
	if [ "$(state "$REAL_TARGET")" != "$REAL_TARGET_BEFORE" ]; then
		printf 'FAIL real HOME target changed: %s\n' "$REAL_TARGET" >&2
		status=1
	elif [ "$status" -eq 0 ]; then
		printf 'PASS real HOME target untouched (%s)\n' "$REAL_TARGET"
	fi
	/bin/rm -rf "$TEST_ROOT"
	exit "$status"
}
trap cleanup EXIT

pass() { printf 'PASS %s\n' "$*"; }
fail() {
	printf 'FAIL %s\n' "$*" >&2
	if [ -f "$LOG" ]; then
		printf '%s\n' '--- last script output ---' >&2
		/bin/cat "$LOG" >&2
	fi
	exit 1
}

new_home() { # <name> -> prints a fresh fake HOME under WORK
	local home="$WORK/$1"
	mkdir -p "$home"
	printf '%s\n' "$home"
}

seed_unrelated() { # <fake home>
	mkdir -p "$1/Library/Keyboard Layouts/Unrelated.bundle" "$1/Documents"
	printf 'keep\n' > "$1/Library/Keyboard Layouts/Unrelated.bundle/note.txt"
	printf 'keep\n' > "$1/Library/Keyboard Layouts/keep me.txt"
	printf 'keep\n' > "$1/Documents/keep.txt"
}

check_home() { # <fake home> <label>: unrelated files intact, no staging leftovers
	local home="$1" label="$2" leftover
	[ "$(/bin/cat "$home/Library/Keyboard Layouts/Unrelated.bundle/note.txt" 2>/dev/null)" = keep ] || fail "$label: unrelated bundle changed"
	[ "$(/bin/cat "$home/Library/Keyboard Layouts/keep me.txt" 2>/dev/null)" = keep ] || fail "$label: unrelated file changed"
	[ "$(/bin/cat "$home/Documents/keep.txt" 2>/dev/null)" = keep ] || fail "$label: unrelated Documents file changed"
	leftover="$(/usr/bin/find "$home/Library/Keyboard Layouts" -maxdepth 1 -name '.eurkey-german-install.*' -print 2>/dev/null || true)"
	[ -z "$leftover" ] || fail "$label: staging directory left behind: $leftover"
}

expect_same_tree() { # <expected dir> <actual dir> <label>
	/usr/bin/diff -qr "$1" "$2" >/dev/null 2>&1 || fail "$3"
}

run_script() { # <fake home> <cwd> <script path or relative name> [args...]
	local home="$1" cwd="$2" script="$3"
	shift 3
	case "$home" in
		"$WORK"/*) ;;
		*) fail "test bug: HOME is not a temporary fake home: $home" ;;
	esac
	if [ "$home" = "$REAL_HOME" ] || [ -L "$home" ] || [ ! -d "$home" ] || [ ! -O "$home" ]; then
		fail "test bug: unsafe fake HOME: $home"
	fi
	( cd "$cwd" && env HOME="$home" CFFIXED_USER_HOME="$home" /bin/bash "$script" "$@" ) > "$LOG" 2>&1
}

# --- extract the built ZIP ---
EXTRACT="$WORK/extracted zip with spaces"
mkdir -p "$EXTRACT"
/usr/bin/ditto -x -k "$ZIP" "$EXTRACT" || fail "cannot extract zip: $ZIP"
EXTRACT_BUNDLE="$EXTRACT/EurKEY-German.bundle"
[ -d "$EXTRACT_BUNDLE" ] && [ -f "$EXTRACT/README.md" ] && [ -f "$EXTRACT/LICENSE" ] || fail "extracted zip is missing bundle, README.md or LICENSE"
[ -x "$EXTRACT/Install.command" ] && [ -x "$EXTRACT/Uninstall.command" ] || fail "Install.command / Uninstall.command are not executable after extraction"
entries="$(cd "$EXTRACT" && /bin/ls -A | LC_ALL=C sort | tr '\n' ' ')"
[ "$entries" = "EurKEY-German.bundle Install.command LICENSE README.md Uninstall.command " ] || fail "unexpected extracted top-level entries: $entries"
pass "extracted zip: bundle, executable Install.command/Uninstall.command, LICENSE, README.md"

# --- extracted ZIP path ---
HOME1="$(new_home "home extracted with spaces")"
seed_unrelated "$HOME1"
TARGET1="$HOME1/Library/Keyboard Layouts/EurKEY-German.bundle"
run_script "$HOME1" "$WORK/somewhere else" "$EXTRACT/Install.command" || fail "Install.command from extracted zip failed"
expect_same_tree "$EXTRACT_BUNDLE" "$TARGET1" "installed bundle is not an exact copy of the extracted bundle"
check_home "$HOME1" "extracted install"
pass "extracted Install.command: correct bundle installed from an arbitrary cwd; unrelated files survive"

TARGET1_STATE="$(state "$TARGET1")"
PLIST1_STATE="$(state "$TARGET1/Contents/Info.plist")"
run_script "$HOME1" "$WORK/somewhere else" "$EXTRACT/Install.command" || fail "second Install.command should succeed as a no-op"
[ "$(state "$TARGET1")" = "$TARGET1_STATE" ] && [ "$(state "$TARGET1/Contents/Info.plist")" = "$PLIST1_STATE" ] || fail "repeated install changed the installed bundle"
expect_same_tree "$EXTRACT_BUNDLE" "$TARGET1" "installed bundle changed after repeated install"
check_home "$HOME1" "repeated extracted install"
pass "repeated Install.command on the same bundle is a no-op"

run_script "$HOME1" "$WORK/somewhere else" "$EXTRACT/Uninstall.command" || fail "Uninstall.command from extracted zip failed"
[ ! -e "$TARGET1" ] && [ ! -L "$TARGET1" ] || fail "Uninstall.command left the bundle behind"
check_home "$HOME1" "extracted uninstall"
pass "extracted Uninstall.command: removes only the bundle; unrelated files survive"

run_script "$HOME1" "$WORK/somewhere else" "$EXTRACT/Uninstall.command" || fail "second Uninstall.command should succeed as a no-op"
[ ! -e "$TARGET1" ] && [ ! -L "$TARGET1" ] || fail "repeated uninstall left a path behind"
check_home "$HOME1" "repeated extracted uninstall"
pass "repeated Uninstall.command is a no-op"

run_script "$HOME1" "$EXTRACT" "Install.command" || fail "relative 'bash Install.command' from the extracted folder failed"
expect_same_tree "$EXTRACT_BUNDLE" "$TARGET1" "relative install copied the wrong bundle"
run_script "$HOME1" "$EXTRACT" "Uninstall.command" || fail "relative 'bash Uninstall.command' from the extracted folder failed"
[ ! -e "$TARGET1" ] && [ ! -L "$TARGET1" ] || fail "relative uninstall left the bundle behind"
check_home "$HOME1" "relative extracted install/uninstall"
pass "terminal form in the extracted folder works for install and uninstall"

# --- different valid bundle installed: refuse and point to Uninstall.command ---
HOMEC="$(new_home "home conflicting bundle")"
seed_unrelated "$HOMEC"
TARGETC="$HOMEC/Library/Keyboard Layouts/EurKEY-German.bundle"
mkdir -p "$(dirname "$TARGETC")"
/bin/cp -R "$EXTRACT_BUNDLE" "$TARGETC"
printf 'different\n' > "$TARGETC/Contents/Resources/other.txt"
TARGETC_STATE="$(state "$TARGETC")"
if run_script "$HOMEC" "$WORK/somewhere else" "$EXTRACT/Install.command"; then
	fail "Install.command overwrote a different installed bundle"
fi
[ "$(state "$TARGETC")" = "$TARGETC_STATE" ] || fail "refused install changed the existing bundle"
[ "$(/bin/cat "$TARGETC/Contents/Resources/other.txt" 2>/dev/null)" = different ] || fail "refused install replaced the existing bundle"
/usr/bin/grep -q "Uninstall.command" "$LOG" || fail "refused install did not tell the user to run Uninstall.command first"
check_home "$HOMEC" "conflicting install"
pass "different installed bundle: Install.command refuses, leaves it untouched, asks to uninstall first"

run_script "$HOMEC" "$WORK/somewhere else" "$EXTRACT/Uninstall.command" || fail "Uninstall.command should remove the valid different bundle"
[ ! -e "$TARGETC" ] && [ ! -L "$TARGETC" ] || fail "Uninstall.command did not remove the valid bundle"
check_home "$HOMEC" "uninstall of different valid bundle"
pass "Uninstall.command removes a valid bundle and keeps unrelated files"

# --- unrelated / invalid destination: never overwrite or remove ---
HOMEI="$(new_home "home unrelated destination")"
seed_unrelated "$HOMEI"
TARGETI="$HOMEI/Library/Keyboard Layouts/EurKEY-German.bundle"
mkdir -p "$TARGETI"
printf 'mine\n' > "$TARGETI/mine.txt"
printf 'other\n' > "$HOMEI/Library/Keyboard Layouts/other layout.txt"
if run_script "$HOMEI" "$WORK/somewhere else" "$EXTRACT/Install.command"; then
	fail "Install.command overwrote an unrelated directory at the destination"
fi
if run_script "$HOMEI" "$WORK/somewhere else" "$EXTRACT/Uninstall.command"; then
	fail "Uninstall.command removed an unrelated directory at the destination"
fi
[ "$(/bin/cat "$TARGETI/mine.txt" 2>/dev/null)" = mine ] || fail "unrelated destination directory was changed"
[ "$(/bin/cat "$HOMEI/Library/Keyboard Layouts/other layout.txt" 2>/dev/null)" = other ] || fail "unrelated sibling file was changed"
check_home "$HOMEI" "unrelated destination"
pass "unrelated files/directories at the destination are neither overwritten nor removed"

# --- symlinked destination ---
HOMESD="$(new_home "home symlink destination")"
seed_unrelated "$HOMESD"
VICTIM_DEST="$WORK/victim destination dir"
mkdir -p "$VICTIM_DEST"
printf 'keep\n' > "$VICTIM_DEST/keep.txt"
SD_LINK="$HOMESD/Library/Keyboard Layouts/EurKEY-German.bundle"
/bin/ln -s "$VICTIM_DEST" "$SD_LINK"
if run_script "$HOMESD" "$WORK/somewhere else" "$EXTRACT/Install.command"; then
	fail "Install.command followed a symlinked destination"
fi
[ -L "$SD_LINK" ] && [ "$SD_LINK" -ef "$VICTIM_DEST" ] || fail "symlinked destination was replaced by Install.command"
[ "$(/bin/cat "$VICTIM_DEST/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$VICTIM_DEST/Contents" ] || fail "symlink target was modified by Install.command"
if run_script "$HOMESD" "$WORK/somewhere else" "$EXTRACT/Uninstall.command"; then
	fail "Uninstall.command removed a symlinked destination"
fi
[ -L "$SD_LINK" ] && [ "$SD_LINK" -ef "$VICTIM_DEST" ] || fail "Uninstall.command removed or changed the symlink"
[ "$(/bin/cat "$VICTIM_DEST/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$VICTIM_DEST/Contents" ] || fail "symlink target was modified by Uninstall.command"
check_home "$HOMESD" "symlinked destination"
pass "symlinked destination: refused by Install and Uninstall; link target untouched"

# --- symlinked parent: Keyboard Layouts ---
HOMESP="$(new_home "home symlink layouts parent")"
mkdir -p "$HOMESP/Library"
LINKED_LAYOUTS="$WORK/linked layouts parent dir"
mkdir -p "$LINKED_LAYOUTS"
printf 'keep\n' > "$LINKED_LAYOUTS/keep.txt"
SP_LINK="$HOMESP/Library/Keyboard Layouts"
/bin/ln -s "$LINKED_LAYOUTS" "$SP_LINK"
if run_script "$HOMESP" "$WORK/somewhere else" "$EXTRACT/Install.command"; then
	fail "Install.command followed a symlinked Keyboard Layouts parent"
fi
[ -L "$SP_LINK" ] && [ "$SP_LINK" -ef "$LINKED_LAYOUTS" ] || fail "symlinked Keyboard Layouts parent was replaced"
[ "$(/bin/cat "$LINKED_LAYOUTS/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$LINKED_LAYOUTS/EurKEY-German.bundle" ] || fail "Keyboard Layouts symlink target was modified by Install.command"
if run_script "$HOMESP" "$WORK/somewhere else" "$EXTRACT/Uninstall.command"; then
	fail "Uninstall.command followed a symlinked Keyboard Layouts parent"
fi
[ -L "$SP_LINK" ] && [ "$SP_LINK" -ef "$LINKED_LAYOUTS" ] || fail "symlinked Keyboard Layouts parent was changed by Uninstall.command"
[ "$(/bin/cat "$LINKED_LAYOUTS/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$LINKED_LAYOUTS/EurKEY-German.bundle" ] || fail "Keyboard Layouts symlink target was modified by Uninstall.command"
pass "symlinked Keyboard Layouts parent: refused by Install and Uninstall; target untouched"

# --- symlinked parent: Library ---
HOMESL="$(new_home "home symlink library parent")"
LINKED_LIBRARY="$WORK/linked library parent dir"
mkdir -p "$LINKED_LIBRARY"
printf 'keep\n' > "$LINKED_LIBRARY/keep.txt"
SL_LINK="$HOMESL/Library"
/bin/ln -s "$LINKED_LIBRARY" "$SL_LINK"
if run_script "$HOMESL" "$WORK/somewhere else" "$EXTRACT/Install.command"; then
	fail "Install.command followed a symlinked Library parent"
fi
if run_script "$HOMESL" "$WORK/somewhere else" "$EXTRACT/Uninstall.command"; then
	fail "Uninstall.command followed a symlinked Library parent"
fi
[ -L "$SL_LINK" ] && [ "$SL_LINK" -ef "$LINKED_LIBRARY" ] || fail "symlinked Library parent was changed"
[ "$(/bin/cat "$LINKED_LIBRARY/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$LINKED_LIBRARY/Keyboard Layouts" ] || fail "Library symlink target was modified"
pass "symlinked Library parent: refused by Install and Uninstall; target untouched"

# --- checkout layout in a temp fixture (scripts + built bundle; no build script) ---
FIXTURE="$WORK/checkout fixture with spaces"
FIXTURE_MAC="$FIXTURE/macOS"
FIXTURE_BUNDLE="$FIXTURE_MAC/build/EurKEY-German.bundle"
mkdir -p "$FIXTURE_MAC/build" "$FIXTURE_MAC/scripts"
/bin/cp "$MACOS_DIR/Install.command" "$MACOS_DIR/Uninstall.command" "$FIXTURE_MAC/"
/bin/cp -R "$EXTRACT_BUNDLE" "$FIXTURE_BUNDLE"
# Tripwire: if the checkout bundle were not found, fail instead of recursing into build-german.sh -> test_install.sh.
printf '%s\n' '#!/bin/bash' 'echo "TEST FAILURE: install tried to build inside the checkout fixture" >&2' 'exit 90' > "$FIXTURE_MAC/scripts/build-german.sh"
chmod 755 "$FIXTURE_MAC/scripts/build-german.sh"

HOMEK="$(new_home "home checkout with spaces")"
seed_unrelated "$HOMEK"
TARGETK="$HOMEK/Library/Keyboard Layouts/EurKEY-German.bundle"
run_script "$HOMEK" "$WORK/somewhere else" "$FIXTURE_MAC/Install.command" || fail "checkout Install.command failed"
expect_same_tree "$FIXTURE_BUNDLE" "$TARGETK" "checkout install did not copy macOS/build/EurKEY-German.bundle"
check_home "$HOMEK" "checkout install"
pass "checkout macOS/Install.command: uses macOS/build/EurKEY-German.bundle from an arbitrary cwd"

TARGETK_STATE="$(state "$TARGETK")"
run_script "$HOMEK" "$FIXTURE" "$FIXTURE_MAC/Install.command" || fail "repeated checkout Install.command should be a no-op"
[ "$(state "$TARGETK")" = "$TARGETK_STATE" ] || fail "repeated checkout install changed the installed bundle"
expect_same_tree "$FIXTURE_BUNDLE" "$TARGETK" "checkout bundle changed after repeated install"
check_home "$HOMEK" "repeated checkout install"
pass "checkout repeated Install.command is a no-op"

run_script "$HOMEK" "$WORK/somewhere else" "$FIXTURE_MAC/Uninstall.command" || fail "checkout Uninstall.command failed"
[ ! -e "$TARGETK" ] && [ ! -L "$TARGETK" ] || fail "checkout Uninstall.command left the bundle behind"
check_home "$HOMEK" "checkout uninstall"
run_script "$HOMEK" "$WORK/somewhere else" "$FIXTURE_MAC/Uninstall.command" || fail "repeated checkout Uninstall.command should be a no-op"
[ ! -e "$TARGETK" ] && [ ! -L "$TARGETK" ] || fail "repeated checkout uninstall left the bundle behind"
check_home "$HOMEK" "repeated checkout uninstall"
pass "checkout Uninstall.command: removes only the bundle; repeated run and unrelated files are safe"

pass "all EurKEY German install/uninstall tests passed"
