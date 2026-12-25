#!/bin/bash
# Install EurKEY German for the current user only.
#
# Target: $HOME/Library/Keyboard Layouts/EurKEY-German.bundle
# Uses the sibling EurKEY-German.bundle when present, otherwise the checkout
# bundle in build/, building it with scripts/build-german.sh when necessary.
# No downloads, sudo, service restarts, System Settings changes or logout.
set -euo pipefail

EXPECTED_BUNDLE_ID="io.github.gogamid.keyboardlayout.EurKEY-German"
BUNDLE_NAME="EurKEY-German.bundle"
LAYOUT_FILE_NAME="EurKEY German.keylayout"

say() { printf '%s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

print_manual_steps() {
	printf '\nNext steps:\n'
	printf '  1. Log out and back in when ready.\n'
	printf '  2. Open System Settings > Keyboard > Text Input > Edit > + > EurKEY German and add it.\n'
	printf '  3. Select "EurKEY German" from the input menu in the menu bar.\n'
}

case "$0" in
	*/*) script_dir=${0%/*} ;;
	*) script_dir=. ;;
esac
[ -n "$script_dir" ] || script_dir=/
SCRIPT_DIR=$(CDPATH= cd -P -- "$script_dir" 2>/dev/null && pwd) || {
	printf 'Error: cannot determine the script directory.\n' >&2
	exit 1
}

HOME_DIR=""
SOURCE_BUNDLE=""

check_environment() {
	local raw_home uid

	raw_home="${HOME:-}"
	if [ -z "$raw_home" ]; then
		die "HOME is not set or is empty; run this as your normal user account."
	fi
	case "$raw_home" in
		/*) ;;
		*) die "HOME must be an absolute path: $raw_home" ;;
	esac

	HOME_DIR="$raw_home"
	while [ "$HOME_DIR" != "/" ] && [ "${HOME_DIR%/}" != "$HOME_DIR" ]; do
		HOME_DIR="${HOME_DIR%/}"
	done
	if [ -z "$HOME_DIR" ] || [ "$HOME_DIR" = "/" ]; then
		die "Refusing to use invalid HOME: $raw_home"
	fi
	if [ -L "$HOME_DIR" ]; then
		die "Refusing symlinked HOME directory: $HOME_DIR"
	fi
	if [ ! -d "$HOME_DIR" ]; then
		die "HOME is not an existing directory: $HOME_DIR"
	fi
	if [ ! -O "$HOME_DIR" ]; then
		die "HOME is not owned by the current user: $HOME_DIR"
	fi

	uid=$(/usr/bin/id -u 2>/dev/null) || die "Cannot determine the current user."
	if [ "$uid" = "0" ]; then
		die "Do not run this as root or with sudo."
	fi
	if [ -n "${SUDO_USER:-}" ] || [ -n "${SUDO_UID:-}" ]; then
		die "Do not run this with sudo."
	fi
}

path_present() {
	[ -e "$1" ] || [ -L "$1" ]
}

is_own_bundle() {
	local bundle="$1"
	local contents plist layout bad_entries id

	if [ -L "$bundle" ] || [ ! -d "$bundle" ]; then
		return 1
	fi
	contents="$bundle/Contents"
	if [ -L "$contents" ] || [ ! -d "$contents" ]; then
		return 1
	fi
	plist="$contents/Info.plist"
	if [ -L "$plist" ] || [ ! -f "$plist" ] || [ ! -r "$plist" ] || [ ! -s "$plist" ]; then
		return 1
	fi
	/usr/bin/plutil -lint "$plist" >/dev/null 2>&1 || return 1
	id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist" 2>/dev/null) || return 1
	if [ "$id" != "$EXPECTED_BUNDLE_ID" ]; then
		return 1
	fi
	if [ -L "$contents/Resources" ] || [ ! -d "$contents/Resources" ]; then
		return 1
	fi
	layout="$contents/Resources/$LAYOUT_FILE_NAME"
	if [ -L "$layout" ] || [ ! -f "$layout" ] || [ ! -r "$layout" ] || [ ! -s "$layout" ]; then
		return 1
	fi
	bad_entries=$(/usr/bin/find "$bundle" ! -type d ! -type f -print 2>/dev/null) || return 1
	if [ -n "$bad_entries" ]; then
		return 1
	fi
	return 0
}

validate_source_bundle() {
	local bundle="$1"

	if [ -L "$bundle" ]; then
		die "Source bundle must not be a symlink: $bundle"
	fi
	if [ ! -d "$bundle" ]; then
		die "Source bundle is missing or not a directory: $bundle"
	fi
	if ! is_own_bundle "$bundle"; then
		die "Invalid source bundle: expected CFBundleIdentifier $EXPECTED_BUNDLE_ID and Contents/Resources/$LAYOUT_FILE_NAME in $bundle"
	fi
}

choose_source_bundle() {
	local sibling checkout_build checkout_bundle scripts_dir build_script

	sibling="$SCRIPT_DIR/$BUNDLE_NAME"
	checkout_build="$SCRIPT_DIR/build"
	checkout_bundle="$checkout_build/$BUNDLE_NAME"
	scripts_dir="$SCRIPT_DIR/scripts"
	build_script="$scripts_dir/build-german.sh"

	if path_present "$sibling"; then
		SOURCE_BUNDLE="$sibling"
		return 0
	fi

	if [ -L "$checkout_build" ]; then
		die "Refusing symlinked checkout build directory: $checkout_build"
	fi
	if path_present "$checkout_bundle"; then
		SOURCE_BUNDLE="$checkout_bundle"
		return 0
	fi

	if [ -L "$scripts_dir" ]; then
		die "Refusing symlinked scripts directory: $scripts_dir"
	fi
	if [ -L "$build_script" ]; then
		die "Refusing symlinked build script: $build_script"
	fi
	if [ -f "$build_script" ] && [ -r "$build_script" ] && [ -O "$build_script" ]; then
		say "No bundle found; building it with the trusted checkout script: $build_script"
		if ! (CDPATH= cd -- "$SCRIPT_DIR" && /bin/bash "$build_script"); then
			die "Automatic build failed: $build_script"
		fi
		if [ -L "$checkout_build" ]; then
			die "Refusing symlinked checkout build directory: $checkout_build"
		fi
		if ! path_present "$checkout_bundle"; then
			die "Build finished but did not create: $checkout_bundle"
		fi
		SOURCE_BUNDLE="$checkout_bundle"
		return 0
	fi

	die "No $BUNDLE_NAME found next to this script, and no checkout build or trusted scripts/build-german.sh is available."
}

ensure_real_dir() {
	local dir="$1"

	if [ -L "$dir" ]; then
		die "Refusing symlinked directory: $dir"
	fi
	if [ -e "$dir" ]; then
		if [ ! -d "$dir" ]; then
			die "Path exists but is not a directory: $dir"
		fi
	else
		/bin/mkdir "$dir" || die "Cannot create directory: $dir"
	fi
	if [ -L "$dir" ] || [ ! -d "$dir" ]; then
		die "Unsafe or invalid directory: $dir"
	fi
}

STAGE_DIR=""
cleanup() {
	if [ -n "$STAGE_DIR" ] && [ -d "$STAGE_DIR" ] && [ ! -L "$STAGE_DIR" ]; then
		/bin/rm -rf "$STAGE_DIR" >/dev/null 2>&1 || true
	fi
}

main() {
	local library_dir layouts_dir target staged_bundle diff_rc

	check_environment
	choose_source_bundle
	validate_source_bundle "$SOURCE_BUNDLE"

	library_dir="$HOME_DIR/Library"
	layouts_dir="$library_dir/Keyboard Layouts"
	target="$layouts_dir/$BUNDLE_NAME"

	ensure_real_dir "$library_dir"
	ensure_real_dir "$layouts_dir"

	if [ -L "$target" ]; then
		die "Refusing symlinked destination: $target"
	fi
	if path_present "$target"; then
		if [ ! -d "$target" ] || ! is_own_bundle "$target"; then
			die "Destination exists but is not a valid EurKEY German bundle; refusing to overwrite: $target"
		fi
		diff_rc=0
		/usr/bin/diff -qr "$SOURCE_BUNDLE" "$target" >/dev/null 2>&1 || diff_rc=$?
		if [ "$diff_rc" -eq 0 ]; then
			say "EurKEY German is already installed and identical: $target"
			say "No changes made."
			print_manual_steps
			return 0
		fi
		if [ "$diff_rc" -ne 1 ]; then
			die "Could not compare the installed bundle with the source: $target"
		fi
		die "A different valid EurKEY German bundle is already installed at: $target. Refusing to overwrite it; run Uninstall.command first, then run Install.command again."
	fi

	trap cleanup EXIT
	STAGE_DIR=$(/usr/bin/mktemp -d "$layouts_dir/.eurkey-german-install.XXXXXX") || die "Cannot create staging directory in: $layouts_dir"
	staged_bundle="$STAGE_DIR/$BUNDLE_NAME"

	/bin/cp -R "$SOURCE_BUNDLE" "$staged_bundle" || die "Could not stage a copy of the bundle."
	if ! is_own_bundle "$staged_bundle"; then
		die "Staged bundle copy failed validation; aborting."
	fi
	diff_rc=0
	/usr/bin/diff -qr "$SOURCE_BUNDLE" "$staged_bundle" >/dev/null 2>&1 || diff_rc=$?
	if [ "$diff_rc" -ne 0 ]; then
		die "Staged copy does not match the source bundle; aborting."
	fi

	if [ -L "$target" ] || path_present "$target"; then
		die "Destination appeared during install; refusing to overwrite: $target"
	fi
	/bin/mv "$staged_bundle" "$target" || die "Could not move the staged bundle into place: $target"
	say "Installed EurKEY German for the current user: $target"
	print_manual_steps
}

main "$@"
