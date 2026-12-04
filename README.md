# cs2-vscript-anywhere

Run your own CS2 scripts (`cs_script`, JavaScript) on **any map**, official maps like `de_dust2` included, without building a workshop map. You compile the script and its custom HUD files once, place them in the game folder, and spawn them from the console.

Useful for practice tools, measurements, debug overlays and quick experiments.

## What's in here

| File | What it is |
|---|---|
| [build-vscript.ps1](build-vscript.ps1) | PowerShell build script. It compiles your script (`.js`) and HUD files (`.xml` + `.css`) with Valve's `resourcecompiler.exe` and copies the compiled files to the right places in the CS2 folder. |
| [docs/VSCRIPTING.md](docs/VSCRIPTING.md) | Notes on the whole workflow: requirements, the compile pipeline and its gotchas, a script skeleton, a condensed API reference, custom HUD rules and open questions. Each claim is tagged **[verified]**, **[docs]** or **[guess]**. |

## Requirements

- Windows with PowerShell.
- Counter-Strike 2 with the **Workshop Tools** installed (CS2 settings → "Install Counter-Strike Workshop Tools"). They provide `resourcecompiler.exe`. You don't need to open the tools.
- An addon content folder under `content\csgo_addons\`. The `cs_script_demo` addon that ships with the Workshop Tools works.
- `sv_cheats 1` in game, needed for `ent_create`.

## Quick start

1. Put your three source files next to `build-vscript.ps1`:
   - `my_script.js`: the script
   - `my_hud.xml`: the HUD layout
   - `my_hud.css`: the HUD style

   See [docs/VSCRIPTING.md](docs/VSCRIPTING.md) sections 5 and 7 for a minimal script and layout.

2. Run the build, passing your own names and paths:

   ```powershell
   .\build-vscript.ps1 -Addon "cs_script_demo" -ScriptName "my_script" -UiName "my_hud" `
       -Cs2 "D:\SteamLibrary\steamapps\common\Counter-Strike Global Offensive"
   ```

   Or edit the defaults at the top of the script once and just run `.\build-vscript.ps1`.
   If PowerShell blocks the script, run `Set-ExecutionPolicy -Scope Process Bypass` first.

3. **Restart CS2.** A running game does not pick up new or changed compiled files.

4. Load a map, then in the console:

   ```
   sv_cheats 1
   ent_create custom_hud_layout {"layout" "panorama/layout/custom_game/my_hud.xml" "targetname" "my_hud"}
   ent_create point_script {"cs_script" "cfg/my_script.vjs"}
   ```

   The build script prints these exact commands for your file names when it finishes.

The script runs until the map changes. Run `ent_create` again after a map change, and only once per map: running it twice starts two copies.

### Build script options

| Parameter | Default | Meaning |
|---|---|---|
| `-Addon` | `my_addon` | Addon folder name under `content\csgo_addons` |
| `-ScriptName` | `my_script` | Script file name, without extension |
| `-UiName` | `my_hud` | Layout and style file name, without extension |
| `-Cs2` | `D:\SteamLibrary\...\Counter-Strike Global Offensive` | CS2 install folder |
| `-Src` | folder of the script | Where your source files are |
| `-NoPause` | off | Skip the "Press Enter" prompt at the end |

To build extra files, add entries to the `$items` list in the script.

## Status

CS2 scripting and especially custom HUDs (`custom_hud_layout`) are new and partly experimental. Some steps in the notes are still marked **[guess]**; section 8 of [docs/VSCRIPTING.md](docs/VSCRIPTING.md) lists what has not been confirmed yet. Corrections and test results are welcome.

This project is not affiliated with or endorsed by Valve.

## License

[MIT](LICENSE): free to use, modify and share, including commercially.

If this project or its notes helped you, a credit is appreciated (not required beyond the license terms), for example:

> Based on [cs2-vscript-anywhere](https://github.com/Ferdam/cs2-vscript-anywhere) by Daniel Meyer Dammous.
