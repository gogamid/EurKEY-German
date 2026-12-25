# EurKEY German for Linux

EurKEY German, generated from the same macOS layout source.

## Installation

1. Download and unpack `EurKEY-German-linux.tar.gz`.
2. Run `./install.sh`. On X11, run `./install.sh --system` instead.
3. Log out and back in.
4. Choose **EurKEY German** in your keyboard settings, or set it yourself:

| Session | Setting |
| --- | --- |
| X11 | `setxkbmap eurkey_german` |
| Sway | `xkb_layout eurkey_german` |
| Hyprland | `kb_layout = eurkey_german` |

Remove everything with `./install.sh --uninstall` (add `--system` if you installed with it).

## Differences from macOS

- The right Alt key (AltGr) takes the role of Option; the left Alt key stays free for shortcuts.
- Only the German characters are on AltGr: AltGr+A/O/U/S/E type ä/ö/ü/ß/€, and Shift+AltGr+A/O/U type Ä/Ö/Ü. All other AltGr combinations type nothing.
- The key left of `1` types `` ` `` and ~. The extra ISO key next to left Shift types what the § key types on a Mac.
- Caps Lock only capitalizes letters. On macOS it acts like Shift on every key.
- The layout has no dead keys and needs no Compose file. ẞ is not on the layout. Your other layouts and `~/.XCompose` are not changed.

## How it works

The package installs an XKB symbols file named `eurkey_german` and adds it to the layout picker. Right Alt is mapped to level 3; the base, Shift, and Control levels stay those of the US layout. `install.sh` also copies the symbols file to `/usr/share/X11/xkb` with `--system` for X11 sessions.

## Development

```bash
bash Linux/scripts/build.sh                                # build the package into Linux/build
python3 Linux/scripts/test_xkb.py Linux/build/EurKEY-German-linux    # type every key through libxkbcommon
bash Linux/scripts/test_install.sh Linux/build/EurKEY-German-linux   # install and uninstall in a temporary home
```

The package includes the project's GPLv3 `LICENSE`.
