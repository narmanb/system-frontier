# Mechanics parity report

What happened to every system of the original System Frontier in this new game.

- **Compared with:** branch `experimental/recycle-bin` at `1db4969`. Its own list of systems, `docs/PARITY_MATRIX.md`, is the checklist used here.
- **Original files** are named without their folder: `sim_world.gd`, `npc_ai.gd` and so on live under `scripts/` in the repository root.
- **New files** are given from `godot-reimagined/`.
- **"Checked by"** names a test in `tests/unit.gd` ("unit"), the mission bots in `tests/playtest.gd` ("playtest"), the whole-campaign bots in `tests/campaign_run.gd` ("campaign bots"), or the self-test in `src/game/smoke.gd` ("self-test"). "Seen" means it was looked at in pictures of the running game, with no automated check. Bots prove that a mission can be flown and won; only unit tests prove a number. How to run them is in [TESTING.md](TESTING.md).

This is a new game built on the original's rules. It does not claim full parity. The counts are:

| Status | Rows |
|---|---|
| Preserved | 44 |
| Intentionally changed | 39 |
| Partially implemented | 5 |
| Not implemented | 4 |
| Not applicable or uncertain | 2 |

New names for old things: Avengers → Menders, Pirates → Tatterjacks, Predators → Silverfish, Renegades → Unbound, Fuzzy → Pulpkin, Knights → Vellum, Speed → Comet Post, Enforcers → Registry, Inner Demon → the Blot, Noble Programs → Master Disks, dragon → the Thousandth Crane, icon → file, ambulance → the Tinker, missile → paper dart, strategy mode → the Navigator.

## Flight and engineering

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Ten ship stats, 50 points, cap 8 | Preserved | Same stats, budget and cap | `ship_performance.gd` → `data/engineering.json`, `src/campaign/campaign.gd` | unit: workshop_ships |
| Modules, and a default for unknown ones | Preserved | Same five slots with the same mass, power and effect numbers. Names are new. | `data/engineering.json` → `data/engineering.json` | unit: formula_matches_original, workshop_ships |
| Performance formula and reactor overload | Preserved | Same formula | `ship_performance.gd` → `src/sim/blueprint.gd` | unit: formula_matches_original (31 ships computed by the original give the same numbers) |
| Campaign upgrades and components | Preserved | +0.8 per level, price × 1.55 per level, same six components | `campaign.gd` → `src/campaign/campaign.gd` | unit: upgrades_help, shop |
| Player flight | Intentionally changed | Faster and looser: 2.3 times the top speed, twice the thrust, 1.25 times the turn rate. Thrust never trims drift, and the engine cannot push past the limit. A knock leaves the ship spinning until the pilot steers against it. Easy flying (Options) trims the drift and catches spins. An empty tank leaves 24% thrust. | `sim_world.gd: _update_player` → `src/sim/sector_sim.gd: _fly_player` | unit: flight_feel; self-test |
| No brake | Preserved | Turn round and thrust to stop | `sim_world.gd` → `sector_sim.gd` | playtest (the bot stops this way) |
| Shield recharge, cloak, auto-repair after 5 s | Intentionally changed | Same rates. The shield fills 2.2 times faster after four quiet seconds. A fold fades a ship with a Tracing Veil for 1.7 s. | `sim_world.gd` → `sector_sim.gd: _fly_player` | unit: folding_fades_a_veiled_ship |
| Damage to the player | Preserved | 4 s of safety at the start; a shield soaks up to 85% of a hit | `sim_world.gd: damage_player` → `sector_sim.gd: hurt_player` | unit: kept_damage, kept_start, player_can_be_beaten |
| Thruster layout | Partially implemented | Zero, one or two pairs of side thrusters with the original effect on thrust, mass and fuel. They cannot be placed freely. | `ship_performance.gd` → `src/ui/workshop_box.gd` | unit: formula_matches_original |
| Hardpoint muzzles | Not implemented | Shots leave from the nose. Guns on the models are visual. | `ship_performance.gd: mount_world` | none |
| World of 2600 × 1800 that wraps | Intentionally changed | 5760 × 4032; bosses, duels 3600 × 2520. Distances, aim and AI all respect the edges. | `sim_world.gd: W, H` → `sector_sim.gd: size, to, dist` | unit: world_wraps |
| Fixed time step | Preserved | 60 steps a second, separate from the picture | `mission.gd` → `src/game/flight.gd` | unit: same_seed_same_flight |
| (new) Fold dash | Intentionally changed | A short jump through shots: 10 fuel, 2.4 s to recharge. It is the new defensive move. | new → `sector_sim.gd: _fold` | unit: heat_fuel_fold |

## Weapons

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Player gun | Intentionally changed | Same damage, rate, speed and heat per shot. Gun level 2 fires pairs and level 4 fires threes, sharing the damage. The Stamp Cannon splashes. | `sim_world.gd: fire_player` → `sector_sim.gd: _fire_player` | unit: kept_guns |
| Heat and overheating | Intentionally changed | At full heat the guns lock until heat is down to 45, and cool 1.6 times faster meanwhile. The original only blocked the next shot. | `sim_world.gd` → `sector_sim.gd` | unit: heat_fuel_fold |
| Missiles | Intentionally changed | Same 45 damage and 0.8 s pause. Darts speed up, lead the target and splash. | `sim_world.gd: fire_missile` → `sector_sim.gd: _fire_dart` | unit: kept_guns |
| EMP launcher | Intentionally changed | Same module numbers. It now fires a pulse that wipes shots and stuns enemies for 2.2 s within 270 px. The original fired a stronger missile. | `data/engineering.json` → `sector_sim.gd: _pulse` | unit: static_pulse |
| Enemy fire | Intentionally changed | Same rate and 310 px/s base speed. Shots and beams of the crews do double damage to the player. In a campaign sector nobody attacks until six seconds after the player first moves, or until the player shoots. Every crew has its own shot, number of shots and spread. | `sim_world.gd: ai_fire` → `sector_sim.gd: npc_fire` | playtest |
| A shot is used up by its first hit | Preserved | Same | `sim_world.gd: _update_bullets` → `sector_sim.gd: _move_shots` | playtest |
| Dropped cargo cannot be hit for 2.5 s | Preserved | Same | `sim_world.gd: destroy_ship` → `sector_sim.gd: _drop_cargo` | unit: kept_files_and_crime |
| Destroying a clean file is a crime | Preserved | +20 warrant, then an officer arrives. The first hit gives a warning. | `sim_world.gd: crime` → `sector_sim.gd: _shot_file, _law` | unit: kept_files_and_crime, law |
| Shooting an infected file | Intentionally changed | It cleans the file. In the original it counted as a crime. | `sim_world.gd` → `sector_sim.gd: clean_file` | unit: kept_files_and_crime |
| Beam ships | Intentionally changed | Same charge, 1.75 to 2.05 s burn, width and length. Double damage to the player. | `sim_world.gd: fire_beam` → `sector_sim.gd: fire_beam` | unit: kept_beams |
| Laser tint | Not applicable or uncertain | Visual. Shots were drawn anew. | `faction_palette.gd` | seen |

## Crews and AI

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Eight factions and their feelings for each other | Preserved | Same starting relations. New names, texts and looks. | `data/factions.json` → `data/factions.json` | unit: kept_campaign_plan |
| Faction war | Preserved | Tatterjacks and Silverfish attack everyone else, with or without you | `npc_ai.gd: faction_war` → `src/sim/pilot_ai.gd: at_war, choose` | unit: crews_live_without_the_player |
| Relations change how crews treat you | Intentionally changed | Same chance of hostility, −6 for the first shot, −10 for a kill. Relations can now also rise: rescues, repairs, deliveries, races, gifts, and beating a crew's enemies. | `sim_world.gd: spawn_ai, destroy_ship` → `sector_sim.gd: spawn_traffic, shift_relation` | unit: kept_relations_and_bounty; campaign bots |
| Relations view | Preserved | The Crews window | `directory_map.gd` → `src/ui/crews_box.gd` | self-test |
| Choosing a target | Preserved | Same weights: grudges first, thieves prefer cargo, hunters prefer the wounded | `npc_ai.gd: choose_target` → `pilot_ai.gd: _worth, choose` | playtest |
| Retaliation | Preserved | A shot crew fights back, for 12 s | `npc_ai.gd: retaliate` → `pilot_ai.gd: provoke` | unit: kept_relations_and_bounty |
| Which ships appear | Intentionally changed | Same ship types and weights. More traffic, new arrivals every 24 to 40 s, and the crew that lives in a sector turns up more often. | `sim_world.gd: spawn_ai` → `sector_sim.gd: spawn_traffic, _traffic` | unit: crews_live_without_the_player |
| A skirmisher from threat 2, a beam ship from threat 3 | Preserved | In file and black hole sectors | `sim_world.gd: ensure_special_enemies` → `sector_sim.gd: _require` | unit: kept_start |
| Collectors, carriers and the cargo badge | Intentionally changed | They still steal files. After about 78 s a thief warns, then folds home with the file (not on Relaxed). Friends hand files over. | `npc_ai.gd` → `pilot_ai.gd: _collector, _carrier` | unit: crews_live_without_the_player |
| Escorts, avoidance, ramming | Preserved | Same roles | `npc_ai.gd: update_ships` → `pilot_ai.gd: step, _escort, _touch` | playtest |
| Skirmishers | Intentionally changed | Same hit and run. A badly hurt one retreats once and then fights; before, it could run forever. | `npc_ai.gd: skirmisher_step` → `pilot_ai.gd: _skirmisher` | unit: hurt_duelists_turn_back |
| Beam ship behaviour | Preserved | Line up, charge, sweep | `npc_ai.gd: beam_step` → `pilot_ai.gd: _beam` | playtest |
| Icon defenders that join you | Preserved | Paperclip drones guard some files and join you when the file is safe | `sim_world.gd` → `pilot_ai.gd: _clip` | playtest |
| Law | Intentionally changed | Officers come at warrant 20. The original only talked about submitting; now you can: stop and hold fire, and pay twice the warrant. | `sim_world.gd: spawn_enforcer` → `sector_sim.gd: _law`, `pilot_ai.gd: _enforcer` | unit: law |
| Boss | Intentionally changed | The Blot: three stages with splotches to pop, ink floods, and supplies when its skin bursts | `sim_world.gd: spawn_boss` → `src/sim/bosses/blot.gd` | unit: blot_spills_supplies; playtest |
| Help when you are losing | Intentionally changed | New: once per sector a friend or crewmate joins for 45 s | new → `sector_sim.gd: _traffic` | playtest |
| Faction recolouring, flashing police cockpit | Not applicable or uncertain | Visual. Every crew has its own models. | `faction_palette.gd` | seen |

## Sectors and missions

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Icons to collect | Preserved | Files: worth 10 + 4 × threat, 14% infected, drifting. Infected ones scramble the controls. | `sim_world.gd: spawn_icon` → `sector_sim.gd: add_file, _take_file` | unit: kept_files_and_crime; playtest |
| Infection | Intentionally changed | New: ink spreads to a nearby file every 18 to 32 s | new → `sector_sim.gd: _spread_blot` | playtest |
| Fuel cells | Preserved | 3 + threat of them, 30 fuel each. Wrecks also drop fuel, tape, darts and salvage. | `sim_world.gd: spawn_fuel` → `sector_sim.gd: _populate, wreck` | unit: kept_start, kept_damage |
| Turrets, virus clouds, asteroids | Intentionally changed | Turrets and clouds as before. There are more rocks; they split, and ships bounce off them, spinning. Damage follows the speed of the blow. They stand in slalom rows with stars in the gaps. On planets, bumpers and mines take their place: a bumper throws a ship back faster than it came and does no harm. | `sim_world.gd: _update_hazards` → `sector_sim.gd: _move_hazards` | unit: flight_feel, wide_sectors; playtest |
| Collect everything, then leave by the gate | Preserved | File Recovery | `mission_controller.gd` → `src/sim/missions/recovery.gd` | playtest |
| Rescue | Intentionally changed | Three pods, now towed on a line, with ambushes | → `missions/rescue.gd` | playtest |
| Repair | Intentionally changed | Three relays, 2.2 s each, with ambushes | → `missions/repair.gd` | playtest |
| Race | Intentionally changed | Two laps of seven rings against three or four real opponents who fly with the same engine and drift as the player. Each rematch is a little easier. The original had checkpoints only. | → `missions/race.gd` | playtest |
| Courier | Intentionally changed | The courier has a hull, two addresses and raiders after it. It can be lost. | → `missions/courier.gd` | playtest |
| Scan | Preserved | Four hidden signals, 1.5 s each. One is a decoy. | → `missions/scan.gd` | playtest |
| Duel with a locked gate | Intentionally changed | The gate opens after the last duelist and a champion | → `missions/duel.gd` | playtest |
| Defragment | Preserved | Five blocks in order. Quick links pay 10 credits. | → `missions/defrag.gd` | playtest |
| Black hole and dragon | Intentionally changed | Tribute, fight or leave, as before. The fight was a dice roll; now you fight the Crane. | → `missions/black_hole.gd`, `src/sim/bosses/crane.gd` | playtest |
| Boss sector | Preserved | Needs all four Master Disks | → `missions/boss.gd` | campaign bots |
| Endless mode | Intentionally changed | Same waves, breaks, scoring and mini-boss every fifth wave. New: one of three updates after each wave, and slowly growing enemies after wave 4. | `mission_controller.gd` → `missions/endless.gd`, `src/sim/bosses/shredder.gd` | unit: kept_endless_score; playtest |
| Discoveries | Preserved | Same four kinds and rewards. The vendor also sells three darts. | `mission_controller.gd: _trigger` → `sector_sim.gd: _discover` | unit: kept_discoveries |
| Ambient programs | Intentionally changed | Passing pilots greet, gossip and comment instead | `mission_controller.gd` → `sector_sim.gd: say`, `pilot_ai.gd: _greet` | seen |
| Ambulance | Preserved | The Tinker: same goods and prices, at any time in a flight | `sim_world.gd: ambulance_offers` → `sector_sim.gd: shop, buy` | unit: kept_tinker_prices |
| Strategy mode | Intentionally changed | No separate campaign mode. The Navigator can be switched on and off in flight and flies any mission with your ship's real limits. | `sim_world.gd: _update_strategy` → `src/sim/navigator.gd` | playtest (it is the test pilot) |
| Test range with telemetry | Partially implemented | Test flight from the Workshop: a real sector where nothing counts. No target dummies and no telemetry report. | `free_flight.gd` → `src/game/main.gd: test_flight` | self-test |

## Campaign and saves

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Four drives with twelve directories each | Preserved | Any order, the boss last. Threat and number of files rise the same way. | `campaign.gd` → `src/campaign/campaign.gd`, `data/campaign.json` | unit: kept_campaign_plan, every_campaign_can_be_finished |
| The four Noble Programs | Intentionally changed | Now one race, one duel and two black holes hold them. In the original only two could be reached, so a campaign could not be finished. | `campaign.gd` → `data/campaign.json: disk` | campaign bots |
| Cleared directories | Intentionally changed | They can be visited again as patrols for 40% pay. A disk left behind stays there. | `campaign.gd` → `campaign.gd: settle` | unit: disk_left_behind_stays |
| Rewards and theme bonus | Preserved | Same idea and salvage bonus. New: a grade from C to S, each step paid once. | `campaign.gd: award_completion` → `campaign.gd: settle` | unit: pay_slip_adds_up |
| Losing | Intentionally changed | Losing or leaving gives back the state from before the launch. The original also let you keep what you had earned so far. | `docs/DECISIONS.md` D-026 → `campaign.gd: settle` | unit: losing_costs_nothing |
| Directory map | Intentionally changed | A 3D star map with Explorer and Properties windows | `directory_map.gd` → `src/view/star_map.gd`, `src/ui/map_desk.gd` | self-test |
| Upgrade bay | Preserved | The My Ship window: upgrades, components, rare parts, refit, livery | `directory_map.gd` → `src/ui/ship_box.gd` | unit: shop |
| Themes from directory names | Preserved | They choose the bonus and the crew that lives there. The scenery is chosen per drive. | `campaign.gd: theme_for` → `campaign.gd: theme_for` | unit: every_campaign_can_be_finished |
| Own directory names | Preserved | CUSTOM X: up to twelve names of 12 letters | `setup_screen.gd` → `src/ui/wizard_box.gd` | unit: custom_names |
| Saves | Intentionally changed | Three slots instead of one. Written to a temporary file first, with a backup. Damaged files are repaired or restored and the player is told. | `save_service.gd` → `src/campaign/vault.gd` | unit: save_round_trip, save_damaged, save_fuzz |
| Import of old saves | Not implemented | The new campaign has other sectors and prices. Old saves are neither read nor changed. | `save_service.gd` | none |
| High scores for the endless mode | Preserved | The five best runs | `save_service.gd` → `vault.gd` | unit: records |

## Ships and the factory

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| Starter hulls and faction ships | Intentionally changed | Twelve new 3D frames. The five open ones keep the original names and stats. The seven crew ships are new; two have the stats of their predecessors and the others were brought within the cap of 8 per stat. | `builtin_ships.gd` → `data/hulls.json`, `src/view/hull_kit.gd` | unit: workshop_ships; self-test |
| Factory: stats, modules, presets | Preserved | The Workshop: ten stats, five module slots, recipes, reactor load, live bars | `factory_editor.gd` → `src/ui/workshop_box.gd` | unit: workshop_ships |
| Factory: pixel painting | Intentionally changed | The Drawing Board: squared paper seen from above, 25 × 25, with 18 paints, glass, lights, engines and guns. A second sheet is glued on top. The game folds the drawing into a 3D paper ship. A drawing changes no numbers. | `editor_canvas.gd` → `src/campaign/sketch.gd`, `src/view/sketch_kit.gd`, `src/ui/draw_box.gd` | unit: drawings; self-test |
| Unlockable palettes | Preserved | Six liveries bought with salvage | `data/campaign.json` → `campaign.gd` | unit: shop |
| Canvas sizes, mirror, undo, fill, pick, precision pad, zoom | Partially implemented | Mirror, undo, redo, fill and four brushes. A magnifier shows the squares under a finger. One canvas size, no colour picker and no zoom. | `factory_editor.gd` → `src/ui/draw_box.gd` | self-test |
| Stencils and Auto-Clean | Partially implemented | Five new shapes to start from. The outline is always trimmed smooth, so there is nothing to clean. | `factory_editor.gd` → `src/campaign/sketch.gd` | unit: drawings |
| Library: save, delete | Preserved | Up to eight own designs | `factory.gd` → `vault.gd: save_hangar` | unit: workshop_ships |
| Library: duplicate, import and export as text, draft autosave | Not implemented | Unsaved work asks before it is thrown away | `factory.gd` | none |

## Presentation and platform

| Original system | Status | In the new game | Original → new file | Checked by |
|---|---|---|---|---|
| All drawing: ships, background, effects, black hole | Intentionally changed | New 3D paper models, sectors and shaders. Nothing visual was carried over; see [PROVENANCE.md](PROVENANCE.md). | `world_view.gd`, `win95.gd` → `src/view`, `shaders` | seen; `tools/originality.py` |
| Labels, health bars, charge arcs, cargo badge | Preserved | Drawn anew | `world_view.gd` → `src/ui/hud_marks.gd` | seen |
| Radar | Partially implemented | Small, large or rolled up. It cannot be dragged to another place. | `radar_window.gd` → `src/ui/radar.gd` | self-test |
| Tactical map | Preserved | The large sector chart, with names | `tactical_map.gd` → `radar.gd`, `src/ui/hud.gd` | self-test |
| Windows 95 look | Preserved | Kept as a style and redrawn from scratch: bevels, title bars, taskbar, Explorer | `win95.gd` → `src/ui/bevel_box.gd`, `win.gd`, `look.gd` | self-test (windows fit three screen shapes) |
| Touch controls | Intentionally changed | A turn bar that stays where it is left (or springs back, in Options), and THRUST, FIRE, DART and FOLD. One thumb can hold THRUST and FIRE together. Easy flying has one stick and three buttons. Size, opacity and side can be set. | `touch_controls.gd` → `src/ui/touch_pad.gd` | self-test (several fingers at once) |
| Gamepad | Preserved | Every screen works without touch. Touch pads hide while it is used. | `app_state.gd` → `src/core/controls.gd` | seen |
| Keyboard and mouse | Preserved | Also: fly to the pointer with the right mouse button | `project.godot` → `project.godot`, `src/game/flight.gd` | seen |
| Zoom in flight | Preserved | Mouse wheel, + and −, or the Camera distance option | `mission.gd` → `flight.gd`, `src/core/options.gd` | seen |
| Portrait screens | Not implemented | Landscape only | `app_state.gd` | none |
| Full screen | Preserved | F11 or Options. On Android the option shows or hides the system bars. | `app_state.gd` → `options.gd` | none on a device |
| Pause, lost focus, Android Back | Preserved | The Launch menu pauses. Losing focus opens it. | `mission.gd` → `flight.gd`, `src/game/main.gd` | self-test in part |
| Sound | Intentionally changed | 79 new sounds and 7 pieces of music instead of beeps | `sfx.gd` → `src/core/sound.gd` | not checked by ear |

## Faults of the original that were not carried over

1. A campaign could not be finished: the boss asked for four Noble Programs and only two could be reached.
2. Relations could only get worse.
3. "Rival racers" and "submit to inspection" existed only as text.
4. The long-range scanner and the size of the missile rack were computed but changed nothing. Now the scanner reveals hidden signals sooner and widens the radar, and the rack adds darts.
5. Shooting an infected icon counted as a crime.
6. AI ships measured straight distances and lost their targets at the edge of the world.
