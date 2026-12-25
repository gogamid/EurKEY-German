# EurKEY German

Keep the US keyboard layout and type German characters without switching layouts.

## How to type

Hold **Option (⌥)** on Mac or **Right Alt (AltGr)** on Linux and Windows, then press:

| Key | A | O | U | S | E |
| --- | --- | --- | --- | --- | --- |
| You get | ä | ö | ü | ß | € |

Hold **Shift** as well for **Ä**, **Ö** or **Ü**.

## Install

### [Download for macOS](https://github.com/gogamid/EurKEY-German/releases/latest/download/EurKEY-German-macOS.zip)

1. Unzip the file and double-click `Install.command`.
2. Log out and back in.
3. Go to **System Settings → Keyboard → Text Input → Edit**. Click **+** and add **EurKEY German**.
4. Select it from the input menu in the menu bar.

To uninstall, switch to another layout, remove **EurKEY German** from the list and run `Uninstall.command`.

### [Download for Linux](https://github.com/gogamid/EurKEY-German/releases/latest/download/EurKEY-German-linux.tar.gz)

1. Extract the archive and open a terminal in the `EurKEY-German-linux` folder.
2. Run `./install.sh` on Wayland or `./install.sh --system` on X11.
3. Log out and back in, then select **EurKEY German** in your keyboard settings.

[Linux setup and removal](Linux/README.md)

### [Download for Windows](https://github.com/gogamid/EurKEY-German/releases/latest/download/EurKEY-German-windows.zip)

Requires 64-bit Windows on an Intel or AMD processor.

1. Unzip the file and open PowerShell as administrator in the extracted folder.
2. Run `powershell -ExecutionPolicy Bypass -File install.ps1`.
3. Go to **Settings → Time & language → Language & region**. Add **English (United States)** if needed.
4. Open its **Language options → Add a keyboard** and select **EurKEY German**.
5. Press **Win + Space** to switch layouts.

[Windows setup and removal](Windows/README.md)

## Credits

Based on [EurKEY Next](https://github.com/felixfoertsch/EurKEY-Next) by Felix Förtsch and contributors, [EurKEY](https://eurkey.steffen.bruentjen.eu/start.html) by Steffen Brüntjen and [EurKEY-Mac](https://github.com/lbschenkel/EurKEY-Mac) by Leonardo Brondani Schenkel.

[GPLv3](LICENSE) · [Iosevka font license](fonts/iosevka/LICENSE.md)
