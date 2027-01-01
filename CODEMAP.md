# SnowTrain code map

Where things are, so you can open one script instead of searching. Every script starts with a `##` header saying what it is and how to drop it in; read that first.
Not here: how to play and every scene node ([README.md](README.md)), and design decisions, owner's rules, known gaps and past milestones ([HANDOFF.md](HANDOFF.md)).
**Keep this file current:** a PR that adds, moves, renames or repurposes a script updates it.

## How it fits together

- `game/start.tscn` (the start scene, `TitleStart`) opens `game/main.tscn` as the title screen over the saved journey, or, with none saved and for a new journey, `game/title.tscn`, which sets the choices in `GameSettings` and then loads `game/main.tscn`. There `game/main.gd` hands them to the terrain, railway, sun and options before those start.
- **One seed makes everything.** `SnowMountainSettings` gives the natural ground height; `RailRoute` plans the line from that height alone; then `SnowMountainSettings.height()` asks the route back, so the ground is levelled under the track.
- **A line is one route, or several where valleys fork.** `RailLine` keeps a whole `RailRoute` for either side of each fork (`RailFork`); the train is always on `RailLine.objRoute`, and the other side hangs on it as a spur (`RailBranch.Kind.SPUR`, numbered from 10000, as is its station). The seed also picks the kind of line (`RailLine.Shape`: endless, there and back, round a lake).
- **Data and drawing are separate.** `RailRoute` makes plain data (`RailStation`, `RailBranch`, `RailTunnel`, `RailCrossing`); a `LineView` for each route, under `Railway`, draws what is near the train (`TrackMesh` chunks, `Station`, `Tunnel`, `Crossing` nodes).
- `Train` runs along a `TrainPath` over those tracks. `Journey` watches it for station calls, `ArrivalScene` plays them, `SaveGame` keeps them. The HUD reads `Train` and `Journey`.
- The world has a floating origin: the route works in world positions, nodes are placed in scene space (`Railway.to_scene()`).
- The line search runs on a worker thread and the terrain reads the route from its own threads, so take care with shared state in `rail_route.gd`.

## `game/`: the line

- `rail_route.gd` (`RailRoute`): the planner, by far the biggest script. Curves, bed heights, where stations, branches, tunnels and crossings go, and the levelled ground (`shape_ground()`).
- `rail_line.gd` (`RailLine`): the whole line: plans every route ahead, finds and tries out valley forks, swaps and cuts their sides, packs the line for the save (`get_line()`, `lay()`). `rail_fork.gd` (`RailFork`): one fork's data.
- `line_ground.gd` (`LineGround`): the levelled ground, trodden snow and tree-free strip over all routes together; what the terrain threads ask.
- `rail_track.gd` (`RailTrack`): base for anything the train can run on; `RailRoute` and `rail_branch.gd` (`RailBranch`: sidings, station loops, passing loops, valley spurs) extend it.
- `railway.gd` (`Railway`): the scene node. Makes the `RailLine` and runs its planning, holds the points settings (`dicPoints`), tells the views what to draw, darkens tunnels.
- `line_view.gd` (`LineView`): streams one route's chunks, stations, crossings (with the track on both lines through them), branches with their signals, and tunnels.
- `track_mesh.gd` (`TrackMesh`): ballast, sleepers and rails for one chunk.
- `rail_crossing.gd` (data) and `crossing/crossing.gd` (drawn): bridges and level crossings where the line meets itself.
- `tunnel/`: `rail_tunnel.gd` (data), `tunnel.gd` (lining), `tunnel_portal.gd` (mouth, and the hole cut in the ground shader).
- `station/`: `rail_station.gd` (data: platform, side, name), `station.gd` (platform, buildings, waiting people and parcels).

## `game/`: the train and the journey

- `train.gd` (`Train`): driving keys, points ahead, next stop, where the cars go (drawn between physics ticks, `get_shown_distance()`). `train_drive.gd`: the speed and power sums. `train_path.gd`: the way through the points.
- `train_car.gd` (`TrainCar`): one vehicle, its wheels, doors and markers; used by `loco.tscn` (and `loco_small`, `loco_medium`), `carriage.tscn` and `van.tscn`. `engine_smoke.gd`: chimney smoke (a CPUParticles3D in web builds, whose shaders load sooner). `carriage_windows.gd` (`CarriageWindows`): the windows lit at night, the light beside the train, and the people moving behind the glass. `train_lights.gd` (`TrainLights`): the headlamp's beam, the red rear lamp and the embers in the funnel at night.
- `journey.gd` (`Journey`): station calls, who is aboard and waiting, missed stations, totals. `jobs/folk.gd`: names, reasons, parcels. `jobs/passenger_look.gd` (`PassengerLook`): which passenger model (`station/passenger`, `station/passenger_1` to `_8`), height and coat each person has, and their figure.
- `arrival/`: `arrival_scene.gd` (the platform cutscene: the opening on the guard's whistle, who does what, and staying there until the player carries on), `arrival_cameras.gd` (`ArrivalCameras`: the views, when to cut, `film()` for something worth a close shot), `scene_replay.gd` (`SceneReplay`: the Replay button; records what `film()` was called for and plays it back with stand-ins), `little_scenes.gd` (`LittleScenes`: the small wordless stories, which ones at a stop, waving the train off), `regulars.gd` (`Regulars`: the people whose stories go on from stop to stop: who, the chapters, how far each is, saving), `slow_stories.gd` (`SlowStories`: fifteen more of their stories, told slowly, only tables), `regular_scenes.gd` (`RegularScenes`: acting out the first four's chapters), `story_player.gd` (`StoryPlayer`: acting out any chapter of the slow ones from its table), `stowaway_tail.gd` (`StowawayTail`: the puppy's tail at the engine's cab), `walker.gd` (one person's queue of actions, the icons over their head), `person_moves.gd` (`PersonMoves`: a person model's animations by name, and what stands in for a missing one), `icons/` (those pictures), `special_guards.gd` (`SpecialGuards`: who stands in for the guard on special days, by the real date: Santa, ghost, rabbit and so on), `guard_extras.gd` (`GuardExtras`: the fireworks or hearts that come with some of them), `platform_crowd.gd` (`PlatformCrowd`: people walking round each other and what stands there), `platform_door.gd` (`PlatformDoor`: one at a time through a door, the queue beside it), `station_panel.gd` (`StationPanel`: its card, with Continue this journey, Complete journey, Replay and the Return to engine tick box).
- `chase_camera.gd` (chase, front and rear views), `fly_camera.gd` (free flight).

## `game/career/`: the long game

- `career.gd` (`Career`): every table and rule: the train on each journey, upgrades and prices, points, tickets, when a journey can be finished; `user://career.cfg`. Static. A journey keeps the `Career.snapshot()` it set off with (`Journey.dicCareer`, in the save); empty is a free ride.
- `train_maker.gd` (`TrainMaker`): puts the career's cars under the `Train` (and in the title view) before the ride starts.
- `drivers_mate.gd` (`DriversMate`): station brakes and the mate that drives the whole journey, through the train's one lever.
- `cafe_break.gd` (`CafeBreak`): the driver's coffee every few stations.
- `ui/career_pages.gd` (`CareerPages`): the score page (pause menu) and the upgrades page (at the station where a journey was completed).

## `game/`: world, choices, screens, sound

- `main.gd` (`SnowTrainMain`): start-up, pause menu, HUD cycling, passing of time, what drives the music.
- `snow_mountain_settings.gd` (values in `mountains.tres`): valleys, peaks, ponds, thaws, the lake of a lake line. `snowy_tree.gd` (saved as `snowy_tree.tres`): the conifer, and its look without snow for the other seasons.
- `settings/`: `game_settings.gd` (seed, mountain types, times of day, options, audio buses; `user://settings.cfg`), `save_game.gd` (`user://journey.cfg` for the career, `journey_free.cfg` for a free ride). Both static, no autoloads.
- `title/`: `title_start.gd` (`TitleStart`: which title screen, from anywhere: `go()`, `new_journey()`), `title_camera.gd` (`TitleCamera`: the view of the train behind the menu in the main scene), `title_scene.gd` (the title for a new journey: the place picked, with its own small ground, trees and track). The title over the ride: `SnowTrainMain._open_title()`.
- `ui/`: `title_menu.gd` (also the pause menu), `new_journey_menu.gd` (`NewJourneyMenu`: ride, mountains, place, season), `options_menu.gd`, `about_menu.gd` (credits from `credits.txt`, then Godot's licences from the engine), `score_card.gd`, `loading_screen.gd`, `gradual_view.gd` (`GradualView`: web only, lets the 3D scene in a few new looks at a time behind the loading screen), `journey_panel.gd` (bottom card, slim between stations), `train_dials.gd` (drawn over the cab levers), `route_map_card.gd`, `hud_buttons.gd`, `key_hints.gd` (which key hints have been used and hidden, `user://key_hints.cfg`), `ui.gd` (shared look). `hud.gd`: the small read-out (fly keys; frame rate if the option is on) and snow line keys.
- `cab/`: `throttle_control.gd`, `reverser_control.gd` (on `cab_control.gd`); `points_control.gd` (on `cab_popup.gd`, stacked above the reverser by `cab_popup_rack.gd`); `cab_model_view.gd` shows the 3D lever.
- `music/`: `ride_music.gd` (`RideMusic`): what plays when (the ride, each station's own tune), the guard's whistle and the bell; `tune_maker.gd` (`TuneMaker`): makes the start of the next tune ahead of time; `lead_marimba.tres`: an instrument for the options. The music itself comes from `addons/noise_tunes/`.

## `game/season/`: seasons and weather

- `seasons.gd` (`Seasons`): the table of the four seasons (snow line lift, ground colours, day length, what falls), the first one from the date; hides the snow on models outside winter. Static. Which season a journey is in: `GameSettings.enmSeason`, `next_season()`, `start_season()`; kept in the saved journey.
- `weather.gd` (`Weather`): snow, rain, leaves and petals round the camera, bad weather coming and going; drawn by `shaders/falling.gdshader`. Greys the sky through `GameSettings.fltOvercast`.
- `season_props.gd` (`SeasonProps`): the season's parcels and the decorations on platforms, in front of houses and by clock towers, with their ModelOverride ids (`cargo/*`, `decor/*`). Static; `Journey`, `Station`, `ArrivalScene` and `Buildings` ask it. `placeholders/`: the models, made by `tools/build_decor.gd`.
- The season only changes the drawn snow line (`SnowMountainSettings.season_lift()`), never `snow_line`, which the route planner reads.

## `game/scenery/`: farmland, broadleaf trees and buildings

- `farmland.gd` (`Farmland`): the field grid, what grows in each field, hedges, and the season's colours. Mirrored in `snow_terrain.gdshader` (`farm_field()`); change both together.
- `broadleaf.gd` (`Broadleaf`): the blossom, green, gold or bare trees round the edges of the conifer clumps near the camera (`shaders/broadleaf.gdshader`).
- `undergrowth.gd` (`Undergrowth`): the young firs and bushes among the conifers: models, seasons' colours, how many (`NoiseTerrain.tree_mix`; the title screen scatters its own). Static.
- `building_sites.gd` (`BuildingSites`): where the buildings stand, picked from the seed on the natural ground (thread-safe, trees keep off them), and the village round a big station (`RailStation.is_big()`).
- `buildings.gd` (`Buildings`): the scene node that draws those near the camera: plinths, paint, roof snow, lit windows, clock hands. The title screen uses it too.
- `placeholders/`: the models, made by `tools/build_buildings.gd`.
- `SnowMountainSettings.prepare()` makes the first two; `ground_extra()` puts ice and farmland in COLOR.b.

## Shaders, addons, tools

- `shaders/night_windows.gdshader`, `window_glow.gdshader` (your own models' windows): lit by the global `night_lights`, which `GameSettings.apply_time()` sets. `roof_snow.gdshader`: snow laid over the roofs.
- `shaders/carriage_windows.gdshader`: the lit carriage windows and the people in them.
- `shaders/snow_terrain.gdshader`: the ground. Its thaw pattern mirrors `SnowMountainSettings.thaw()`; change both together. `tunnel_cutout.gdshaderinc`: the tunnel mouths.
- `addons/noise_terrain/`: streamed terrain, trees and clouds. `addons/model_override/`: swaps placeholders for your own models by id. Both are copied from JyveAFK/NoisyTerrain and JyveAFK/ModelOverride, so fix things there. The terrain is unchanged but for the impostor fix of NoisyTerrain's PR 51 (see HANDOFF.md), which the next full copy brings by itself.
- `addons/noise_tunes/`: makes and plays the music. Copied unchanged from JyveAFK/NoiseTunes, so fix things there; the styles used here are in `styles/train/`.
- `model_placeholders.cfg`: ids of models made from code. The placeholder scenes are built by `tools/build_*.gd`, whose headers give the size, origin and markers a replacement model needs; re-running one overwrites its scenes.
- **Exports:** `addons/model_override/export_files.gd` puts `model_placeholders.cfg` into every exported game (web too); without it everything made with `ModelOverride.instantiate()` is missing there.
- `credits.txt`: what the About screen says about us and anything from someone else; `addons/credits_export/plugin.gd` puts it into every export.
- `tools/*_check.gd` and `check_scripts.gd`: headless checks, one per area. `route_map.gd`, `station_stats.gd`: planner output. `screenshot.gd`, `title_shots.gd`: pictures (need a display).

## Where to start for common jobs

| Job | Open | Check with |
| --- | --- | --- |
| Where the line goes, slopes, station spacing | `rail_route.gd` (settings on `railway.gd`) | `route_check`, `station_stats` |
| Ground beside the track | `RailRoute.shape_ground()`, `snow_mountain_settings.gd` | `route_check` |
| Sidings, loops, points | `rail_branch.gd`, `train_path.gd`, `railway.gd` | `junction_check` |
| Bridges and level crossings: how they look, their track | `crossing.gd`, `tools/build_crossing.gd`, `LineView._get_crossing_chunks()` | `crossing_check` |
| Carriage windows at night, people in them | `carriage_windows.gd` (constants at the top), `carriage_windows.gdshader` | `train_model_check`, `screenshot -- --hour=22 --people=20 --shot=night:3300:side` |
| Headlamp, rear lamp, funnel glow: brightness, colours, where they go | `train_lights.gd` (constants at the top; markers `HeadLamp`, `TailLamp`) | `train_model_check`, `screenshot -- --hour=22 --shot=a:3300:tail` (or `funnel`, `front`) |
| How the train drives | `train_drive.gd`, `train.gd` | `scene_check` |
| Career: trains, prices, points, upgrades | `career.gd` (tables at the top) | `career_check` |
| How people look: models, heights | `passenger_look.gd`, the Journey node's Passengers group in `main.tscn` | `passenger_check` |
| Passengers, parcels, saving | `journey.gd`, `folk.gd`, `save_game.gd` | `journey_check` |
| Valley forks: how often, what suits, spurs | `rail_line.gd` (constants at the top) | `fork_check` |
| Short valley lines, lake lines, their share of seeds | `RailLine.make()`, `RailRoute.start_loop()`, `GameSettings.line_shape()` | `fork_check` |
| How Continue lays the line again | `RailLine.lay()`, `RailRoute.replay()`, `Railway.dicLine` | `continue_check`, `fork_check` |
| Something made from code is missing in an export | `model_placeholders.cfg`, `export_files.gd` | the exported game |
| Station cutscene: the beginning, view by view | `ArrivalScene._go_on_opening()` | `arrival_check` |
| The conductors of special days: their dates, words, fireworks and hearts, a new one | `special_guards.gd` (table, `for_date()`), `guard_extras.gd`; placeholders: `tools/build_special_guards.gd` | `special_guards_check` (pictures: `-- --shots=DIR`); in the game: Options > Conductor |
| Station cutscene: who does what | `arrival_scene.gd`, `walker.gd` | `arrival_check` |
| Little scenes on the platform: which, how often, a new one | `little_scenes.gd` | `little_scenes_check` |
| The regulars: who they are, their stories, a new one | `regulars.gd` (tables), `regular_scenes.gd` (acting), `Journey._add_regulars()`; placeholders: `tools/build_regulars.gd` | `regulars_check` |
| The slow stories: a chapter, a new story, who is in it | `slow_stories.gd` (tables, the header says how), `story_player.gd` (what a beat does); pictures: `icons/`; placeholders: `tools/build_stories.gd` | `regulars_check -- --story=NAME` |
| How often stories move on, how many at once, seasons and hours | `regulars.gd` (constants, `begin_call()`) | `regulars_check` |
| Animations a person model can have | `person_moves.gd`; the placeholders' own: `tools/placeholder_moves.gd` | `little_scenes_check` |
| Station cutscene: views, how long each stays, when it cuts | the Arrival node's Cameras group, `arrival_cameras.gd` | `arrival_check -- --shots=DIR` |
| Replay: what is worth playing again, how long, recording and playing | `scene_replay.gd` | `regulars_check`, `arrival_check` |
| People bumping into things on the platform | `platform_crowd.gd`, `platform_door.gd`, `Station.get_things()` | `arrival_check` |
| Completing a journey: the card, the confirm, the way to the upgrades | `station_panel.gd`, `arrival_scene.gd`, `SnowTrainMain._complete_journey()` | `career_check -- --part=station` |
| Music: when it changes, how it follows the train, the whistle | `ride_music.gd`, `SnowTrainMain._feed_music()` and `_on_whistle()` | `music_check` |
| Cameras | `chase_camera.gd` | `camera_check` |
| A new HUD lever that appears when needed | extend `CabPopup`, put it under `HUD/Popups` | `junction_check` |
| A new option, mountain type or time of day | `game_settings.gd`, `options_menu.gd` | `title_check` |
| The title screen: what is on it, Continue, new journeys | `title_menu.gd`, `new_journey_menu.gd`, `title_start.gd`, `SnowTrainMain._open_title()` | `title_ride_check` (pictures: `-- --shots=DIR`), `title_shots -- --new` |
| The version on the title screen | `config/version` in `project.godot` (Jyve sets it by hand), `title_menu.gd` | `title_shots` |
| A credit or licence for something brought in | `credits.txt` (it says how) | `title_check` |
| Use your own model | `model_placeholders.cfg`, the matching `tools/build_*.gd` header | `train_model_check` (train) |
| Fields | `farmland.gd` (`DIC_PALETTES`), `snow_terrain.gdshader` | `scenery_check`, `screenshot` |
| Seasonal parcels, decorations | `season_props.gd` (`DIC_CARGO`, `DIC_DECOR`), `career.gd` (`DIC_CARGO_VALUE`), `folk.gd` (`DIC_WHY`), `tools/build_decor.gd` | `season_check` |
| Season colours, snow line, day length, weather | `seasons.gd` (`ARR_SEASONS`), `weather.gd` (`DIC_KINDS`), `broadleaf.gd` and `undergrowth.gd` (`DIC_COLOURS`), `snowy_tree.gd` (`DIC_CAPS`) | `season_check`, `screenshot -- --season=N --weather=N --hour=N` |
| Where buildings stand, how many, village stations | `building_sites.gd`, `RailStation.FLT_BIG_SHARE` | `scenery_check` |
| Small trees and bushes in the woods: share, height, colours | `undergrowth.gd` (constants at the top) | `season_check`, `screenshot` |
| Long shadows of far trees | `tree_cast_strength`, `tree_cast_longest` on the NoiseTerrain in `main.tscn` | `screenshot -- --time=0` |
| Snow, grass and rock colours | `snow_terrain.gdshader` settings in `main.tscn` | `screenshot` |
| Ground builds slowly | `SnowMountainSettings.thread_copy()` and the `thread_view()`s of `line_ground.gd`, `farmland.gd`, `building_sites.gd` | `scenery_check`, `route_check` |
| The web build loads slowly or stands still | `web_shaders.gd` (`WebShaders`: leaves out shaders Godot never draws with, times the rest), `ui/gradual_view.gd` | the exported game's browser console |
| Stutter during the ride | `railway.gd`, `line_view.gd`, `buildings.gd` | `frame_time_check` |
