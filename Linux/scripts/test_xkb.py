#!/usr/bin/env python3
"""Type every key through libxkbcommon.

Compiles the generated files with the real library and compares what comes out
with the macOS layout: four levels of every key.

Usage:
	python3 Linux/scripts/test_xkb.py <output directory>

Set XKBCOMMON_LIB to the library path if it is not found automatically, and
XKB_CONFIG_ROOT if xkeyboard-config is not in the default location.
"""

import ctypes
import ctypes.util
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_xkb import KEYS, LAYOUT, LEVELS, load_variants

class RuleNames(ctypes.Structure):
	_fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]


def load_library():
	path = os.environ.get("XKBCOMMON_LIB") or ctypes.util.find_library("xkbcommon")
	if not path:
		sys.exit("ERROR: libxkbcommon not found")
	lib = ctypes.CDLL(path)
	for name in ("context_new", "keymap_new_from_names", "state_new"):
		getattr(lib, "xkb_" + name).restype = ctypes.c_void_p
	lib.xkb_keymap_key_by_name.restype = ctypes.c_uint32
	lib.xkb_keymap_mod_get_index.restype = ctypes.c_uint32
	lib.xkb_state_key_get_one_sym.restype = ctypes.c_uint32
	lib.xkb_keysym_to_utf32.restype = ctypes.c_uint32
	return lib


class Keyboard:
	"""One variant: types keys and returns the resulting text."""

	def __init__(self, lib, out, variant):
		self.lib = lib
		ctx = ctypes.c_void_p(lib.xkb_context_new(1))  # without default include paths
		for path in (out / "xkb", Path(os.environ.get("XKB_CONFIG_ROOT", "/usr/share/X11/xkb"))):
			if not lib.xkb_context_include_path_append(ctx, str(path).encode()):
				sys.exit(f"ERROR: cannot read {path}")
		names = RuleNames(b"evdev", b"pc105", LAYOUT.encode(), variant.encode(), b"")
		keymap = lib.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0)
		if not keymap:
			sys.exit(f"ERROR: variant {variant} does not compile")
		self.keymap = ctypes.c_void_p(keymap)
		self.state = ctypes.c_void_p(lib.xkb_state_new(self.keymap))
		self.shift = 1 << lib.xkb_keymap_mod_get_index(self.keymap, b"Shift")
		self.altgr = 1 << lib.xkb_keymap_mod_get_index(self.keymap, b"Mod5")

	def press(self, key, level):
		"""Press a key on a level and return the typed text."""
		mods = (self.shift if level & 1 else 0) | (self.altgr if level & 2 else 0)
		self.lib.xkb_state_update_mask(self.state, mods, 0, 0, 0, 0, 0)
		code = self.lib.xkb_keymap_key_by_name(self.keymap, key.encode())
		sym = self.lib.xkb_state_key_get_one_sym(self.state, code)
		char = self.lib.xkb_keysym_to_utf32(sym)
		return chr(char) if char else ""

	def type(self, *presses):
		"""Press keys in order and return the text of the last one."""
		text = ""
		for key, level in presses:
			text = self.press(key, level)
		return text


def check_variant(lib, out, variant, data):
	"""Returns (number of checks, list of failures)."""
	keyboard = Keyboard(lib, out, variant)
	checks, failures = 0, []

	def expect(what, got, want):
		nonlocal checks
		checks += 1
		if got != want:
			failures.append(f"{what}: got {got!r}, expected {want!r}")

	for key, code in KEYS.items():
		for level, index in enumerate(LEVELS):
			entry = data["keyMaps"][index]["keys"].get(str(code), {})
			if "deadKey" in entry:
				failures.append(f"{key} level {level + 1} starts a dead key")
				continue
			char = entry.get("output", "")
			expect(f"{key} level {level + 1}", keyboard.type((key, level)), char)
	return checks, failures


def main():
	if len(sys.argv) != 2:
		sys.exit(__doc__)
	lib, out = load_library(), Path(sys.argv[1]).resolve()
	failed = False
	for variant, (description, data) in load_variants().items():
		checks, failures = check_variant(lib, out, variant, data)
		print(f"{'FAIL' if failures else 'PASS'} {description}: {checks} checks, {len(failures)} failures")
		for failure in failures:
			print(f"  {failure}")
		failed = failed or bool(failures)
	sys.exit(1 if failed else 0)


if __name__ == "__main__":
	main()
