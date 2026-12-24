# System Frontier: Reimagined

An outer-space action game folded out of paper and run from a 1990s desktop. You fly a paper spacecraft through nebulas, asteroid fields and small planets, rescue lost files before pirates take them, and work your way to the Blot, the ink that is eating the system.

It is a new game in its own Godot project. It keeps the rules and the spirit of System Frontier. All pictures, models, letters, sounds and music are new.

![Collecting files in open space](docs/screenshots/04-open-space-files.jpg)

| | |
|---|---|
| ![The desktop](docs/screenshots/01-desktop.jpg) | ![The star map](docs/screenshots/02-star-map.jpg) |
| ![A duel over a planet](docs/screenshots/08-planet-duel.jpg) | ![The Blot](docs/screenshots/07-the-blot.jpg) |

More pictures, all taken from the running game, are in [docs/screenshots](docs/screenshots).

## Play it

These links always lead to the newest build that passed every check:

- **Android:** [SystemFrontierReimagined.apk](https://github.com/narmanb/system-frontier/releases/download/opus-56-godot-reimagined-latest/SystemFrontierReimagined.apk). Open it on the phone and allow the installation when asked. It needs Android 7 or newer on a 64-bit ARM device. It installs next to the original game and does not replace it.
- **Windows:** [SystemFrontierReimagined.exe](https://github.com/narmanb/system-frontier/releases/download/opus-56-godot-reimagined-latest/SystemFrontierReimagined.exe). One file for 64-bit Windows, no installer. It is not signed, so Windows may warn you: choose "More info", then "Run anyway".

It needs no account and no network. The only permission it asks for is vibration.

**Where to start:** choose *New campaign*, pick a crew, a ship and a star system, then launch the first sector. *How to fly* explains the rules in four short pages.

## What you do

- **Clean a star system of twelve sectors**, eight in open space and four on planets, in the order you like. The Blot comes last. There are four systems.
- **Ten kinds of mission:** file recovery, pilot rescue, relay repair, race, courier escort, black hole, deep survey, locked duel, defragmenting, and the Blot.
- **Live among eight crews.** They fight each other, steal files, hold grudges and return favours, whether you are there or not.
- **Build your ship:** twelve frames, five module bays, upgrades, rare parts and paint. Or draw your own: paint it from above on squared paper, and the Workshop folds it into a 3D paper ship.
- **Empty the Recycle Bin:** endless waves with an upgrade after each one, and a table of your best runs.

## Controls

The game shows the right hints for whatever you last touched.

| | Touch | Gamepad | Keyboard and mouse |
|---|---|---|---|
| Turn | Turn bar: it stays where you leave it, tap the middle to fly straight | Left stick | A and D, or arrows |
| Thrust | THRUST | A or LT | W, or up |
| Fly to the pointer | | | Hold right button |
| Fire | FIRE | RT or RB | Space or left button |
| Paper dart | DART | X or LB | X or Shift |
| Fold (dash through shots) | FOLD | B | C or F |
| Navigator (autopilot) | Compass icon | Y | Q |
| Call the Tinker (shop) | Launch menu | Right stick click | T |
| Orders and sector chart | Tap the windows | Back | Tab |
| Pause (Launch menu) | Launch | Start | Esc or P |
| Menus: press, back, turn pages | Tap | A, B, LB and RB | Enter, Esc, Page Up and Down |
| Camera distance | Options | Options | Mouse wheel, + and − |
| Mute, full screen | Options | Options | M, F11 |

There is no brake: space does not slow you down. Turn round and thrust to stop. Hit a rock or a ship and you bounce off, spinning; steer against the spin to catch it. On a touch screen, press between THRUST and FIRE to hold both.

**Options → Controls → Flying → Easy** brings back the simple way: point the left thumb or stick where you want to go, and the ship trims the drift and catches spins for you.

Options also has touch button size and opacity, left-handed layout, stick style, aim assist, automatic fire, vibration, screen shake, volume and difficulty.

## Graphics

| Preset | 3D resolution | Smoothing | Shadows | Scenery and effects | Suggested for |
|---|---|---|---|---|---|
| Low | 70% | off | hard, 1024 | 45% props, thinner effects | Older phones, longest battery life |
| Medium | 90%, Android 100% | 2×, Android off | soft, 2048 | 80% props | Retroid Pocket 5; standard on Android |
| High | 100% | 4×, Android 2× | soft, 3072 | everything | Galaxy S25 Plus; standard on PCs |

The windows and texts are always drawn at full resolution. A guard, switched on by default, lowers the 3D resolution further while frames arrive late.

On Android, smoothing is never combined with a lower 3D resolution, because Godot 4.7 loses graphics memory in every such frame ([124258](https://github.com/godotengine/godot/issues/124258), [126228](https://github.com/godotengine/godot/issues/126228)).

**If a start fails**, the next one opens with a blue page. It says how far the last start got and, on Android 13 and later, what the system recorded about the crash. Please send a picture of it. The game then starts in Safe Mode, which gets plainer with each failed start. Choosing a picture quality in Options ends Safe Mode.

The suggestions are educated guesses. Nobody has measured the game on these devices yet; see [docs/TESTING.md](docs/TESTING.md).

## Saves

Three campaigns, your ship designs, your best runs and your options are kept in the game's own folder:

- Android: inside the app. Uninstalling the game deletes them.
- Windows: `%APPDATA%\SystemFrontierReimagined`
- Linux: `~/.local/share/SystemFrontierReimagined`

Every save keeps the previous copy. If a file is damaged, the game restores that copy and tells you.

## Work on it

Use **Godot 4.7.2-stable**, the standard version without .NET. The renderer is Compatibility (OpenGL ES 3).

Open `godot-reimagined/project.godot` in the editor and press F5. From a terminal, inside this folder:

```sh
godot --path .                                            # play
godot --headless --path . --editor --import               # first import, needed once before the tests
godot --headless --path . --script res://tests/unit.gd    # rules and saves
godot --headless --fixed-fps 60 --path . -- --smoke       # the whole program tests itself
```

[docs/TESTING.md](docs/TESTING.md) lists every test and its last results.

### Build it

The export templates for 4.7.2 must be installed (*Editor > Manage Export Templates*). For Android, also set the Android SDK, a Java 17 SDK and a debug keystore in the editor settings. No release key is needed.

```sh
mkdir -p build/android build/windows build/linux
godot --headless --path . --export-debug "Android"          # build/android/SystemFrontierReimagined.apk
godot --headless --path . --export-debug "Windows Desktop"  # build/windows/SystemFrontierReimagined.exe
godot --headless --path . --export-debug "Linux x86_64"     # build/linux/SystemFrontierReimagined.x86_64
```

GitHub does the same after every push to the branch `opus-56-godot-reimagined`: the workflow `.github/workflows/reimagined.yml` tests, builds, plays through the finished Linux build and then replaces the two downloads above. You can also start it by hand from the Actions tab. It never touches the original game's builds or releases.

### Folders

| Folder | Contents |
|---|---|
| `src/sim` | The rules: ships, crews, missions, bosses. No graphics, fixed 60 steps a second. |
| `src/campaign` | Drives, rewards, shop, saves |
| `src/view` | The 3D world: folded models, landscapes, effects, camera |
| `src/ui` | The desktop, its windows and the flight display |
| `src/game` | The main program, one flight, the self-test |
| `src/core` | Options, controls, sound, shared maths |
| `data` | Ships, modules, crews, sectors and prices as JSON |
| `art`, `shaders` | Fonts, icons, textures, sound, music, materials |
| `tools` | The generators for all art, picture tools, checks |
| `tests` | Unit tests, mission bots, campaign bots |

## Known limits

- Tried on one real phone, by a player. Version 1.0.0 closed itself at start-up there; 1.0.1 ran, but the touch controls did nothing until a menu had been opened. Version 1.0.2 fixed that. Version 1.0.3 added the drawing board. Version 1.1.0 has new, faster flying with thrusters, bounces and spins, and the same player tried it. Version 1.2.0 has a turn bar for the left thumb, wider sectors with slaloms and bumpers, and new races. It has not been tried on a real phone yet.
- Landscape only.
- Saves and ships of the original game cannot be imported.
- The original's pixel ship editor is now a drawing board whose drawings are folded into 3D ships. Drawings from the original cannot be imported.

[docs/PARITY.md](docs/PARITY.md) compares every system with the original. [docs/PROVENANCE.md](docs/PROVENANCE.md) shows where each asset comes from.
