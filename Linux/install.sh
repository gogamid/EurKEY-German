#!/usr/bin/env bash
# Install or remove the EurKEY German layout for the current user.
#
# Usage: ./install.sh [--system] [--uninstall]
#
#   --system     also copy the layout to /usr/share/X11/xkb (needs sudo); X11
#                sessions only find layouts there
#   --uninstall  remove what this script installed
set -euo pipefail

LAYOUT="eurkey_german"
SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}"
SYMBOLS="${CONFIG_DIR}/xkb/symbols/${LAYOUT}"
REGISTRY="${CONFIG_DIR}/xkb/rules/evdev.xml"
SYSTEM_SYMBOLS="/usr/share/X11/xkb/symbols/${LAYOUT}"

# True if the registry file was written by this package and nothing else is in it.
registry_is_ours() {
	[[ "$(grep -c '<layout>' "${REGISTRY}")" == 1 ]] && grep -qF "<name>${LAYOUT}</name>" "${REGISTRY}"
}

install_layout() {
	mkdir -p "$(dirname "${SYMBOLS}")" "$(dirname "${REGISTRY}")"
	cp "${SOURCE_DIR}/xkb/symbols/${LAYOUT}" "${SYMBOLS}"

	if [[ ! -e "${REGISTRY}" ]] || registry_is_ours; then
		cp "${SOURCE_DIR}/xkb/rules/evdev.xml" "${REGISTRY}"
	else
		echo "NOTE: ${REGISTRY} exists, left unchanged."
		echo "      Copy the <layout> block from xkb/rules/evdev.xml into it to see EurKEY German in layout pickers."
	fi

	if [[ "${SYSTEM}" == true ]]; then
		sudo install -m 644 "${SOURCE_DIR}/xkb/symbols/${LAYOUT}" "${SYSTEM_SYMBOLS}"
	fi
	echo "Installed. Log out and back in, then choose EurKEY German in your keyboard settings."
}

uninstall_layout() {
	rm -f "${SYMBOLS}"
	if [[ -e "${REGISTRY}" ]] && registry_is_ours; then
		rm "${REGISTRY}"
	fi
	if [[ "${SYSTEM}" == true ]]; then
		sudo rm -f "${SYSTEM_SYMBOLS}"
	fi
	echo "Uninstalled."
}

SYSTEM=false
ACTION=install_layout
for arg in "$@"; do
	case "${arg}" in
		--system) SYSTEM=true ;;
		--uninstall) ACTION=uninstall_layout ;;
		*)
			echo "Usage: ./install.sh [--system] [--uninstall]" >&2
			exit 2
			;;
	esac
done

if [[ "$(id -u)" == 0 && "${EURKEY_ALLOW_ROOT:-}" != 1 ]]; then
	echo "ERROR: run this as your own user; --system asks for sudo itself." >&2
	exit 1
fi

"${ACTION}"
