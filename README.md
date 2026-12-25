# EurKEY German

A German-focused fork of [EurKEY Next](https://github.com/felixfoertsch/EurKEY-Next): the US keyboard layout for macOS, Linux, and Windows, with German characters on the Option/AltGr layer — and nothing else on that layer.

It keeps the familiar US base for English and code and adds only a small, fixed set of characters:

| Modifier + key | Output |
| --- | --- |
| `Option`/`AltGr` + `A` / `O` / `U` / `S` / `E` | `ä` / `ö` / `ü` / `ß` / `€` |
| `Shift` + `Option`/`AltGr` + `A` / `O` / `U` | `Ä` / `Ö` / `Ü` |

**Modifier key.** On macOS the modifier is **Option (⌥) on either side** of the space bar. On Linux and Windows it is **AltGr**, the **right Alt** key; the **left Alt** key stays the normal Alt key for menus and shortcuts.

**What is not there**

- No other extended characters: every other printable `Option`/`AltGr` combination types nothing — including `Shift`+modifier+`S` and `Shift`+modifier+`E` (no `ẞ`; plain `Shift`+`S` and `Shift`+`E` still give `S` and `E`).
- No dead keys and no Compose sequences.
- The base, Shift, Caps Lock, and Control layers, the numpad, and non-text keys stay as in EurKEY Next (US layout).

**ISO §/± stay on the base layer.** The ISO `§`/`±` key types `§` without Shift and `±` with Shift. On macOS that is the key left of `1`, and the extra ISO key next to left Shift types `` ` `` and `~`; on Linux and Windows PC keyboards the extra ISO key next to left Shift is `§`/`±` and the key left of `1` types `` ` `` and `~`. ANSI keyboards have no `§`/`±` key, so `§` and `±` are not available there — there is no dead key to fall back on.

**Caps Lock.** On macOS Caps Lock acts like Shift on every key, so `Caps Lock` + `Option` + `A`/`O`/`U` also types `Ä`/`Ö`/`Ü`. On Linux and Windows it only capitalizes letters.

**Shortcut caveats**

- macOS: `Command`+`Option` combinations resolve to the base map, so `⌘⌥` shortcuts do not produce umlauts.
- Windows: plain left Alt+`E` still opens menus (e.g. **Edit**). Windows can treat `Ctrl`+`Alt` as AltGr — including left `Ctrl`+left Alt — so `Ctrl`+`Alt` combinations can also produce AltGr output, and application or global `Ctrl`+`Alt` shortcuts may conflict.

## Download

Look for the packages below in [Releases](https://github.com/gogamid/EurKEY-Next/releases). If no release is listed, build from source (see [Build and test](#build-and-test)).

| Package (release asset) | Platform |
| --- | --- |
| `EurKEY-German-macOS.zip` | macOS — contains `EurKEY-German.bundle`, `Install.command`, `Uninstall.command` |
| `EurKEY-German-linux.tar.gz` | Linux — contains `EurKEY-German-linux/` |
| `EurKEY-German-windows.zip` | Windows (64-bit, Intel/AMD) |
| `SHA256SUMS` | Checksums for the three packages |

To verify downloads, run `sha256sum -c SHA256SUMS` in the download folder (Linux) or `shasum -a 256 -c SHA256SUMS` (macOS).

## Install and uninstall

### macOS

1. Unzip `EurKEY-German-macOS.zip` (or use a repository checkout; see below).
2. Double-click **Install.command** in the extracted folder, or in Terminal run `bash Install.command` there. From a checkout, run `bash macOS/Install.command`: it uses `macOS/build/EurKEY-German.bundle` and builds it first if missing. No sudo is needed.
3. Log out and back in manually (or restart).
4. **System Settings → Keyboard → Text Input → Edit… → +** → select **EurKEY German**, then choose it from the input menu.

`Install.command` installs only for the current user, at `~/Library/Keyboard Layouts/EurKEY-German.bundle`. It uses the `EurKEY-German.bundle` next to the script or, in a checkout, `macOS/build/EurKEY-German.bundle`. Installing the same bundle again changes nothing; if a different `EurKEY-German.bundle` is already installed, it stops and asks you to uninstall first.

**Uninstall:** first switch to another input source and remove **EurKEY German** under **System Settings → Keyboard → Text Input → Edit… → −**, then double-click **Uninstall.command** in the extracted folder (or run `bash Uninstall.command`; in a checkout `bash macOS/Uninstall.command`), and log out and back in. It removes only `~/Library/Keyboard Layouts/EurKEY-German.bundle`.

No quarantine bypass: these steps do not remove `com.apple.quarantine` or disable Gatekeeper. The bundle has its own bundle and input-source ID, so it can be installed next to upstream EurKEY Next.

### Linux

1. Unpack `EurKEY-German-linux.tar.gz` and open the `EurKEY-German-linux/` folder.
2. Run `./install.sh`. On X11, run `./install.sh --system` instead (it asks for sudo; X11 sessions only find layouts in `/usr/share/X11/xkb`).
3. Log out and back in.
4. Choose **EurKEY German** in your keyboard settings, or set it directly:

| Session | Setting |
| --- | --- |
| X11 | `setxkbmap eurkey_german` |
| Sway | `xkb_layout eurkey_german` |
| Hyprland | `kb_layout = eurkey_german` |

**Uninstall:** run `./install.sh --uninstall` in the unpacked folder (add `--system` if you installed with it).

**Caveats:** the package installs the XKB symbols `eurkey_german`; right Alt is level 3, while the base, Shift, and Control levels stay US. It has no dead keys and needs no Compose file; your other layouts and `~/.XCompose` are not changed. If you already have your own `~/.config/xkb/rules/evdev.xml`, the installer leaves it unchanged and tells you where to copy the `<layout>` block from (`xkb/rules/evdev.xml` in the unpacked package) so **EurKEY German** appears in layout pickers. Details: [Linux/README.md](Linux/README.md).

### Windows

1. Unzip `EurKEY-German-windows.zip`.
2. Open PowerShell as administrator in the unpacked folder and run `powershell -ExecutionPolicy Bypass -File install.ps1`.
3. **Settings → Time & language → Language & region → English (United States) → Language options → Add a keyboard** → select **EurKEY German**. If English (United States) is not in the list, add that language first.
4. Switch layouts with **Win + Space**.

**Uninstall:** keep the unpacked folder; in PowerShell as administrator there, run `powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall`. This takes the layout out of your own list and removes it from the system; other accounts on the PC remove it under Language options.

**Caveats:** needs 64-bit Windows on an Intel or AMD processor; Windows on ARM is not supported yet. The layout has its own DLL name and KLID (`ae750409`, layout ID `0e75`), so it can sit next to the official EurKEY for Windows and the upstream EurKEY Next layouts. A layout that is in use cannot be replaced or deleted; the installer renames it and Windows removes the old copy at the next restart. Details: [Windows/README.md](Windows/README.md).

## Build and test

Run these from the repository root:

```bash
python3 macOS/scripts/test_german.py
```

```bash
bash macOS/scripts/build-german.sh
```

Creates `macOS/build/EurKEY-German-macOS.zip` containing `EurKEY-German.bundle`, `Install.command`, `Uninstall.command`, `LICENSE`, and this README. The script runs `test_german.py`, `python3 macOS/scripts/validate_layouts.py`, verifies the zip contents and executable bits, and on macOS runs the install test below.

```bash
bash macOS/scripts/test_install.sh macOS/build/EurKEY-German-macOS.zip
```

Installs and uninstalls the built package with `Install.command` / `Uninstall.command` in a temporary `HOME` (never your real home directory); macOS only, and refuses to run as root.

```bash
bash Linux/scripts/build.sh
```

Creates `Linux/build/EurKEY-German-linux.tar.gz` and the extracted package folder `Linux/build/EurKEY-German-linux/`.

```bash
python3 Linux/scripts/test_xkb.py Linux/build/EurKEY-German-linux/
bash Linux/scripts/test_install.sh Linux/build/EurKEY-German-linux/
```

`test_xkb.py` types every key through libxkbcommon; `test_install.sh` installs and uninstalls in temporary home directories.

```bash
bash Windows/scripts/build.sh
```

Creates `Windows/build/EurKEY-German-windows.zip`. It cross-compiles the layout DLLs on Linux with Zig 0.16.0 (`mise install`; pinned in `.mise.toml`).

Requirements: Python 3; for the macOS build a Mac with `zip` and `plutil`; for the Linux tests `libxkbcommon` and xkeyboard-config (Debian/Ubuntu: `sudo apt-get install -y libxkbcommon0 xkb-data`); for the Windows build Zig 0.16.0. There is no Windows runner test in CI — `Windows/scripts/test_remote.sh <ssh host>` types every key on a real Windows PC.

## Continuous integration

[`.github/workflows/build.yml`](.github/workflows/build.yml) is the only GitHub Actions workflow. It runs on pushes to `main`, pull requests, manual dispatches, and `v*` tag pushes. The macOS job tests and builds `EurKEY-German-macOS.zip`; the Ubuntu job builds and tests the Linux package; a second Ubuntu job installs checksum-pinned Zig 0.16.0 and builds `EurKEY-German-windows.zip`. Each job uploads its package as an artifact. Only `v*` tag pushes run the release job, which alone has `contents: write`, writes `SHA256SUMS`, and runs `gh release create --verify-tag` to attach the three packages and the checksum file to the GitHub release.

## Credits and license

This fork keeps the upstream project's credits and licensing:

- [EurKEY Next](https://github.com/felixfoertsch/EurKEY-Next) by Felix Förtsch and contributors — the direct upstream of this fork.
- Original EurKEY layout by [Steffen Brüntjen](https://eurkey.steffen.bruentjen.eu/start.html).
- The macOS port is originally based on [Leonardo Brondani Schenkel's EurKEY-Mac](https://github.com/lbschenkel/EurKEY-Mac).
- License: [GPLv3](LICENSE), retained unchanged. The EurKEY layout and the layout icons drawn for the upstream project are licensed under GPLv3.
- The Iosevka font under `fonts/iosevka/` (used for the upstream PDFs) has its own [license](fonts/iosevka/LICENSE.md).

This fork is personal and independent; it is not affiliated with, sponsored, or endorsed by the upstream authors or the original EurKEY authors. Upstream files not changed by this fork — including the EurKEY Next, v1.2, v1.3, and v1.4 layouts, specs, docs, and website — remain in the repository for reference and attribution; the German packages contain only the EurKEY German layout.
