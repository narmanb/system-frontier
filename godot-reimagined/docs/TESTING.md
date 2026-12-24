# Test record

What was tested, how to repeat it, and what nobody has checked yet. Last full run: 24 December 2026, version 1.2.0.

**Test machine:** a cloud Linux container with 4 virtual cores (Intel Xeon, 2.1 GHz), Godot 4.7.2-stable. It has no graphics chip: pictures are drawn by the processor (Mesa llvmpipe, OpenGL 4.5, Compatibility renderer). GitHub's build machine repeats the automated tests for every push.

## Overview

| Area | Result |
|---|---|
| Repository | Work is only on `opus-56-godot-reimagined`. Outside this folder the branch adds one file, the workflow. The original's branches and releases were compared with their starting state. |
| Import and run | Imports without errors. The project and the exported Linux build start and pass the self-test. |
| Gameplay | New campaign, flight, fights, loss and retry, reward, next sector and ending were played by bots and looked at in pictures. |
| Simulation | Crews fight, steal and carry files home without the player (`test_crews_live_without_the_player`). Edge cases are listed below. |
| Pictures | Every kind of place, mission and window was looked at. No file, colour or drawing code of the original is used. |
| Touch controls | Simulated fingers only. Safe areas were tested with made-up camera holes. |
| Keyboard, mouse, gamepad | Every binding in the README works with simulated events. |
| Saves | Saving, reloading, missing, damaged and newer files are tested. |
| Performance | Processor time measured, see below. No measurement on a graphics chip. |
| Exports | Android and Windows builds are made on every push. The Android app is started on an emulated phone each time, see below. The Windows build has never been started. |

## Not verified

- **Little play on real devices.** One player's phone so far. Version 1.0.0 closed itself at start-up; 1.0.1 ran and reached a flight, but the touch controls slept until a menu had been opened. The self-test had missed that because it changed the input device in mid-flight, which woke them; it now takes off the way a phone does. Version 1.1.0, with its new flying, was tried by the same player, who found the square touch stick wrong for it. Version 1.2.0 answers that with a turn bar; it has not been tried on a real phone.
- **No real frame rate.** The times below are processor times on the test machine. How fast a phone's graphics chip draws the picture is unknown.
- **No ears, no hands.** Nobody has listened to the sounds and music in play, felt the vibration, or held a real gamepad. Touch and buttons were tested with simulated events.
- **No human player.** Difficulty was tuned with bots. They know the rules and react quickly.

The checklist at the end covers these points.

## The crash of version 1.0.0

On that phone the program ended when the first 3D scene was drawn. There is no log from the phone, so the cause is a conclusion, not a proof:

- **Most likely: too many objects with shader settings of their own.** Godot 4.7's Compatibility renderer declares 256 entries for *instance uniforms* in its shaders and gives each object 16 of them, so only 16 objects fit. The title scene had dozens. Every further one read past the end. Desktop drivers forgive that, a phone's driver need not. On an Android emulator version 1.0.0 did not crash, but in one of its two graphics modes it logged "Too many instances using shader instance variables". Now each such object has a material of its own (`Skins.tune`).
- **Also removed: smoothing together with a lower 3D resolution.** On Android, Godot 4.7 loses graphics memory in every such frame (issues 124258 and 126228), and Medium, the standard on phones, used both.

In case that was not all, the program now records its start:

- `src/core/recorder.gd` writes down each step before trying it. The first scene is drawn piece by piece behind the start-up screen.
- After a failed start, a blue page names the last step and shows what Android recorded about the crash, with the library and function. Then the game starts in Safe Mode: first low detail, then without shadows, then with the engine's plain materials.
- `test_recorder` and `test_crash_record` cover the bookkeeping and the reading of Android's record, damaged ones included.

`tests/phone.sh` installs the app on a connected phone or emulator, watches it start, begins a campaign and a flight, then makes it crash on purpose and checks that the next start tells why. GitHub runs it for every push on an emulated Android 15 phone. That covers Android itself, but not the graphics driver of a real phone.

## Automated tests

Run them inside `godot-reimagined/`. The first line is needed once after cloning.

```sh
godot --headless --path . --editor --import
godot --headless --path . res://tools/check_scripts.tscn
godot --headless --path . --script res://tests/unit.gd
godot --headless --fixed-fps 60 --path . -- --smoke
godot --headless --path . --script res://tests/playtest.gd -- --runs=2
godot --headless --path . --script res://tests/campaign_run.gd -- --drive=SYSTEM --team=Menders --seed=5
python3 tools/originality.py
```

| Test | What it proves | Last result |
|---|---|---|
| `check_scripts` | Every script loads | 103 scripts, 0 bad |
| `unit.gd` | Ship formula against 31 reference ships of the original, prices, rewards, saves, the law, every number called "preserved" in the parity report, the start recorder | 4,028 checks, 0 failed |
| Self-test (`--smoke`) | Starts the real program. Opens every window at four screen shapes from 960 × 720 to 1760 × 720, checks that it fits and that a D-pad reaches every control in it. Goes from the desktop into a flight and back with simulated gamepad events alone. Tries every key, mouse button and gamepad button of the README in a flight, and three fingers at once. Launches all twelve sectors, loses one, abandons one, saves, reloads, plays the Recycle Bin and a test flight | 481 checks, 0 failed |
| `playtest.gd` | A bot flies every mission type through the real rules | 20 of 20 missions won; endless mode reached wave 10 in seven minutes, twice |
| `campaign_run.gd` | A bot plays whole campaigns, spending what it earns | 4 of 4 finished (table below) |
| `originality.py` | Every asset is registered, nothing is shared with the original | 102 assets, 0 problems |

| Campaign | Difficulty | Result |
|---|---|---|
| SYSTEM, Menders, Red Falcon | Standard | Finished: 12 flights, none lost, 9 minutes of flying |
| GAMES, Pulpkin, Red Falcon | Relaxed | Finished: 13 flights, 1 lost, 9 minutes |
| ARCHIVE, Vellum, Ivory Lance | Standard | Finished: 12 flights, none lost, 11 minutes |
| CUSTOM, Unbound, Amber Kite | Veteran | Finished: 13 flights, 1 lost, 15 minutes |

The table is from version 1.0. With the wider sectors of 1.2.0 a weaker bot (skill 0.6) finished SYSTEM with Menders on Relaxed, Standard and Veteran: 12 flights each, none lost, 12 to 18 minutes.

**Races** (1.2.0, ten courses each): a bot that flies the ideal line won seven. One that reacts a fifth of a second late and wobbles won one and came 2nd to 4th in the rest. One that reacts a third of a second late came 3rd or 4th. Rivals ease off a little with each rematch.

A person needs longer: a bot never looks around, reads or chooses.

**Saves** get special attention. The unit tests cut files short, fill them with junk, and load 1,600 randomly damaged copies. The game must repair or refuse each one without failing.

**Edge cases found and fixed along the way:** gamepad A and B did nothing in menus, because the engine binds only keys there; a wounded duelist could run for ever and leave the gate locked; shots, aim and AI lost their target at the edge of the world; a second finger could not press the taskbar while the first was steering.

## Balance, measured with a weaker bot

The bots above fly well. A second set used an average pilot (skill 0.7) without any upgrades, at threat 4.

- Seven of the twelve ships beat the Blot five times out of five. Red Falcon won 4 and Amber Kite 3. The three lightest ships (Wisp Needle, Night Moult, Mint Dart) lost all five.
- With upgrades bought along the way, all twelve full campaigns were finished: the three lightest ships, Red Falcon, Amber Kite and Cargo Warden, each on Relaxed and Standard. Only Mint Dart lost flights: three, on Standard.

```sh
godot --headless --path . --script res://tests/playtest.gd -- --kinds=boss --runs=5 --threat=4 --skill=0.7 --hull=mint_dart
godot --headless --path . --script res://tests/campaign_run.gd -- --drive=SYSTEM --team=Menders --seed=5 --skill=0.7 --hull=mint_dart --diff=standard
```

So the light racers are the hard mode. The ship picker calls them Scout, Hunter and Racer.

## Speed

`tools/measure.tscn` flies the real game, with interface and effects, on autopilot at 1600 × 720. "Processor time" is all work of the main thread for one frame except drawing. A 60 Hz frame lasts 16.7 ms.

| Scene | Preset | Average | 99% below | Worst | Most ships and shots | Draw calls | Triangles |
|---|---|---|---|---|---|---|---|
| Open space, threat 2 | High | 1.31 ms | 2.35 ms | 4.0 ms | 11 | 168 | 340,000 |
| Recycle Bin, wave 12 | High | 2.71 ms | 4.24 ms | 7.4 ms | 36 | 247 | 385,000 |
| The Blot | High | 1.16 ms | 2.43 ms | 7.9 ms | 13 | 243 | 390,000 |
| Planet, courier under attack | High | 1.36 ms | 2.89 ms | 4.1 ms | 21 | 264 | 230,000 |
| The same planet | Medium | 1.34 ms | 3.23 ms | 4.6 ms | 21 | 253 | 202,000 |
| The same planet | Low | 1.24 ms | 2.91 ms | 3.8 ms | 21 | 198 | 125,000 |

- **Stress test:** 77 ships and shots at once, twice the busiest scene above, cost about 2.1 ms per step of the simulation.
- **Presets:** Low draws 46% fewer triangles than High, at 49% of the pixels.
- **Loading** a sector took 1.5 to 1.7 seconds here, about 0.4 to 0.6 of them for computing the place itself.

```sh
godot --path . --resolution 1600x720 --fixed-fps 60 res://tools/measure.tscn -- --kind=endless --biome=silver_line --threat=6 --wave=12
```

## Builds

The workflow `.github/workflows/reimagined.yml` runs all of the above, then exports and checks the results.

| Build | Checked | Not checked |
|---|---|---|
| Android APK, arm64-v8a, Android 7 (API 24) or newer | Signature (debug key), package name, only one architecture, vibration as the only permission, contents come from the new project | Installing, starting, playing |
| Windows x86_64 | The file exists | Starting, playing |
| Linux x86_64 | The exported game runs the whole self-test | It is not published |

## Pictures

Every kind of place, mission, boss and window was looked at in pictures of the running game at 1280 × 720 to 1760 × 720, and visible faults were fixed. `docs/screenshots` holds fifteen of them. To take new ones:

```sh
godot --path . --resolution 1600x720 --fixed-fps 30 res://tools/ui_shot.tscn -- --kind=rescue --biome=chorus_veil --skip=8 --device=touch --shots=2 --out=/tmp/shot
```

## Checklist for a real device

1. Install the APK. The icon shows a red paper ship. The original game is still there and unchanged.
2. Start it. If a blue page appears, take a picture of it. The desktop fills the screen in landscape, and nothing hides under the camera hole or the rounded corners.
3. New campaign, SYSTEM, first sector. Leave the turn bar halfway: the ship keeps turning at half rate. Tap its middle: it flies straight. Fire with the right thumb meanwhile. All three buttons are easy to reach.
4. Press Home during a flight, then come back. The Launch menu is open and the game is paused.
5. Android's Back closes windows one by one and never ends the game without asking.
6. Finish the sector, close the game from the recent apps list, start it again. *Continue* shows one clean sector.
7. In Options, compare Low, Medium and High in a planet sector. Note which one stays smooth for five minutes, and how warm the device gets.
8. Listen: music, engine, guns, windows. Nothing should crackle or be much too loud.
9. Retroid Pocket 5: use only the buttons and sticks, menus included. The touch buttons disappear.
10. Windows: start the exe, press F11 twice, unplug the mouse and use the keyboard alone.
