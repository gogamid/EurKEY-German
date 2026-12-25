#!/usr/bin/env bash
# Install and uninstall in temporary home directories and check the result.
#
# Usage: bash Linux/scripts/test_install.sh <package directory>
set -euo pipefail

PACKAGE="$(cd "${1:?missing package directory}" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

run() {
	local home="$1"
	shift
	env -u XDG_CONFIG_HOME -u XDG_DATA_HOME HOME="${home}" EURKEY_ALLOW_ROOT=1 "${PACKAGE}/install.sh" "$@" > /dev/null
}

check() {
	local what="$1"
	shift
	if ! "$@"; then
		echo "FAIL ${what}"
		exit 1
	fi
	echo "PASS ${what}"
}

# fresh home
FRESH="${TMP}/fresh home"
mkdir -p "${FRESH}"
check "package has no compose file" test ! -e "${PACKAGE}/Compose"
run "${FRESH}"
run "${FRESH}"
check "symbols installed" cmp -s "${PACKAGE}/xkb/symbols/eurkey_german" "${FRESH}/.config/xkb/symbols/eurkey_german"
check "registry installed" test -f "${FRESH}/.config/xkb/rules/evdev.xml"
check "registry names layout" grep -qF '<name>eurkey_german</name>' "${FRESH}/.config/xkb/rules/evdev.xml"
check "no XCompose created" test ! -e "${FRESH}/.XCompose"
check "no gtk 3 compose created" test ! -e "${FRESH}/.config/gtk-3.0/Compose"
run "${FRESH}" --uninstall
check "symbols removed" test ! -e "${FRESH}/.config/xkb/symbols/eurkey_german"
check "registry removed" test ! -e "${FRESH}/.config/xkb/rules/evdev.xml"

# home with existing files; the installer must not touch them
USED="${TMP}/used"
mkdir -p "${USED}/.config/xkb/rules" "${USED}/dotfiles"
echo '<layout><name>mine</name></layout>' > "${USED}/.config/xkb/rules/evdev.xml"
printf '<Multi_key> <x> : "y"' > "${USED}/dotfiles/XCompose"
ln -s "${USED}/dotfiles/XCompose" "${USED}/.XCompose"
run "${USED}"
check "foreign registry untouched" grep -qF mine "${USED}/.config/xkb/rules/evdev.xml"
check "symbols installed next to foreign registry" cmp -s "${PACKAGE}/xkb/symbols/eurkey_german" "${USED}/.config/xkb/symbols/eurkey_german"
check "XCompose untouched" cmp -s "${USED}/dotfiles/XCompose" "${USED}/.XCompose"
check "no gtk 3 compose created" test ! -e "${USED}/.config/gtk-3.0/Compose"
run "${USED}" --uninstall
check "foreign registry kept" grep -qF mine "${USED}/.config/xkb/rules/evdev.xml"
check "symlink kept" test -L "${USED}/.XCompose"
check "own sequences still there" grep -qxF '<Multi_key> <x> : "y"' "${USED}/.XCompose"
check "symbols removed" test ! -e "${USED}/.config/xkb/symbols/eurkey_german"
