# EurKEY German for Windows

EurKEY German, generated from the same macOS layout source. It has its own DLL name and KLID, so it can sit next to the [official EurKEY for Windows](https://eurkey.steffen.bruentjen.eu/download.html) and the upstream EurKEY Next layouts.

## Installation

1. Download and unpack `EurKEY-German-windows.zip`.
2. Open PowerShell as administrator in the unpacked folder and run `powershell -ExecutionPolicy Bypass -File install.ps1`.
3. Open **Settings → Time & language → Language & region**, choose **…** next to English (United States) → **Language options → Add a keyboard**, and pick **EurKEY German**. Without English (United States) in the list, add that language first.
4. Switch layouts with **⊞ + Space**.

Remove everything with `install.ps1 -Uninstall`. It takes the layout out of your own list; other accounts on the PC remove it under Language options.

The layout needs 64-bit Windows on an Intel or AMD processor. Windows on ARM is not supported yet.

## Differences from macOS

- The right Alt key (AltGr) takes the role of Option; the left Alt key stays free for shortcuts.
- Only the German characters are on AltGr: AltGr+A/O/U/S/E type ä/ö/ü/ß/€, and Shift+AltGr+A/O/U type Ä/Ö/Ü. All other AltGr combinations type nothing.
- The key left of `1` types `` ` `` and ~. The extra ISO key next to left Shift types what the § key types on a Mac.
- Caps Lock only capitalizes letters. On macOS it acts like Shift on every key.
- The layout has no dead keys. ẞ is not on the layout.

## How it works

`scripts/generate_kbd.py` turns the macOS layout into the C tables of a Windows keyboard layout DLL, the format of Windows' own layouts such as `kbdus.dll`, and writes `tests.json` with what every key has to type. zig cross-compiles them on any system. Windows loads a layout only in the shape of its own: code and tables in one section, file offsets equal to memory offsets, no entry point; `scripts/finish_dll.py` checks that. The layout comes twice: `amd64` for Windows itself, `wow64` for 32-bit programs, which keeps the 64-bit table layout.

`install.ps1` copies the DLLs to `System32` and `SysWOW64` and registers the layout under `HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layouts` with the ID `ae750409` (layout ID `0e75`). It refuses to touch IDs that belong to other layouts. A layout in use cannot be replaced; the installer renames it, and Windows deletes the old copy at the next restart.

## Development

```bash
mise install                                          # zig, pinned in .mise.toml
bash Windows/scripts/build.sh                         # build the package into Windows/build
bash Windows/scripts/test_remote.sh <ssh host>        # install on a Windows PC, type every key there
```

`build.sh` creates `Windows/build/EurKEY-German-windows.zip` and leaves `Windows/build/source/tests.json` and the generated C source in `Windows/build/source`.

`test_remote.sh` needs OpenSSH with an administrator account on the PC, and that user signed in at the screen: Windows loads keyboard layouts only in a desktop session, so the test runs there as a scheduled task. It types every key on every level, with Caps Lock, through `ToUnicodeEx`, in a 64-bit and a 32-bit process, and compares the result with the macOS layout.

The package includes the project's GPLv3 `LICENSE`.
