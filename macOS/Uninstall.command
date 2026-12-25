#!/bin/bash
# Uninstall EurKEY German for the current user only.
#
# Removes only a valid EurKEY-German.bundle from
# $HOME/Library/Keyboard Layouts/EurKEY-German.bundle. Refuses symlinks and
# unrelated bundles. No sudo, System Settings changes, service restarts or logout.
set -euo pipefail

EXPECTED_BUNDLE_ID="io.github.gogamid.keyboardlayout.EurKEY-German"
BUNDLE_NAME="EurKEY-German.bundle"
LAYOUT_FILE_NAME="EurKEY German.keylayout"

say() { printf '%s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

print_manual_steps() {
	printf '\nManual steps:\n'
	printf '  - Remove "EurKEY German" from input sources: System Settings > Keyboard > Text Input > Edit > select "EurKEY German" > -\n'
	printf '  - Log out and back in when ready.\n'
}

HOME_DIR=""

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

main() {
	local library_dir layouts_dir target

	check_environment

	library_dir="$HOME_DIR/Library"
	layouts_dir="$library_dir/Keyboard Layouts"
	target="$layouts_dir/$BUNDLE_NAME"

	if [ -L "$library_dir" ]; then
		die "Refusing symlinked directory: $library_dir"
	fi
	if [ -e "$library_dir" ] && [ ! -d "$library_dir" ]; then
		die "Path exists but is not a directory: $library_dir"
	fi
	if [ -L "$layouts_dir" ]; then
		die "Refusing symlinked directory: $layouts_dir"
	fi
	if [ -e "$layouts_dir" ] && [ ! -d "$layouts_dir" ]; then
		die "Path exists but is not a directory: $layouts_dir"
	fi

	if [ ! -e "$library_dir" ] || [ ! -e "$layouts_dir" ]; then
		say "EurKEY German is not installed at: $target"
		say "Nothing to remove."
		print_manual_steps
		return 0
	fi

	if [ -L "$target" ]; then
		die "Refusing to remove symlink destination: $target"
	fi
	if ! path_present "$target"; then
		say "EurKEY German is not installed at: $target"
		say "Nothing to remove."
		print_manual_steps
		return 0
	fi

	if [ ! -d "$target" ] || ! is_own_bundle "$target"; then
		die "Refusing to remove unrelated or invalid bundle at: $target"
	fi

	if [ -L "$target" ] || [ ! -d "$target" ]; then
		die "Refusing to remove unsafe destination: $target"
	fi
	/bin/rm -rf "$target" || die "Could not remove: $target"
	if path_present "$target"; then
		die "Uninstall did not complete; remaining path: $target"
	fi

	say "Uninstalled EurKEY German for the current user: $target"
	print_manual_steps
}

main "$@"
