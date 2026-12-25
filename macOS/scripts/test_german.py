#!/usr/bin/env python3
"""Tests for the standalone EurKEY German macOS keyboard layout.

The checks are independent of the generated spec file:
- distinct layout identity, no actions and no dead-key states
- Base, Shift, Caps, Control, numpad, non-text and ISO/JIS base keys are
  preserved from EurKEY Next
- Option, Shift+Option and Caps+Option only contain the German characters
  ä/ö/ü/ß/€ and Ä/Ö/Ü, with empty outputs for unused printable combinations
- Command+Option resolves to the base map, not the extended Option map
- JIS and extra ISO key overrides do not leak extended Option characters

Usage:
	python3 macOS/scripts/test_german.py
"""

import itertools
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
MACOS_DIR = SCRIPT_DIR.parent
KEYLAYOUT_DIR = MACOS_DIR / "src" / "keylayouts"
GERMAN_PATH = KEYLAYOUT_DIR / "EurKEY German.keylayout"
NEXT_PATH = KEYLAYOUT_DIR / "EurKEY Next.keylayout"

sys.path.insert(0, str(SCRIPT_DIR))
from parse_keylayout import _read_keylayout_xml, parse_keylayout  # noqa: E402

KEYBOARD_TYPES = (0, 18)  # 0 = ANSI/ISO mapSet 16c, 18 = JIS mapSet 994

# Printable typing keys: letters, digits, punctuation, backtick, space and
# the extra ISO/JIS key codes. Return (36) and Tab (48) are non-text keys.
PRINTABLE_CODES = set(range(0, 36)) | set(range(37, 48)) | {49, 50, 93, 94, 95}

# Expected printable Option-layer outputs. Every other printable key must be
# empty on these maps.
OPTION_EXPECTED = {
	"3": {0: "ä", 1: "ß", 14: "€", 31: "ö", 32: "ü"},
	"4": {0: "Ä", 31: "Ö", 32: "Ü"},
	"5": {0: "Ä", 31: "Ö", 32: "Ü"},
}

# Modifier-map index that each modifier combination must resolve to.
# Indices: 0 Base/Command, 1 Shift, 2 Caps, 3 Option, 4 Shift+Option,
# 5 Caps+Option, 6 Option+Command (base outputs), 7 Control.
ALL_MODIFIERS = ("shift", "caps", "option", "command", "control")
MODIFIER_ALIASES = {
	"anyshift": "shift",
	"shift": "shift",
	"anyoption": "option",
	"option": "option",
	"anycontrol": "control",
	"control": "control",
	"command": "command",
	"caps": "caps",
}


class Checker:
	def __init__(self):
		self.checks = 0
		self.failures = []

	def check(self, condition, message):
		self.checks += 1
		if not condition:
			self.failures.append(message)


def modifier_matches(spec, state):
	"""Return True when a <modifier keys="..."> spec matches a modifier state."""
	mentioned = set()
	required = set()
	for token in spec.split():
		optional = token.endswith("?")
		name = token[:-1] if optional else token
		name = MODIFIER_ALIASES.get(name.lower())
		if name is None:
			raise ValueError(f"unknown modifier token {token!r} in {spec!r}")
		mentioned.add(name)
		if not optional:
			required.add(name)

	for mod in ALL_MODIFIERS:
		present = state.get(mod, False)
		if mod in mentioned:
			if mod in required and not present:
				return False
		elif present:
			return False
	return True


def resolve_map_index(modifier_map, state):
	"""Resolve a modifier state to a keyMap index using the modifier map."""
	for select in modifier_map["selects"]:
		for spec in select["modifiers"]:
			if modifier_matches(spec, state):
				return select["mapIndex"]
	return modifier_map["defaultIndex"]


def expected_map_index(state):
	"""Expected keyMap index in the EurKEY German modifier map."""
	if state.get("control", False):
		return "7"
	if state.get("command", False):
		if state.get("option", False):
			return "6"
		return "0"
	if state.get("option", False):
		if state.get("shift", False):
			return "4"
		if state.get("caps", False):
			return "5"
		return "3"
	if state.get("shift", False):
		return "1"
	if state.get("caps", False):
		return "2"
	return "0"


def key_output(key_map, code):
	entry = key_map.get(str(code), {})
	return entry.get("output", "")


def state_label(state):
	active = [mod for mod in ALL_MODIFIERS if state.get(mod, False)]
	return "+".join(active) if active else "none"


def check_identity_and_structure(checker, raw_root, german):
	checker.check(raw_root.tag == "keyboard", "root element is not <keyboard>")
	checker.check(raw_root.get("name") == "EurKEY German",
		f"layout name is {raw_root.get('name')!r}, expected 'EurKEY German'")
	checker.check(raw_root.get("group") == "126",
		f"layout group is {raw_root.get('group')!r}, expected '126'")

	# Distinct layout name and keyboard id across every committed keylayout.
	german_id = raw_root.get("id")
	checker.check(bool(german_id), "EurKEY German has no keyboard id")
	seen_ids = {}
	for path in sorted(KEYLAYOUT_DIR.glob("*.keylayout")):
		root = ET.fromstring(_read_keylayout_xml(str(path)))
		if path.name == GERMAN_PATH.name:
			continue
		seen_ids[root.get("id")] = path.name
		checker.check(root.get("name") != "EurKEY German",
			f"layout name 'EurKEY German' also used by {path.name}")
	checker.check(german_id not in seen_ids,
		f"keyboard id {german_id!r} also used by {seen_ids.get(german_id)}")
	checker.check(german_id != "-31468", "keyboard id collides with EurKEY Next (-31468)")

	# No actions, terminators, dead-key states or action references anywhere.
	checker.check(len(raw_root.findall(".//actions")) == 0, "layout contains <actions>")
	checker.check(len(raw_root.findall(".//action")) == 0, "layout contains <action>")
	checker.check(len(raw_root.findall(".//terminators")) == 0,
		"layout contains <terminators>")
	checker.check(len(raw_root.findall(".//when")) == 0, "layout contains <when>")

	for element in raw_root.iter():
		for attr in ("action", "next", "state"):
			checker.check(attr not in element.attrib,
				f"<{element.tag}> unexpectedly has {attr}= attribute")

	for key_map in raw_root.findall(".//keyMap"):
		for key in key_map.findall("key"):
			checker.check(key.get("output") is not None,
				f"keyMap {key_map.get('index')} code {key.get('code')} has no output")
			checker.check(key.get("action") is None,
				f"keyMap {key_map.get('index')} code {key.get('code')} still uses an action")

	for keyboard_type in KEYBOARD_TYPES:
		data = german[keyboard_type]
		checker.check(data["actions"] == {},
			f"keyboard type {keyboard_type}: parsed actions are not empty")
		checker.check(data["deadKeys"] == {},
			f"keyboard type {keyboard_type}: parsed dead keys are not empty")
		checker.check(data["terminators"] == {},
			f"keyboard type {keyboard_type}: parsed terminators are not empty")
		for index, key_map in data["keyMaps"].items():
			for code, entry in key_map["keys"].items():
				checker.check("action" not in entry and "deadKey" not in entry,
					f"keyboard type {keyboard_type} index {index} code {code}: "
					"has action/deadKey")

	raw_text = GERMAN_PATH.read_text(encoding="utf-8")
	checker.check("ẞ" not in raw_text, "layout contains capital sharp S (ẞ)")
	checker.check('<?xml version="1.1"' in raw_text,
		"layout does not declare the XML 1.1 header used by .keylayout files")


def check_modifier_map(checker, raw_root, german):
	checker.check(len(raw_root.findall(".//modifierMap")) == 1,
		"expected exactly one modifierMap")

	for keyboard_type in KEYBOARD_TYPES:
		data = german[keyboard_type]
		modifier_maps = data["modifierMap"]
		checker.check(list(modifier_maps.keys()) == ["f4"],
			f"keyboard type {keyboard_type}: modifier map id is not f4")
		modifier_map = modifier_maps["f4"]
		checker.check(modifier_map["defaultIndex"] == "7",
			f"keyboard type {keyboard_type}: defaultIndex is "
			f"{modifier_map['defaultIndex']!r}, expected '7'")

		indices = [select["mapIndex"] for select in modifier_map["selects"]]
		checker.check(indices == ["0", "1", "2", "3", "4", "5", "6", "7"],
			f"keyboard type {keyboard_type}: keyMapSelect indices are {indices}")

		for values in itertools.product((False, True), repeat=len(ALL_MODIFIERS)):
			state = dict(zip(ALL_MODIFIERS, values))
			expected = expected_map_index(state)
			actual = resolve_map_index(modifier_map, state)
			checker.check(actual == expected,
				f"keyboard type {keyboard_type}: modifier state "
				f"{state_label(state)} resolves to index {actual}, expected {expected}")

		# Command+Option must use the base keyMap, not the extended One.
		base = data["keyMaps"]["0"]["keys"]
		option_command = data["keyMaps"]["6"]["keys"]
		checker.check(set(option_command.keys()) == set(base.keys()),
			f"keyboard type {keyboard_type}: Command+Option keyMap key set "
			"differs from Base")
		for code in sorted(set(base.keys()) | set(option_command.keys()), key=int):
			checker.check(option_command.get(code, {}).get("output", "")
				== base.get(code, {}).get("output", ""),
				f"keyboard type {keyboard_type}: Command+Option code {code} "
				f"is {option_command.get(code, {}).get('output', '')!r}, "
				f"expected base {base.get(code, {}).get('output', '')!r}")

		for state in (
			{"command": True, "option": True},
			{"command": True, "option": True, "shift": True},
			{"command": True, "option": True, "caps": True},
			{"command": True, "option": True, "shift": True, "caps": True},
		):
			index = resolve_map_index(modifier_map, state)
			checker.check(index == "6",
				f"keyboard type {keyboard_type}: {state_label(state)} resolves to "
				f"index {index}, expected 6")
			key_map = data["keyMaps"][index]["keys"]
			for code, expected_output in ((0, "a"), (1, "s"), (14, "e"),
				(31, "o"), (32, "u")):
				actual = key_output(key_map, code)
				checker.check(actual == expected_output,
					f"keyboard type {keyboard_type}: Command+Option code {code} "
					f"outputs {actual!r}, expected base {expected_output!r}")


def check_base_preserved(checker, german, next_layout):
	"""Base, Shift, Caps and Control maps must be identical to EurKEY Next."""
	for keyboard_type in KEYBOARD_TYPES:
		for index in ("0", "1", "2", "7"):
			german_keys = german[keyboard_type]["keyMaps"][index]["keys"]
			next_keys = next_layout[keyboard_type]["keyMaps"][index]["keys"]
			checker.check(set(german_keys.keys()) == set(next_keys.keys()),
				f"keyboard type {keyboard_type} index {index}: key set differs "
				"from EurKEY Next")
			for code in sorted(set(german_keys.keys()) | set(next_keys.keys()), key=int):
				got = german_keys.get(code, {}).get("output", "")
				want = next_keys.get(code, {}).get("output", "")
				checker.check(got == want,
					f"keyboard type {keyboard_type} index {index} code {code}: "
					f"{got!r}, expected upstream {want!r}")


def check_base_expectations(checker, german):
	# Normal US base on the main (ANSI/ISO) map.
	us_base = [
		("0", 0, "a"), ("1", 0, "A"), ("2", 0, "A"),
		("0", 1, "s"), ("1", 1, "S"), ("2", 1, "S"),
		("0", 14, "e"), ("1", 14, "E"), ("2", 14, "E"),
		("0", 31, "o"), ("1", 31, "O"), ("2", 31, "O"),
		("0", 32, "u"), ("1", 32, "U"), ("2", 32, "U"),
		("0", 24, "="), ("1", 24, "+"), ("2", 24, "+"),
		("0", 50, "`"), ("1", 50, "~"), ("2", 50, "~"),
		("0", 10, "§"), ("1", 10, "±"), ("2", 10, "±"),
		("0", 49, " "), ("1", 49, " "), ("2", 49, " "),
		("0", 36, "\r"), ("0", 48, "\t"), ("0", 65, "."),
		("0", 82, "0"), ("0", 123, "\x1c"),
	]
	for index, code, expected in us_base:
		actual = key_output(german[0]["keyMaps"][index]["keys"], code)
		checker.check(actual == expected,
			f"main map index {index} code {code}: {actual!r}, expected {expected!r}")

	# §/± live on the extra ISO key (code 10), never on the ANSI backtick key.
	checker.check(key_output(german[0]["keyMaps"]["0"]["keys"], 50) == "`",
		"ANSI backtick key base output is not `")
	checker.check(key_output(german[0]["keyMaps"]["1"]["keys"], 50) == "~",
		"ANSI backtick key Shift output is not ~")
	for index in ("3", "4", "5"):
		for code in (10, 50):
			actual = key_output(german[0]["keyMaps"][index]["keys"], code)
			checker.check(actual == "",
				f"main map index {index} code {code}: {actual!r}, expected empty")

	# JIS base overrides are kept exactly and match the base map on Command+Option.
	jis_base = {
		"0": {24: "^", 30: "[", 33: "@", 39: ":", 42: "]",
			93: "¥", 94: "_", 95: ",", 102: " ", 104: " "},
		"1": {19: '"', 22: "&", 24: "~", 25: ")", 26: "'", 27: "=",
			28: "(", 29: "0", 30: "{", 33: "`", 39: "*", 41: "+", 42: "}",
			93: "|", 94: "_", 95: ",", 102: " ", 104: " "},
		"2": {24: "^", 30: "[", 33: "@", 39: ":", 42: "]",
			93: "¥", 94: "_", 95: ",", 102: " ", 104: " "},
	}
	for index, expected_map in jis_base.items():
		for code, expected in expected_map.items():
			actual = key_output(german[18]["keyMaps"][index]["keys"], code)
			checker.check(actual == expected,
				f"JIS map index {index} code {code}: {actual!r}, expected {expected!r}")

	# Normal US letters stay reachable on JIS as well.
	for index, expected in (("0", "a"), ("1", "A"), ("2", "A")):
		actual = key_output(german[18]["keyMaps"][index]["keys"], 0)
		checker.check(actual == expected,
			f"JIS map index {index} code 0: {actual!r}, expected {expected!r}")


def check_numpad_and_non_text(checker, german, next_layout):
	"""Numpad and non-text keys must keep their upstream outputs on every map."""
	for keyboard_type in KEYBOARD_TYPES:
		for index in map(str, range(8)):
			german_keys = german[keyboard_type]["keyMaps"][index]["keys"]
			next_keys = next_layout[keyboard_type]["keyMaps"][index]["keys"]
			for code in sorted(set(german_keys.keys()) | set(next_keys.keys()), key=int):
				if int(code) in PRINTABLE_CODES:
					continue
				got = german_keys.get(code, {}).get("output", "")
				want = next_keys.get(code, {}).get("output", "")
				checker.check(got == want,
					f"keyboard type {keyboard_type} index {index} non-text code "
					f"{code}: {got!r}, expected upstream {want!r}")


def check_option_layers(checker, german, next_layout):
	"""Option layers are limited to German characters; unused outputs are empty."""
	for keyboard_type in KEYBOARD_TYPES:
		for index in ("3", "4", "5"):
			key_map = german[keyboard_type]["keyMaps"][index]["keys"]
			expected = OPTION_EXPECTED[index]
			actual_nonempty = {}
			for code in sorted(PRINTABLE_CODES):
				got = key_output(key_map, code)
				want = expected.get(code, "")
				checker.check(got == want,
					f"keyboard type {keyboard_type} index {index} code {code}: "
					f"{got!r}, expected {want!r}")
				if got:
					actual_nonempty[code] = got
			checker.check(actual_nonempty == expected,
				f"keyboard type {keyboard_type} index {index}: printable outputs "
				f"{actual_nonempty!r}, expected only {expected!r}")

			# Space is explicitly empty on every Option layer.
			space = key_output(key_map, 49)
			checker.check(space == "",
				f"keyboard type {keyboard_type} index {index} space: {space!r}, expected empty")

			# No shifted Euro, no capital sharp S, and no other extended characters.
			checker.check(key_output(key_map, 14) in (("€" if index == "3" else ""),),
				f"keyboard type {keyboard_type} index {index} code 14: "
				"unexpected Euro/shifted output")
			checker.check(key_output(key_map, 1) in (("ß" if index == "3" else ""),),
				f"keyboard type {keyboard_type} index {index} code 1: "
				"unexpected sharp-S output")

	# JIS Option overrides must not leak backslash, pipe, backtick or comma.
	for index in ("3", "4", "5"):
		key_map = german[18]["keyMaps"][index]["keys"]
		for code in (93, 94, 95):
			got = key_output(key_map, code)
			checker.check(got == "",
				f"JIS map index {index} code {code}: {got!r}, expected empty")

	# Control map still matches upstream, including its key set; the extra
	# ISO/JIS codes are untouched there.
	for keyboard_type in KEYBOARD_TYPES:
		german_control = german[keyboard_type]["keyMaps"]["7"]["keys"]
		next_control = next_layout[keyboard_type]["keyMaps"]["7"]["keys"]
		checker.check(set(german_control.keys()) == set(next_control.keys()),
			f"keyboard type {keyboard_type}: Control key set differs from EurKEY Next")
		for code in sorted(set(german_control.keys()) | set(next_control.keys()), key=int):
			got = german_control.get(code, {}).get("output", "")
			want = next_control.get(code, {}).get("output", "")
			checker.check(got == want,
				f"keyboard type {keyboard_type}: Control code {code} is "
				f"{got!r}, expected upstream {want!r}")


def main():
	if not GERMAN_PATH.exists():
		print(f"FAIL — missing layout: {GERMAN_PATH}")
		return 1
	if not NEXT_PATH.exists():
		print(f"FAIL — missing upstream layout: {NEXT_PATH}")
		return 1

	raw_root = ET.fromstring(_read_keylayout_xml(str(GERMAN_PATH)))
	german = {kt: parse_keylayout(str(GERMAN_PATH), keyboard_type=kt)
		for kt in KEYBOARD_TYPES}
	next_layout = {kt: parse_keylayout(str(NEXT_PATH), keyboard_type=kt)
		for kt in KEYBOARD_TYPES}

	checker = Checker()
	check_identity_and_structure(checker, raw_root, german)
	check_modifier_map(checker, raw_root, german)
	check_base_preserved(checker, german, next_layout)
	check_base_expectations(checker, german)
	check_numpad_and_non_text(checker, german, next_layout)
	check_option_layers(checker, german, next_layout)

	if not checker.failures:
		print(f"PASS — EurKEY German: {checker.checks} checks passed")
		return 0

	print(f"FAIL — EurKEY German: {len(checker.failures)} of {checker.checks} checks failed")
	for failure in checker.failures:
		print(f"  - {failure}")
	return 1


if __name__ == "__main__":
	sys.exit(main())
