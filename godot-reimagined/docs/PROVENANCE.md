# Asset provenance register

Where every picture, model, letter, sound and tune in this game comes from.

**All of it was made for this project, by code in this folder.** Nothing visual or audible was taken from the original System Frontier, from the commercial game that once inspired it, from an asset pack, from the internet or from an image or sound generator. No generator reads a source picture, font or recording.

## Files

[assets.csv](assets.csv) lists all 102 asset files with their generator, size and SHA-256 fingerprint.

| Files | What they are | Made by |
|---|---|---|
| `art/fonts/desk.ttf`, `desk_bold.ttf`, `scissor.ttf` | Three typefaces. Every letter is defined as centre lines and widened into an outline. | `tools/art/make_fonts.py` |
| `art/ui/icons.png`, `.json` | 75 interface icons, stacked from cut-card shapes | `tools/art/make_icons.py` |
| `art/ui/faces.png`, `.json` | 12 radio portraits, built the same way | `tools/art/make_faces.py` |
| `art/ui/grain.png`, `shadow.png`, `dither.png` | Window surface, window shadow, and the pattern that dims the desktop | `tools/art/make_ui_textures.py` |
| `art/textures/paper_grain.png`, `ink_noise.png` | Paper fibres and ink noise for the 3D shaders | `tools/art/make_textures.py` |
| `art/sound/*.wav` (79) | Sound effects, synthesised from noise and decaying tones | `tools/art/make_sounds.py` |
| `art/music/*.ogg` (7) | The score, composed and synthesised note by note | `tools/art/make_music.py` |
| `art/ui/app_icon*.png` (4) | The app icon: a picture of the game's own ship and nebula | `tools/icon.tscn` |

## Models, places and effects

There are no model files. Ships, bosses, planets, stations, props, files and pickups are folded from coloured facets by code when the game starts.

| Source | Contents |
|---|---|
| `src/view/paper_kit.gd` | The folding tools every model uses |
| `src/view/hull_kit.gd`, `fleet_kit.gd`, `gear_kit.gd` | The 12 player frames, the crews' ships, mission gear |
| `src/view/boss_kit.gd` | The Blot, the Shredder, the Thousandth Crane |
| `src/view/thing_kit.gd` | Files, pickups, gates, stations, rocks, markers |
| `src/view/terrain.gd`, `prop_kit.gd`, `scenery.gd`, `globe.gd` | Landscapes, pop-up scenery, paper planets |
| `src/view/sector_stage.gd`, `star_map.gd`, `title_sign.gd` | Deep space, the star map, the title |
| `src/view/paper_fx.gd`, `shot_field.gd` | Confetti, smoke, sparks, shots, engine flames |
| `src/ui/bevel_box.gd`, `look.gd`, `win.gd` and the other files in `src/ui` | Windows, buttons, gauges and the taskbar |
| `shaders/*.gdshader` (15) | Paper, ink, sky, land, shields, beams, screen wipes |

## What does come from the original

Only rules, numbers and words. They are the user's own work.

- **Formulas and numbers:** the ship performance formula, module and price tables, faction relations, mission rules, weapon and hazard numbers. [PARITY.md](PARITY.md) names the source of each.
- **Test data:** `tests/fixtures/engineering_reference.json` holds the results of the original's formula for 31 ships.
- **Names:** most of the sector names (DESKTOP, FONTS, MUSIC and so on), the names of five open ship frames, and a few module names. The ships behind those names have new shapes.
- **Style as an idea:** the interface keeps the old desktop look because the user asked for it. Every window, button, icon and letter was drawn anew. No Microsoft logo, icon, font or text is used.

## How this was checked

`python3 tools/originality.py` runs here and in every build. It fails if

- an asset is missing from the register or differs from it,
- a `res://` path in the project leads nowhere, or
- a file of this project is identical to one of the original, or uses one of its exact colours. White and black are allowed.

Its last result: 453 files compared with 192, and 1,044 colours with 511. Nothing was shared.

The first run found nine colours that both games used, a few of them in the paint and crew lists. They were changed.

Code was compared once by hand. Of about 18,000 lines, 109 with 36 characters or more also occur in the original. They are engine calls such as `var rng := RandomNumberGenerator.new()`, project settings, one weapon description and a few rules. None of them draws anything.

**What this cannot prove:** whether two shapes look alike. That was judged by eye while drawing.

## Software used

Godot 4.7.2 (MIT licence) runs the game. Python 3.13 with numpy, scipy, Pillow, shapely and fontTools ran the generators, and ffmpeg encoded the music. None of it ships with the game except Godot itself.

Text uses the game's own fonts. If a player types a character they lack, the engine falls back to its built-in or the system's font.
