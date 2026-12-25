#!/usr/bin/env bash
# Build and validate the standalone EurKEY German keyboard layout package.
#
# Produces macOS/build/EurKEY-German-macOS.zip containing:
#   EurKEY-German.bundle/, Install.command, Uninstall.command, LICENSE, README.md
#
# The bundle has its own bundle id and input source id, separate from the
# EurKEY Next bundle. The layout is validated by test_german.py and against
# its committed spec before packaging.
#
# Usage: bash macOS/scripts/build-german.sh [--version YYYY.MM.DD]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_DIR="$(cd "${PROJECT_DIR}/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"

BUNDLE_NAME="EurKEY-German"
BUNDLE_ID="io.github.gogamid.keyboardlayout.EurKEY-German"
LAYOUT_NAME="EurKEY German"
BUNDLE_DIR="${BUILD_DIR}/${BUNDLE_NAME}.bundle"
CONTENTS_DIR="${BUNDLE_DIR}/Contents"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
STAGING_DIR="${BUILD_DIR}/german-staging"
ZIP_PATH="${BUILD_DIR}/EurKEY-German-macOS.zip"
SRC_DIR="${PROJECT_DIR}/src"

# parse arguments
VERSION="${1:-$(date +%Y.%m.%d)}"
if [[ "${1:-}" == "--version" ]]; then
	VERSION="${2:?missing version argument}"
fi

# input source id: bundle id + layout name lowercased, spaces removed
source_id_suffix=$(printf '%s' "${LAYOUT_NAME}" | tr '[:upper:]' '[:lower:]' | tr -d ' ')
SOURCE_ID="${BUNDLE_ID}.${source_id_suffix}"

echo "Building ${BUNDLE_NAME} ${VERSION}"
echo "Bundle: ${BUNDLE_DIR}"
echo

# --- validate the layout source ---
python3 "${SCRIPT_DIR}/test_german.py"
python3 "${SCRIPT_DIR}/validate_layouts.py"

# --- assemble bundle from src/ ---
rm -rf "${BUNDLE_DIR}" "${STAGING_DIR}"
mkdir -p "${RESOURCES_DIR}"

cp "${SRC_DIR}/keylayouts/${LAYOUT_NAME}.keylayout" "${RESOURCES_DIR}/"
# Reuse the project-drawn GPLv3 template icon under the German layout name.
cp "${SRC_DIR}/icons/EurKEY Next.icns" "${RESOURCES_DIR}/${LAYOUT_NAME}.icns"

echo "Assembled bundle from src/"

# --- generate Info.plist ---
cat > "${CONTENTS_DIR}/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>${BUNDLE_ID}</string>
	<key>CFBundleName</key>
	<string>${BUNDLE_NAME}</string>
	<key>CFBundleVersion</key>
	<string>${VERSION}</string>
	<key>KLInfo_${LAYOUT_NAME}</key>
	<dict>
		<key>TICapsLockLanguageSwitchCapable</key>
		<true/>
		<key>TISIconIsTemplate</key>
		<true/>
		<key>TISInputSourceID</key>
		<string>${SOURCE_ID}</string>
		<key>TISIntendedLanguage</key>
		<string>de</string>
	</dict>
</dict>
</plist>
PLIST

# --- generate version.plist ---
cat > "${CONTENTS_DIR}/version.plist" << VPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>BuildVersion</key>
	<string>${VERSION}</string>
	<key>ProjectName</key>
	<string>${BUNDLE_NAME}</string>
	<key>SourceVersion</key>
	<string>${VERSION}</string>
</dict>
</plist>
VPLIST

echo "Generated Info.plist and version.plist"

# --- validate plists (plutil on macOS, plistlib fallback elsewhere) ---
validate_plist() {
	local plist="$1"
	if command -v plutil &> /dev/null; then
		plutil -lint "${plist}"
	else
		python3 - "${plist}" << 'PY'
import plistlib
import sys

with open(sys.argv[1], "rb") as f:
	plistlib.load(f)
print(f"{sys.argv[1]}: OK")
PY
	fi
}

validate_plist "${CONTENTS_DIR}/Info.plist"
validate_plist "${CONTENTS_DIR}/version.plist"

# --- verify plist identity values ---
python3 - "${CONTENTS_DIR}/Info.plist" "${BUNDLE_ID}" "${BUNDLE_NAME}" "${LAYOUT_NAME}" "${SOURCE_ID}" << 'PY'
import plistlib
import sys

plist_path, bundle_id, bundle_name, layout_name, source_id = sys.argv[1:]
with open(plist_path, "rb") as f:
	info = plistlib.load(f)

assert info["CFBundleIdentifier"] == bundle_id, info["CFBundleIdentifier"]
assert info["CFBundleName"] == bundle_name, info["CFBundleName"]
klinfo = info[f"KLInfo_{layout_name}"]
assert klinfo["TISInputSourceID"] == source_id, klinfo["TISInputSourceID"]
print(f"Info.plist identity verified: {bundle_id} / {source_id}")
PY

# --- stage package contents ---
if [[ ! -f "${REPO_DIR}/README.md" ]]; then
	echo "ERROR: root README.md not found at ${REPO_DIR}/README.md" >&2
	exit 1
fi

mkdir -p "${STAGING_DIR}"
cp -R "${BUNDLE_DIR}" "${STAGING_DIR}/${BUNDLE_NAME}.bundle"
for script in Install.command Uninstall.command; do
	if [[ ! -f "${PROJECT_DIR}/${script}" ]]; then
		echo "ERROR: missing ${PROJECT_DIR}/${script}" >&2
		exit 1
	fi
	if [[ ! -x "${PROJECT_DIR}/${script}" ]]; then
		echo "ERROR: ${PROJECT_DIR}/${script} is not executable" >&2
		exit 1
	fi
	cp "${PROJECT_DIR}/${script}" "${STAGING_DIR}/${script}"
	chmod 755 "${STAGING_DIR}/${script}"
done
cp "${REPO_DIR}/LICENSE" "${STAGING_DIR}/LICENSE"
cp "${REPO_DIR}/README.md" "${STAGING_DIR}/README.md"

# --- create zip with the bundle, installer scripts, license and docs ---
rm -f "${ZIP_PATH}"
(
	cd "${STAGING_DIR}"
	COPYFILE_DISABLE=1 zip -qry -X "${ZIP_PATH}" \
		"${BUNDLE_NAME}.bundle" Install.command Uninstall.command LICENSE README.md
)

# --- verify zip contents and executable bits ---
python3 - "${ZIP_PATH}" "${BUNDLE_NAME}" << 'PY'
import sys
import zipfile

zip_path, bundle_name = sys.argv[1:]
scripts = ("Install.command", "Uninstall.command")
with zipfile.ZipFile(zip_path) as zf:
	names = zf.namelist()

	top_level = {name.split("/", 1)[0] for name in names}
	expected_top_level = {f"{bundle_name}.bundle", *scripts, "LICENSE", "README.md"}
	if top_level != expected_top_level:
		raise SystemExit(
			f"unexpected zip top-level entries: {sorted(top_level)} "
			f"(expected {sorted(expected_top_level)})"
		)

	required_members = {
		f"{bundle_name}.bundle/Contents/Info.plist",
		f"{bundle_name}.bundle/Contents/version.plist",
		f"{bundle_name}.bundle/Contents/Resources/EurKEY German.keylayout",
		*scripts,
		"LICENSE",
		"README.md",
	}
	missing = required_members - set(names)
	if missing:
		raise SystemExit(f"zip is missing expected members: {sorted(missing)}")

	for script in scripts:
		info = zf.getinfo(script)
		mode = (info.external_attr >> 16) & 0o777
		if not mode & 0o111:
			raise SystemExit(f"{script} is not executable in the zip (mode {mode:o})")
		if not zf.read(script).startswith(b"#!"):
			raise SystemExit(f"{script} in the zip has no shebang")
print(f"Zip contents verified: {len(names)} entries, top-level {sorted(top_level)}")
PY

rm -rf "${STAGING_DIR}"

# --- test install and uninstall in a temporary HOME (macOS only) ---
if [[ "$(uname -s)" == "Darwin" ]]; then
	bash "${SCRIPT_DIR}/test_install.sh" "${ZIP_PATH}"
fi

echo
echo "Bundle build complete: ${BUNDLE_DIR}"
echo "Zip created: ${ZIP_PATH}"
echo "Version: ${VERSION}"
