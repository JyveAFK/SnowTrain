# SnowTrain: handoff notes (17 Dec 2026, milestone 4: passenger jobs, arrival scene, route map)

For whoever continues this (person or AI). Read with `README.md`.

## Goal

A cozy Godot 4.8 train game: the player drives a train (accelerate / brake) along an endless
line through snowy mountains, through occasional tunnels, stopping at stations. Junctions
where the player picks left or right from a route map. Some stations are dead-end sidings:
drive in, pick up passengers, bring them back to the main line, drop them off or take them
one or two stations on. Line mostly above the snow line, sometimes dipping below into rocky,
patchy grass with clumps of trees.

## Rules from the owner

- Static typing everywhere; new code uses type-prefixed camelCase (`fltSpeed`, `nodTerrain`,
  `vc3Pos`, constants `FLT_G`). Copied addon code keeps its own snake_case.
- `##` class header saying what it is and "Drop it in" steps; `@export_group` sections.
- WorldEnvironment and Camera are their own nodes in the main scene, adjustable in the
  editor; scripts point at them and never create the Environment. The time of day is the
  one exception: it sets the sun's angle, colour and energy and the Environment's fog colour,
  ambient energy, exposure and sky colours (untick `bolUseTimeOfDay` on Main to keep yours).
- Long-running work shows progress (stage, %, console lines).
- README + HANDOFF per repo; headless tools in `tools/`.

## Done (build list items 1 and 2)

1. Project setup: NoiseTerrain addon copied from JyveAFK/NoisyTerrain (unchanged; built on
   4.5.1, loads and runs clean on 4.8-stable), `tools/check_scripts.gd`.
2. Snowy mountains: `SnowMountainSettings` (valleys, floors, peaks, frozen ponds, tree clumps)
   overrides NoiseTerrainSettings' `_noise_height`, `moisture`, `tree_moisture` and
   `ground_extra` (ice in COLOR.b). `snow_terrain.gdshader` replaces the addon ground shader.
   Snowy conifer from DownhillTerrain saved as `game/snowy_tree.tres`.

## Done (milestone 1: a train on a line)

3. Route planner: `RailRoute` (`game/rail_route.gd`), seeded and endless, planned 9 km ahead
   of the train (2 s for the first 9 km at start-up, then up to 2 ms a frame). Limits: 3.5%
   grade, 280 m radius, eased curves and grade changes. Cost terms are in `_look()`.
4. Track bed: `SnowMountainSettings.height()` / `tree_moisture()` / `ground_extra()` ask the
   route (thread-safe bucket lookup, see `bed_query()`); `natural_height()` is the ground
   without the railway (the planner reads that). The Railway plans the first stretch in the
   terrain's stage 2 (`stage_started`), before any cell is built.
5. Track: `TrackMesh` sweeps ballast, sleepers and rails in 200 m chunks (`Railway`), placed
   in scene space so they follow the floating origin. Buffer stop at distance 0.
6. Train: `Train` + `TrainCar` (loco and 3 carriages, scenes made by `tools/build_train.gd`),
   `TrainDrive` does the sums (also used by `tools/route_check.gd`). Each car's meshes sit in
   a ModelSlot "Model" (`train/engine`, `train/carriage`); with your own model in, TrainCar
   takes wheels ("Wheel..." nodes, a "roll" animation) and its length and bogie spacing
   (coupling and bogie markers) from it, and the slot moves `Loco/Smoke` to `SmokeMarker`.
   Checked by `tools/train_model_check.gd`.
7. Chase camera: `ChaseCamera`, behind the last car; C swaps with the fly camera. The terrain
   follows whichever camera is current (`target` left empty).

Checks: `tools/check_scripts.gd`, `tools/route_check.gd` (30 km: grade, radius, levelling,
trees, drive), `tools/scene_check.gd` (main scene headless for a minute).

## Done (engine smoke, title and options screens)

8. Engine smoke: `EngineSmoke` (`game/engine_smoke.gd`), a GPUParticles3D on the loco's
   chimney (`Loco/Smoke`, also made by `tools/build_train.gd`). World-space puffs, so they
   trail behind. Reads `Train.objDrive.fltPowerNow` and `fltSpeed`: idle wisp, chuffs in time
   with the driving wheels when working, a steady plume once the chuffs pass 7 a second.
   Materials are made in code (soft round puff, lit; `billboard_keep_scale` must stay on or
   the puffs never grow).
9. Choices: `GameSettings` (`game/settings/game_settings.gd`, static, saved to
   `user://settings.cfg`): seed, type of mountains (4 presets over `mountains.tres`, each with
   a planner valley preference), time of day (4 sun and sky sets), and options (smoke,
   chase camera distance, detail as NoiseTerrain.view_cells, read-out, fullscreen).
   `game/main.gd` on the main scene's root applies them in `_enter_tree`, before the terrain
   and Railway start. One seed drives both the terrain and the route planner.
10. Title screen: `game/title.tscn` is now the main scene. It shows the real start of the
   line for the choices (planned on a worker thread, ground in rings with the snow shader,
   the ride's tree clumps), with the train standing at it. Menu cards in `game/ui/` follow
   SolarPunk Glider's (`JyveAFK/SolarPunkGlider`, `game/ui/`), restyled wintry blue.

Checks: `tools/title_check.gd`; `route_check.gd` takes `--mountains=N --world-seed=N`.
Route check over 15 km, seed 3 for both: all four types pass; cuttings and embankments:
fells 10 m / 18 m, alpine 52 m / 57 m, giants 57 m / 50 m, gorges 45 m / 17 m.

## Done (ground beside the track, 17 Dec 2026)

Owner saw snow over the sleeper ends 77 km along the line. Cause: the flat bed was 4.2 m
each side and only 5 cm below the track bed, so a ground triangle reaching from the bed onto
a cutting slope rose over the sleepers; worst in cells coarser than the finest (`route_check`
at a 10.7 m vertex spacing: 12.7% of seed 1's line buried before, 0% now). Fixes:

11. `RailRoute.shape_ground()`: flat out to `fltFormationHalfWidth + fltShoulderWidth` (7.2 m),
   `fltFormationDrop` (0.3 m) below the bed, then a face of `fltSlopeSteepness` (0.65) eased
   in over `FLT_FACE_FOOT` and smooth-min'd into the hillside over `FLT_FACE_ROUND` (the
   FloatingIslands `edge_steepness` idea). `FLT_REACH` 80 -> 120 m; deeper faces steepen to
   fit. Exports on the Railway ("Ground beside the track").
12. `TrackMesh.ARR_BALLAST`: gravel shoulder to 3.9 m, dipping under the ground by 4.5 m.
13. Trodden band: `SnowMountainSettings.moisture()` drops to `FLT_TRODDEN_MOISTURE` (0.1)
   within `fltTrodHalfWidth` (9 m) of the line; the shader draws COLOR.r below 0.43 as grey
   trodden snow (dirt below the snow line), fading out past `trodden_fade_distance`. No
   trees grow there (`keeps_trees_off()`).
14. Shader patterns use `xz + mod(world_origin, PATTERN_WRAP)` (6144 m; every pattern scale
   divides it, origin moves are whole 4096 m cells) so snow no longer jumps on an origin
   shift. `n_huge` scale 6000 -> 6144, ice streaks 0.02 -> 1/48.

Shots: `docs/track_edge_shallow.jpg`, `_deep`, `_fill` (embankment), `_rails` (seed 1 at 3.1, 1.1, 3.75 km).
Cost: `height()` near the line about 30% slower (bigger buckets; `moisture()` now also
asks the route). Planner unchanged. The floating origin itself was already working.

## Done (milestone 2: stations and saving, 17 Dec 2026)

15. Station sites: `RailRoute._look_for_station()` picks them from nodes already planned, so
   the line goes exactly where it would without stations (station 0 at 15 to 135 m, by the
   buffer stop; then 1.5 to 3.5 km on, seeded, the first good / fair / poor site, see
   README). `_lay_beds()` eases the grade to 0 over `INT_LEVEL_LEAD` (10) nodes before a
   platform at up to `FLT_LEVEL_EASE` per node, and holds it level along it. A site is picked
   only once its platform nodes are planned but before the bed reaches the lead (the window
   is exactly 5 nodes: keep `INT_BED_LOOK - INT_LEVEL_LEAD - 1 >= platform nodes + tail + INT_COMMIT`).
16. Station ground through `height()` (no cell overrides): `track_query()` gives distance,
   bed, distance along and side; `flat_half_width()` (binary search over the station ranges,
   copied on write for the terrain threads) widens the flat to `fltYardWidth` on the
   platform side. `trodden()`, `keeps_trees_off()` and `near_flat()` (ice) follow it.
   NoiseTerrain building cells in front of the camera first changes nothing: the height
   function is the same whichever cell asks first, and stations are fixed 9 km ahead.
17. `Station` (`game/station/station.gd`): platform mesh plus pieces from ModelOverride ids
   (`model_placeholders.cfg`; placeholders by `tools/build_station.gd`). Railway streams them
   (`_stream_stations()`, `station_shown` signal) and moves them with the floating origin.
18. `Journey` (`game/journey.gd`): TRAVELLING -> CALLING (still, whole train beside a
   platform: off, unload, on, load, 0.5 s each, paused while moving, ended by leaving the
   platform) -> READY (saved) -> TRAVELLING when it leaves (the station's waiting people are
   made again from seed + station + visits). 72 seats, room for 12 parcels.
19. Saving: `SaveGame` (`game/settings/save_game.gd`, `user://journey.cfg`). New journeys
   save at once; each call saves. `GameSettings.bolContinue` (title's Continue, or R after
   its card) makes `main.gd` take seed, type, station and direction from the save; the
   Railway plans out to that station on a worker thread while the terrain is held
   (`set_process(false)` from its stage 3 until the line is ready); Train starts at the stop
   board (`intStartStation`, `intStartDirection`). Tools set `SaveGame.bolEnabled = false`
   (journey_check uses its own file via `SaveGame.strPath`).
20. Keys: F changes direction (was R); R asks "Back to <station>?" (tree paused, card on a
   CanvasLayer that keeps processing; Esc = Keep driving) then reloads the main scene.
21. `JourneyPanel` (card at the bottom), title menu Continue / New journey (press twice to replace).

Checks: `tools/journey_check.gd`, `tools/station_stats.gd`, station section in `route_check.gd`.

## Done (loading screen, 17 Dec 2026)

- `LuvDGodot.png` (repo root) is the boot splash (black background, shown at least 1.5 s)
  and the main scene's loading screen, `Loading` (`LoadingScreen`, `game/ui/loading_screen.gd`).
  It shows the stage (laying the line, building the mountains %) and hides once
  `Railway.bolReady`, the train is placed and `NoiseTerrain.is_ready_around(300, 4000, 1)`,
  at least 1 s and at most 120 s (wall clock). About 11 s headless on CPU.
  `tools/screenshot.gd` turns it off.

## Done (milestone 3: junctions, tunnels, cameras, dials, 17 Dec 2026)

26. Cameras: `ChaseCamera` has views CHASE, FRONT, REAR; C cycles them then the fly camera.
   The chase orbit pivots on the middle of the train (`Train.get_scene_point(half length)`),
   radius distance + half the train, aims at the pivot (look-ahead fades with cos(yaw)) and
   smooths the heading angle, not the position (was: pivot on the tail, so right-mouse
   orbits only covered the back half). In a tunnel it follows the centre line.
27. Dials: `TrainDials` (`game/ui/train_dials.gd`), adapted from SolarPunkGlider's
   instruments, beside `JourneyPanel.get_card_rect()`.
28. Junctions: `RailTrack` base (RailRoute and RailBranch), `RailBranch` (SIDING / LOOP),
   `TrainPath`, points keyed `Vector2i(branch, end)` (end 0 where it leaves, 1 where a loop
   rejoins) in `Railway.dicPoints`. Stations carry `intBranch` and `fltTrackOffset`.
29. Tunnels: `RailRoute._follow_tunnel()`, `RailTunnel`, `Tunnel`, `TunnelPortal`, terrain
   shader cutout; planner and ground code skip "buried" track (>20 m inside a tunnel and
   12 m or more below the other bed), so later lines may pass over tunnels.

Checks: camera_check, junction_check (seed 3, 40 km: 9 stations, 3 sidings, 1 loop; drove
in, called, backed out, drove on, through the loop), scene_check and journey_check pass.
route_check (30 km, seed 3): Fells 0 tunnels; Alpine 8 tunnels, 9% of the line, earthworks
over 25 m down from 23% to 8.5%; deep gorges 11 and jagged 4 tunnels; every tunnel and ground
check passes ("goes somewhere" fails on gorges and jagged as it does on main).

## Done (cab controls and quick fixes, 17 Dec 2026)

30. HUD: Tab (not in the fly camera) hides `HUD/Lower` (card, dials, throttle, reverser);
   the read-out lost the speed / lever / grade line (the dials and throttle show them).
31. Cab levers (`game/cab/`): `CabModelView` shows a ModelOverride model in its own little
   SubViewport world (transparent, own camera and lights) and turns its "Lever" node about
   X; `CabControl` (card, outlined text); `ThrottleControl` (drag / wheel / double-click,
   the train's lever follows a drag at `fltFollowRate`, coast notch on release),
   `ReverserControl` (`Train.change_direction()`, shakes when moving). Placeholders by
   `tools/build_cab.gd`, ids `cab/*`.
32. Show-when-needed controls: `CabPopup` (override `is_needed()`; `fltShown` slides 0..1)
   under a `CabPopupRack` (stacks them down the right edge, eased). `PointsControl`: within
   600 m of points (`Train.get_points_ahead()`), leans to the set track, names both, click =
   `flick()` (`Train.pick_side()`), greys when locked. The journey card no longer has the
   points line. The signal's branch feather is now five bigger, brighter lamps.
33. Tunnels: the chase camera no longer follows inside a tunnel (`Train.tail_in_tunnel()`
   and `fltTunnelHeight` removed); it stays put and looks at the train.
34. Time of day: `GameSettings.INT_TIME_CLOCK` ("Now") and `bolRealTime` (saved);
   `time_at_hour()` blends night, dawn and the four presets (each exact at its
   `ARR_TIME_HOURS`); `main.gd` advances the hour once a second. The Railway's tunnel
   dimming re-reads the ambient base when someone else changed it.
35. Platforms: `RailRoute.platform_kind()` / `platform_length()` (seeded per station: 25%
   short 90 m, 25% long 150 m, capped by the site window, see its comment);
   `RailStation.intLengthKind` / `length_name()`; Railway exports. Stations further along a
   saved line move (their lengths changed), so an old save continues at a station of the
   same number and name, elsewhere on the line.
36. Missed stations: `Journey._watch_passing()` marks a station once any of the train is
   beside its platform on its track; if the whole train gets `FLT_MISS_GAP` (150 m) past
   without a call, `intMissedStations` += 1 (saved as "missed"), `station_missed`; the card
   notes it for 8 s.
37. Smoke: `EngineSmoke._fade_behind()` squeezes the fade gradient to `fltBehindLife`
   (0.22) of the life while the camera is behind the train (within 400 m), puffs in the air too.
38. Esc: `TitleMenu.bolInRide` pause menu (tree paused); time and options apply live
   (`time_changed`, `options_changed`); seed / mountains changed -> New journey (asks once),
   Esc puts them back and resumes. Detail still needs a new ride.
39. Station flicker: the house plinth's top is 4 cm under the platform top (it overlapped it
   coplanar), and the ramps end 0.55 m below the bed, under the levelled ground (they ended
   in its plane).

Checks: `junction_check` drives the points lever (slides in, names, flicks both ways,
slides away); `journey_check` also checks platform lengths on the card, a missed station,
no miss for an overrun, and the time of day at each preset's hour.

## Done (milestone 4: passenger jobs, arrivals, route map, lag fix, station loops, 17 Dec 2026)

- **Lag spikes** (~127 ms every so often): `RailRoute.plan_step()` is now
  `commit_step(choose_curve())`. `choose_curve()` (the 900 m look-ahead, `measure_spans()` for
  bridges) only reads, and runs on a WorkerThreadPool task; `commit_step()` (cheap) runs on
  the main thread, never at the same time (packed arrays are shared by reference). Track
  chunks are 100 m and built with packed arrays (~4 ms); the Railway builds at most one heavy
  thing a frame (chunk, branch chunk, station, crossing, tunnel); stations and tunnel linings
  build in slices. `tools/frame_time_check.gd`: worst `Railway._process` 6.4 ms (was 26+),
  none over 8 ms over 25 km at 8x. `plan_step_now()` is for tools.
- **Station loops:** 70% of siding stations rejoin the main line (`fltStationLoopShare`).
- **Jobs:** `game/jobs/folk.gd` (names, coats, reasons; fills old saves); `Journey` keeps
  passengers as dictionaries (`from`, `to`, `name`, `coat`, `why`, `met`) and parcels (`from`,
  `to`, `kind`, `for`); `fltBackShare` 0.12; distance driven saved.
- **Arrival scene:** `ArrivalScene` + `Walker` (an action queue: walk, wait, face, hug, wave,
  hand over, vanish). Journey emits `call_started` and hands each step over with
  `take_step()`, so the scene and the plain timer call do the same bookkeeping. The train is
  held (`Train.bolHeld`, brake lever) while it plays.
- **Route map:** `RouteMapCard`, clickable points rings and station names (`route_to`).

## Done (milestone 5: polish, scoreboard, music, 18 Dec 2026)

- **HUD:** `HudButtons` (`game/ui/hud_buttons.gd`): round buttons, key under each: pause (Esc,
  top left), HUD (Tab), camera (C, `ChaseCamera.cycle_view()`), route map (M), top right.
  Buttons never take focus (Space stays with the train). Read-out (`HUD/Top/Info`) is fps and
  the view only; laying the line / building the mountains are printed (each stage, every 25%).
  `HUD/Top` (read-out + route map) and `HUD/Lower` are cycled by `SnowTrainMain.cycle_hud()`
  through `ARR_HUD_MODES` (both, lower only, top only, none). Key hints drawn on the throttle
  (S / X / W) and reverser (F). R key gone: "Back to <station>" is a pause-menu button
  (`TitleMenu.back_pressed`) that opens the same confirm card.
- **Scoreboard:** `ScoreCard.make()` on the pause screen's right (hidden while Options shows):
  km along the line, track height vs snow line, passengers carried, parcels delivered,
  distance driven, stations called at (sum of `dicVisits`), missed, aboard now.
- **Altitude:** over the slope dial, `Train.get_height_above_snow_line()` (thaws included).
- **Doors:** `TrainCar.get_doors()` reads `Door1`, `Door2`, ... markers (yours, then the
  placeholder's; the placeholder has none) and `VanDoor` on the last carriage.
  `ArrivalScene._door_on_platform()` takes each to the platform edge level with it; no markers
  -> middle of the carriage as before. `tools/arrival_check.gd` tests both.
- **Thaws:** `SnowMountainSettings.thaw()` / `snow_line_at()` (two-octave value noise on a
  32-bit integer hash) and `apply_thaw()`; `snow_terrain.gdshader` `thaw_amount()` mirrors it
  (same hash in uint). Defaults: 380 m, 3 km patches, share 0.15 (fells 0.1). Measured over
  30 km: 0 to 25% of the line below the snow line, in 0 to 5 stretches, by seed and type.
  The planner is unchanged, so lines and saves are the same as before.
- (Replaced on 31 Dec 2026, see "NoiseTunes music" below.)
- **Music:** `RideMusic` (`game/music/ride_music.gd`), the glider's `music.gd` in prefixed
  camelCase. `carry()` moves it to the root before a scene change, `take_carried()` swaps it
  into the next scene's `Music` node (title <-> ride, reloads). `fltHush` 0..1 replaces the
  bool (tunnel depth from `Railway.camera_in_tunnel()`, 0.6 while paused, 0.3 on the title);
  `ring_bell()` coming out of a tunnel (45 s gap, the glider's openness bell is gone);
  `resolve()` on `Journey.call_started`, `carry_on()` once the Journey is travelling again.
  Buses made in `GameSettings._make_buses()`; volumes and instrument saved. Checked by
  `tools/music_check.gd` (not listened to here: no audio in the container).

## Compromises in milestone 5

- The music has only been checked headless; levels and tunnel muffling need a listen.
- Thaws are per area, not along the line, so some seeds go 30 km without one.
- Door markers only use where they are along the carriage, not which side.

## Compromises in milestone 4

- (The single arrival camera and people walking through each other: solved on 28 Dec 2026, see there.)
- Route map is a straight strip (not a real map); it shows what's planned (about 9 km).
- Search still costs ~10 ms (worst ~50 ms) on the worker; fine on desktop, untested on web.

## Compromises in milestone 3

- Branch distances are measured along the main line, so a siding is a fixed 5 m beside it
  (no diverging branch lines, no switch blades or frogs drawn; rails just ease apart).
- Points reset to straight once the whole train is back on the main line.
- The lining is swept along the line; the ground cutout is one box per portal, so a hillside
  that meets the portal at a sharp skew may show a seam round the opening.
- No tunnel sounds or lamps inside yet (polish).
- A bridge over a tunnel's hill is never planned: tunnels keep 150 m clear of crossings.

## Done (web export and Continue, 21 Dec 2026)

- **Web build without buildings, people, cab levers, signals, bridges, tunnel mouths:** Godot
  leaves `.cfg` files out of exports, so `ModelOverride.instantiate()` found no placeholders.
  The plugin now adds `model_placeholders.cfg` itself (`addons/model_override/export_files.gd`,
  same change in JyveAFK/ModelOverride).
- **Continue** got slower with distance (it planned from km 0). Each look-ahead's answer is
  one of `RailRoute.ARR_CURVES`; they are kept as one byte each and saved under "line" with
  `get_line_check()` (planner version, settings, and every node's position, ground and bed).
  `Railway._replay_line()` lays them (`RailRoute.replay()`) and plans afresh when the check
  differs or a save has none; `Journey._start()` then saves the new line at once.
  **Raise `RailRoute.INT_PLANNER_VERSION` when a code change makes the planner choose or lay a
  different line.**
- **Look-ahead** about 1.5 times faster, same lines: `_old_track_cost()` skips along
  stretches that are well clear, `_look()` stops once its chain can't win.
- Known: with 4.8-stable's Compatibility renderer (web), trees from NoiseTerrain showed
  random bright colours in a software-rendered browser here. A MultiMesh with custom data but
  no colours reads the custom data as its colours; the owner's own web build didn't show it.
  Fixed by the NoisyTerrain update below.

Checks: `continue_check`; `journey_check` also checks both ways of continuing. Its "first
station" checks failed in the container because the check gave up after about 50 s, loading included;
since 27 Dec 2026 it waits up to 200 s for a call to end.

## Done (farmland and buildings, 21 Dec 2026)

- **Farmland** (`Farmland`): SolarPunk Glider's hashed field grid, but a field is farmed when its
  own middle and corners suit (valley floor, gentle, no pond, inside a farmed patch). The
  terrain has one number per vertex for it: COLOR.b is 0.5 for plain ground, up to 1 for
  ice, down to 0 for farmland. Near the farmland's outer edge it is a distance
  (`Farmland.inside_by()`), so the edge stays a clean line between vertices. The shader works
  out the fields itself, from the same hashes.
- **Buildings**: `BuildingSites` picks at most one site per 640 m square from the seed and the
  natural ground, never from the line, so the planner is untouched: `INT_PLANNER_VERSION`
  stays 1 and saved lines still load. `Buildings` leaves out what the railway has taken the
  ground of. Villages (`RailStation.is_big()`, by seed and station number) are picked once
  the line beside them is laid.
- **Night**: the global shader value `night_lights`, set with the time of day.
- Checks: `scenery_check`; `frame_time_check` also times `Buildings`. The web export was
  opened in a browser: buildings, lit windows, roof snow and fields all draw.

Compromises:

- Hedges are painted on the ground, not raised.
- No chimney smoke from houses. Station houses keep their own look (no snow or night
  windows of this kind).
- Terrain threads do more work per point (tree cover about 12 us against 3 before), so the
  ground loads slightly slower.

## Done (faster ground building, 22 Dec 2026)

- **NoisyTerrain updated** (its PRs 13 to 18): cells are built by high-priority tasks that go straight
  on to the next cell, each from its own `thread_copy()` of the settings.
- **Most of a cell's time was SnowTrain's own lookups** (fields about half, track a third), and
  the threads queued for them. `SnowMountainSettings.thread_copy()` now also gives each cell a
  `thread_view()` of:
  - `Farmland`: remembers the last two fields, so points in the same field skip the hashing;
  - `LineGround`: knows the 256 m squares with track (`RailRoute.get_near_squares()`) and answers
    for the rest without asking the routes;
  - `BuildingSites`: looks a 640 m square up once.
- A view is for one thread and one cell: it goes by the track laid when it was made. Anything new
  that `height()`, `moisture()`, `tree_moisture()` or `ground_extra()` asks should get one too, and
  a new variable in these three classes that affects their answers must be handed to the view.
- Measured (4 cores, headless, seed 3, the first 375 cells): 29.3 s before, 26.1 s with only the
  addon, 12.7 s now. Of 160 cells on each of seeds 2, 3, 6 and 8, all ground is the same and so
  are the trees, but for 2 more on seed 6: the new addon no longer skips a whole tree square
  because its middle is trodden.

## Done (valley forks, valley lines, lake lines, 22 Dec 2026)

- **Two whole routes.** A fork (`RailFork`) keeps a complete `RailRoute` for each side, the same
  up to the points. objA is the line as it would have been, objB a `copy()` steered off by
  `branch_off()`. The train is always on `RailLine.objRoute`; the other side hangs on it as one long
  `RailBranch` (`Kind.SPUR`). Driving onto it swaps the two (`change_side()`), so nothing
  else has to know about forks. Passing the first station on a side decides it (`decide()`,
  `finish_at()` cuts the other).
- **Finding them:** from 5 to 15 km on, a cheap look every 100 m (`fork_side_here()`); a
  promising place is tried in full out of sight, 9 km ahead, and dropped if a side has no
  station within 7 km, too much earthwork, or stays too close. In a survey of 32 worlds (seeds 1 to
  8 as endless lines, every type, 50 km) 11 had a fork, mostly the fells and gorges. The knobs are at the top
  of `rail_line.gd`.
- **Numbers:** a spur and its station are 10000 + the fork's index; the first station past the points
  has the same number on either side, so jobs and saves swap with it.
- **Saves:** the line's bytes as before, plus the other side's bytes for each fork ("forks"), and
  where the next one is looked for ("scan"). The planner itself is unchanged: `INT_PLANNER_VERSION`
  stays 1. 12 lines saved by the version before (3 seeds, 4 types, 25 km) were laid and passed
  their check. A save without "shape" is an endless line whatever its seed gives now.
- **Valley lines** end at their 4th or 5th station (`intEndStation`). **Lake lines** are laid whole
  at once (`start_loop()`) round a lake the world settings make (`bolLake`).
- **Drawing** moved from `railway.gd` to `line_view.gd`, one per route.
- Fixed on the way: after backing past a siding's points from the far side, they couldn't be
  picked until the train had gone a good way off (`TrainPath._end_at_points()`).

Checks: `fork_check` (new). `scene_check` counts the pieces in the views now.

Compromises:

- The ground levelled past a spur's end stays (agreed).
- A valley line in big mountains can be over 20 km for its 5 stations.
- Changing the shares in `GameSettings` changes what new journeys on a seed get, not saved ones.

## Done (bridges and level crossings, 17 Dec 2026)

22. Planner: `RailRoute._old_track_cost()` replaces the flat +60 near old track: still +60
   anywhere near it (so lines that never come close are unchanged), plus
   `FLT_CLASH_COST` (300 a sample) where the two beds would be too close for a wall
   (`FLT_WALL_STEEP`) at a shallow angle (under 40 deg) or by an old station yard, or
   `FLT_CROSS_COST` (20) when crossing at a good angle. Before this, some seeds ran right on
   top of earlier track for a km (a full 280 m loop: rolling seed 5, jagged seed 5 and 2).
23. Crossings: `_find_crossings()` (segment intersection as each node is added) makes a
   `RailCrossing`; `_plan_crossing()` picks level / over / under from the bed laid so far
   and plans the newer bed's heights node by node into and across it (grade limit,
   `FLT_CROSS_BEND` 0.012 a node), held for `intHold` nodes either side. Level: onto the
   older track's plane (`fltPlaneGrade`), only at 40 deg or more. Bridge: at least
   `RailCrossing.FLT_CLEARANCE` (7 m) bed to bed, as a floor (or ceiling) the natural bed
   only gets pushed by. If another crossing's plan is still running it chains on from its
   end; if the bed came in elsewhere than planned it plans again (`fltProfileBase`).
   `_finish_crossing()` (30 nodes past) records what it became and measures the bridge
   along the upper track (`_span_end()`, ground under centre, +-2 m and the flat edges).
24. Ground: `shape_ground()` asks `other_stretch_query()` (nearest segment more than
   `INT_STRETCH_GAP` 40 nodes along from the nearest); with two stretches: upper shapes,
   lower shapes over that, then a wall holds the upper flat up and a wall keeps the lower
   flat clear (lower wins: that's the gap the bridge spans).
25. Drawing: `Crossing` (`game/crossing/crossing.gd`), streamed by the Railway like stations
   (`_stream_crossings()`); ModelOverride ids `bridge/deck`, `bridge/pier`, `bridge/abutment`,
   `crossing/diamond` (placeholders by `tools/build_crossing.gd`).

Checks: `route_check.gd` plans 500 m past `--km` so crossings near the end are finished;
skips bridge decks and level crossings in the ground check and checks them in
`_check_crossings()`. Sweep of 4 mountain types x seeds 1-12 at 30 km, compared with main
before: runs with no failing check 13 -> 21; "ground levelled" / "drawn ground clear of the
sleepers" fails 28 / 27 -> 1 / 1; station yards 7 -> 0. Alpine seed 5 and gorges seed 3:
every ground, crossing and station check passes.

## Done (bunched crossings, 28 Dec 2026)

26. The look-ahead (`_look()`) carries the bed height it is held to (`_held_bed()`, then
   `_hold_crossings()` at each old stretch it would cross). One it couldn't be level with, or
   clear of, so soon after the last costs `FLT_TIGHT_COST`, so the line steers round it.
27. `_plan_crossings()` plans the beds of all the crossings still to be laid together, not one at
   a time, and keeps the bed to that plan while another one follows (`_has_next_plan()`).
28. Running beside old track costs more the closer it is, up to `FLT_ON_TOP_COST` where the beds
   would overlap. Without this, steering round crossings could send a line in a tight valley back
   and forth along its old track.
29. Saved lines stay where they were: a save without `"old_way"` is laid with the old
   `_plan_crossing()` (`keep_old_way()`), and only what is planned after it gets the new one. So
   `INT_PLANNER_VERSION` is still 1. Don't change `_plan_crossing()`.

Checks: 4 mountain types x route seeds 1-12 at 30 km, on terrain seed 3 and on the route's own
(96 lines): bridges too low 9 -> 0, line beside old track with no room for a wall 2.5 -> 1.0 km.
None on jagged and gorges seeds 13-26 either (28 lines). Planning takes no longer.

## Compromises in bridges and level crossings

- **Bunched crossings:** handled since (see "bunched crossings" above); a line saved before that
  keeps the low bridges it had.
- **A step of ground over the sleepers** a little way off (the second finest terrain cells) at one
  spot on 4 of those 96 lines (2 before): jagged seed 1 has it now at 440 m, under a bridge 120 m up.
- **Still forced beside old track** on a few seeds (5 runs of 48: 20 to 260 m) where the
  valley leaves no other way; the wall between gets very steep there.
- **Very tall bridges:** where the lower line is already in a huge cutting (up to 190 m on
  jagged seeds) the bridge over it is a long, high viaduct. Tunnels (milestone 5) belong there.
- **The "goes somewhere" check** changed on two runs (alpine 5 now 7.7 km straight-line
  from the start in 30 km, under the 9 km it wants; jagged 6 now passes): the planner turns
  away from old track, so lines that used to cross themselves wander differently after.
- Level crossings are rare (6, against 66 bridges, in 48 runs of 30 km): most crossings are far apart in height.
- Boards only at level crossings (no diamond rails); the newer track's rails simply cross
  the older ones'.

## Compromises in milestone 2

- **Gaps between stations vary** from about 2 to 7 km: the planner waits for a good site and
  the alpine valleys are mostly in earthworks. Where it falls back to a poor site a platform
  can sit in a 25 to 40 m cutting or on an embankment (no viaduct or retaining walls yet).
- **Platforms can be gently curved** (radius 1 km or more at good sites, 300 m at worst):
  the platform and pieces follow the line, but the stop board is still where the loco front goes.
- **Long continues take a while:** the line is planned again from the start (about 6 km a
  second here, so 100 km is about 15 s) with the "Laying the line" card. Saving the route
  itself would make it instant if that gets annoying.
- **Self-crossing:** handled since (bridges and level crossings); the planner keeps out of
  old yards, and new stations are never put near earlier line.
- **Passengers** are only counts and a destination (milestone 4 brings jobs and the route
  map); they pop on and off rather than walk. No sounds yet (whistle on departure later).
- **Dead-end sidings** (milestone 3): a station is a platform beside the line between two
  distances on one side, so a siding station can use the same RailStation and Station once
  junctions exist.

## Compromises in the smoke and title screen

- **The line can cross itself** on some seeds: now bridged or crossed level (see
  "bridges and level crossings" above).
- **Some seeds still have very big earthworks** (alpine seed 12: a 200 m deep cutting; gorges
  seed 12: 35% of the line over 25 m). Tunnels and bridges are where these go.
- **Smoke and the floating origin:** puffs already in the air jump with the world when the
  terrain shifts its origin (every 8 km); they fade out within 8 s.
- **The chuff beat** follows the frame rate; it looks right at 30 fps and up.
- **The time of day** sets the Sun and Environment when the ride starts; there is no day
  passing during a ride, and no night (the sky shader in this copy of the addon has no stars).
- **The saved settings apply to the headless tools** that load `main.tscn` (`scene_check.gd`,
  `screenshot.gd`): a seed or type picked in the game carries over to them.

## Compromises in milestone 1

- **Big cuttings and embankments.** The valley floors rise and fall faster than a 3.5% line
  can, so on seed 1 about a third of the line is in a cutting or on an embankment over 12 m
  and about 14% over 25 m (deepest about 50 m, highest about 65 m; `route_check.gd` prints
  this). The ground is simply levelled there. Tunnels (milestone 5) and bridges or viaducts
  (not yet on the list) are where these should go; `RailRoute.cut_at()` says where.
- **The line stays above the snow line** on seed 1 (1120 to 1260 m over the first 30 km).
  It prefers to, and the low basins are too far down to reach within the grade. To get the
  occasional dip below, lower the snow-line cost in `RailRoute._look()` or let the planner
  aim for a low basin now and then.
- **The line only goes one way from a buffer stop.** No junctions or sidings yet; reversing
  works (F when stopped) but the line behind the start is a dead end.
- **No cant (banking) on curves**, and the train does not lean. Speed is not limited on
  curves; the curves are gentle enough at 80 km/h.
- **Placeholder train models** made of boxes and cylinders, now swappable for your own through
  ModelOverride (`train/engine`, `train/carriage`; see the README); no sound yet (smoke added
  since; the lamp glows). The `CabView` marker isn't used yet.
- **Ground detail under the track:** see "Ground beside the track" above (fixed 17 Dec).
  Ground cells built before the line reached them (more than 9 km away, coarse) are not
  levelled; they are swapped for fresh, levelled cells as you get closer.
- **Line nodes are 10 m apart** and stored as 32-bit floats: fine for a few hundred km from
  the start; the whole line is kept in memory (about 1 MB per 100 km).

## Done (HUD tidy-up for more view, 22 Dec 2026)

- **Layout (Jyve's mock-up):** `TrainDials` draws the speed dial over the throttle and the slope
  dial over the reverser (after them in the tree; it ignores the mouse). The height / snow line
  read-out over the slope dial went; the pause screen's scoreboard has both. `PointsControl` is
  smaller, just above the reverser (`CabPopupRack.ctlBelow`), from 400 m before the points (was 600).
- **Card:** `JourneyPanel` is slim between stations (`_wants_slim()`); `_bolHelping` keeps it open.
- **Key hints:** `KeyHints`, one per key, gone once used; a new HUD key should use it too.
- **Read-out:** off to begin with, under a new settings name so older settings start off too.
- **Version:** Jyve sets `config/version` by hand. PRs leave it alone.

## Done (shorter terrain view, 22 Dec 2026)

- Detail (`GameSettings.ARR_DETAIL_VIEW_CELLS`) went from 3 / 5 / 7 to 3 / 4 / 6 big cells of
  4 km: Normal now builds ground out to about 16 km instead of 20, High 24 instead of 28. The
  owner asked, as the valley sides hide the rest.
- Checked by following sightlines over the ground from 12 m above the line, every 500 m of
  30 km on two seeds of each mountain type: the skyline changes in at most 1.5% of directions.
  From peaks it changes in 14 to 39%: the furthest ridges go, and the haze still hides the end
  of the ground (pictures from peaks, 600 m up and 3400 m up; midday and golden hour).
- It saves little: 331 cells instead of 359 at the start (seed 3), and the first build took about
  10 s either way (headless, 4 cores). The far cells are the big coarse ones; most of the work is
  in the fine cells near the train (`lod_distance`, `max_lod`).
- Low stays at 3: at 2 the skyline seen from the train changes again in up to 10% of
  directions.

## Done (seasons, part 1: colours, weather, daylight, 23 Dec 2026)

- **Owner's rules:** first season from the computer's date, one on at each new journey, no change
  along the line; daylight by the local clock. Owner is red-green colourblind: tell things apart by
  brightness as well as hue. Agreed part 2: frozen lakes in winter, seasonal cargo and village decorations.
- **Which season:** `GameSettings.start_season()` when a new journey starts (career or free),
  `continue_season()` for a saved one; `last_season` in settings.cfg. Only written for the player's
  own journey file. With `SaveGame.bolEnabled` false (tools) the season is left alone: winter.
- **The planner never sees it:** `snow_line` is unchanged; `season_lift` is added in the shader and
  `snow_line_at()`. So saved lines still load and the line is the same in any season.
- **Weather** is a box of quads wrapped round the camera in the vertex shader, so speed doesn't thin
  it and nothing moves from code. The box's x and z divide 4096 m (origin shifts).
- **Broadleaf trees** stand where `tree_moisture()` is just under the conifers' 0.46. The crown colour
  is the instance colour, not custom data (see the Compatibility renderer note above).
- **Day length:** `_day_pins()` stretches the clock over the one set of looks; a preset picked with
  real time on starts at the clock hour that looks like it.
- Time of day and real time are saved under new names, so everyone starts on the clock once.
- `title_shots.gd` crashed since the career (it held the old engine's smoke): fixed.
- Not checked: frame rate on a real graphics card, an actual web export (the Compatibility renderer
  was tried on the desktop build: weather and broadleaf trees draw, conifers still show that
  renderer's known stray colours in the software renderer here).

## Done (seasons, part 2: lakes, cargo, decorations, 23 Dec 2026)

- **Lakes** are drawn only (`snow_terrain.gdshader`): `ice_snow`, `ice_floes` and `open_water` in the
  ground tables of `Seasons`. Conifers no longer grow in ponds (`tree_moisture()`), in any season.
- **Parcels:** `SeasonProps.parcel_kind()` uses the same one random number as before, so names and
  jobs don't shift. A saved parcel keeps its kind and model into another season. Kinds are read after
  "A ", so they start with a consonant; each needs a value in `Career.DIC_CARGO_VALUE`.
- **Decorations** go up with the station or building they belong to and are not drawn past 700 m. On
  platforms they stand along the back (`Station.ARR_DECOR_ALONG`), moved off the lamps; garlands
  span two lamps 17 m apart (`SeasonProps.FLT_GARLAND`, tied to the lamp spacing in `Station.build()`).
- Choices made for the owner: which things, 45% of parcels, 55% of houses.
- Not checked: frame rate on a real graphics card, an actual web export.

## Done (tree colours in the Compatibility renderer, 23 Dec 2026)

- **NoisyTerrain updated** (its PRs 20 to 22), copied unchanged. Close conifers no longer show random
  bright colours in the Compatibility renderer, which web builds use: each tree now gets a white
  instance colour there. A Godot 4.8 bug; its cause is in NoisyTerrain's HANDOFF.
- **New with it:** `target_fps` on the NoiseTerrain node, 60 by default: fewer cells are built at once
  while frames come late, so detail can arrive later on a slow machine. 0 turns it off.
- `swap_style` (FADE, EASE) stays INSTANT: both need code in the ground shader that
  `snow_terrain.gdshader` doesn't have.
- Checks: all pass but `frame_time_check`, which fails here before and after. Railway frames over 8 ms,
  five 45 s runs each (about 6,500 frames a run): 0, 1, 7, 1, 0 before; 7, 0, 10, 3, 1 after. Too noisy
  to call. If it stutters, try `max_jobs`.
- `junction_check` needs about 5 minutes or more in real time; with `--fixed-fps` it fails, before and after.
- Not checked: a real graphics card, an actual web export.

## Done (trees sooner while land is built, 24 Dec 2026)

- **NoisyTerrain updated** (its PR 23), copied unchanged: a big bare cell gives way piece by piece and cells
  with trees are built first, so near trees no longer wait for everything inside a big cell.
- **`snow_terrain.gdshader` has to follow the addon's edge stitching.** `edge_drop` is now an `ivec4` (4 bits for
  every eighth of an edge), `UV.x` also says how far along the edge a point is, and `CUSTOM2` holds the moves for 5
  to 8 levels. When the addon's `terrain.gdshader` changes its `vertex()`, change ours too. We leave out the easing,
  so `swap_style` stays at INSTANT.
- Measured in our mountains, headless, 2 builders, one run each: 90% of the land up to 2 km ahead could show trees
  after 4.2 s (6.3 before) at the start, 4.3 s (6.5) after a jump to new land.
- Gaps: rendered in Compatibility over magenta with the skirts taken out, 6 views at each of 5 moments while loading:
  none. With the old shader code there were up to 708 pixels of them.
- Checks: all pass but `frame_time_check`, `journey_check` and `junction_check`, which depend on how busy the
  machine is and fail the same way before this change. The last two also passed with it on a quieter machine.
  Railway frames over 8 ms, three 30 s runs each: 8, 8, 4 before; 5, 15, 6 after.
- Not checked: a real graphics card, an actual web export.

## Done (code review fixes, 26 Dec 2026)

- **Smooth train:** `Train` still drives on physics ticks (60 a second), but draws the cars at
  `get_shown_distance()`, between the last two ticks, every frame. Cameras use `get_scene_point()` /
  `get_scene_forward()`, which follow it. Physics jitter fix is 0 in the project settings, as Godot
  advises for this. Before, at 144 frames a second the train jumped 30 cm, then stood still a frame or two.
- **Short lines:** `Journey._keep_near()` could send loads past the last station (to avoid a dead-end
  siding behind); it now picks the nearest open station back. `waiting_at()` knows the line's length
  before it is laid to its end, and `_mend_destinations()` repairs journeys already saved.
- **Sun shadows** reach 600 m, not 1500 m (`main.tscn`; 300 m since the next update, below). Pictures from the chase camera, at the start in
  midday sun and at 5.2 km in golden hour, look all but the same. About 16% less frame time on a software renderer.
- **ModelOverride** (its PR of the same day): what it found is remembered while the game runs. A model
  added while the game runs needs `ModelOverride.reload()`.
- **Saves:** `SaveGame.save_file()` writes `<file>.new`, reads it back, then renames it over the last one;
  `load_file()` falls back to the new one. The journey and the career both use them.
- **Cab levers:** `CabModelView` draws only for a few frames after something changes, unless your own
  model has an animation or particles.
- Not checked: a real graphics card, an actual web export.

## Done (long shadows of far trees, mixed woods, 26 Dec 2026)

Two more of the addon's options, asked for by Jyve. The addon itself is unchanged.

- **Long shadows:** `tree_cast_strength` is 0.85 in `main.tscn`. Past the sun's real shadows (300 m) trees lay a shadow
  away from the sun, up to five times their height, out to 1.5 km. It is worked out per ground point as cells are
  built (`UV2.x`, `UV2.y`), and `snow_terrain.gdshader` takes it off the sunlight as the addon's `terrain.gdshader` does.
- When the sun has moved 3 degrees the ground out to about 1.5 km is built again in the background, once nothing else
  waits: about 7 s here on 2 threads, every few minutes when time passes. Longest frame while it did: 8 ms (headless).
- **Mixed woods:** `Undergrowth` gives `tree_mix` young firs (24%, about 6 m) and bushes (16%, about 2.6 m) in the
  season's colours. They take tall trees' places, so there are as many trees as before but fewer tall ones. Bushes cast
  no sun shadow, real or painted. The title screen scatters the same mix.
- Ground building, headless, one run each, so rough: 37.5 ms a cell before, 38.7 with both at midday, 49.3 in golden hour
  (low sun, longer shadows). With the web's LIGHT profile 7.8 before, 8.0 in golden hour.
- The first start in each season makes the pictures of two more trees (3 s here with software rendering), then keeps them.
- Not checked: a real graphics card, an actual web export (the Compatibility renderer was, on the desktop build).

## Done (far trees: no dark rims, right light on the web, 29 Dec 2026)

Only the impostor fix of NoisyTerrain's PR 51 was taken over into `addons/noise_terrain`, not the rest of what is new there:

- **No dark rims on small, far trees.** `Image.generate_mipmaps()` averages sRGB values, which darkens every spot where leaves meet gaps.
  The baker's `_add_mipmaps()` draws the smaller copies with `impostor/impostor_mips.gdshader`, which averages light.
- **Right light on far trees in Compatibility (web).** Their normals were read as sRGB. `imp_light()` turns each reading into light
  (`shaders/colour.gdshaderinc`).
- The tree pictures are made once more at the next start.

Checked on Godot 4.8 with software rendering, Forward+ and Compatibility, against the real tree model. Not checked: a real graphics card,
a web export. When copying a newer NoisyTerrain over the addon, copy all of it: it has this fix, with
its own `colour.gdshaderinc`.

## Done (NoisyTerrain update: far trees, 26 Dec 2026)

`addons/noise_terrain` is NoisyTerrain main at f673272 (its PR 43), copied unchanged. Jyve picked four things from it:

- **Far trees lit from the right side.** The flat pictures of trees were lit without each tree's own turn, so there
  was a line where the models end.
- **Even thinning:** trees go one by one with distance, not in rings.
- **Tree pictures kept on disk** (`user://noise_terrain_cache`, one set for each season's tree). Here, with software
  rendering, 5.2 s to make them became 0.04 s from the second start on.
- **Shade under far trees,** painted on the ground where the sun's real shadows end. `snow_terrain.gdshader` reads it
  from `UV.y` and `UV2.y`, as the addon's `terrain.gdshader` does. `tree_shade_color` on the ground material is
  blue-grey, not the addon's brown, to suit snow. It hugs the trees; it is not a long shadow away from the sun.

With that, the sun's shadows reach 300 m, not 600 m. Same view, only the distance and the shade changed: a frame took 8% less
time over winter woods and 39% less in summer hills (software renderer, 5 frames each, so rough).

- `tree_variety` is 0 in `main.tscn`: the addon's default of 1 tints whole trees, the snow on them too.
- Left out: farm fields (we have `Farmland`), detailed ground (120 to 545 MB, mostly under snow), `kept_cells` (our
  ground depends on the line laid), and at first the long fake shadows and mixed trees (now on, section above).
- The edge stitching in the addon's `vertex()` did not change this time.
- Not checked: a real graphics card, an actual web export.

## Done (Continue at a lost valley spur, 26 Dec 2026)

- A journey saved at a spur's station whose saved line no longer fits (a planner change) was planned afresh until a
  fork with that number turned up: for ever when there was none, and leaving the ride froze too.
- `Railway._plan_first_stretch()` now looks `FLT_SPUR_SEARCH` (9 km) past where the saved fork was (its "at" in the
  save, so older saves work too), then starts at the ordinary station nearest to that. `Train` and `Journey` ask
  `Railway.get_start_station()`; the journey is saved there at once. The load aboard is kept.
- A fork that is still in the same place is always found again, and the train stands at its spur as before.

Checks: `fork_check -- --part=lost` (new part).

## Done (completing journeys at stations, 27 Dec 2026)

- **Only at a station:** the arrival scene's card (`StationPanel`) keeps the view on the platform until Continue
  this journey is pressed. The call itself ends (and saves) when everyone is aboard, so `Journey` is READY while the
  card still waits; `ArrivalScene.closed` says when it is over (`CafeBreak` waits for it).
- **Completing:** `ArrivalScene.journey_completed` -> `SnowTrainMain._complete_journey()` -> `Career.finish()`, then the
  upgrades over the platform. `Career.bolChoosing` is saved, so the title screen goes back to them if the game was
  closed there. Upgrades are nowhere else; the pause menu's page is the score only.
- **Scenes off:** the card comes up after the call only once the journey can be completed. Free rides are as before.
- **Driver's mate:** carries on after `fltMateWait` (10 s). It also never planned its departure after the first
  arrival scene (it only noticed calls the train wasn't held for), so it drove at the buffers of a siding first: fixed.

Checks: `career_check -- --part=station` and `--part=matestops` (new parts).

## Done (different passengers, 27 Dec 2026)

`PassengerLook` (`game/jobs/passenger_look.gd`): the ids `station/passenger` and `station/passenger_1`
to `_8`, mixed from the ones with a model of the owner's; heights from the Journey node's `fltShortest`
and `fltTallest`. The look is in each passenger's dictionary (`model`, `pick`, `tall`), dealt from
random numbers of its own, so the same seed still has the same people going to the same places.
Older saves get looks as they load. Getting on also keeps a model map's turn and offset now
(it used to keep only the scale). Check: `passenger_check` (new).

## Done (arrival scenes part 1: cameras and movement, 28 Dec 2026)

The first of three parts: next come little scenes between people (part 2) and regulars whose stories go on from
station to station (part 3). All of it is wordless (the owner's choice): movement and small icons.

- **Views:** `ArrivalCameras` has six views of the place and close shots. Close shots are asked for with
  `film(what, who, where, how much it matters, seconds)`; it picks a spot on the platform with nobody in between, or
  leaves it out. Part 2 only has to queue actions on `Walker`s and call `film()`.
- **Inside the train:** the carriage is hidden and a wall with a window (`train/window_seat`) stands in, because most
  models are solid inside. A `SeatView` marker in a carriage model is used instead when there is one.
- **Walking:** `PlatformCrowd` works in metres along and out from the track. A walker picks a lane with nobody standing
  in it, then ten times a second the best of 23 ways to go (it looks 2 s ahead). Someone who gets nowhere squeezes
  past after 1 s and goes straight through after 4 s, so a scene can't hang.
- **Doors:** `PlatformDoor`: off before on, a queue beside it. Without a VanDoor marker the van is 2.8 m beside the
  last door now, so the porter keeps out of the queue.
- `C` was "skip" on a free ride; it is the next view now, on every ride. `fltLongest` is 80 (was 40): queueing takes
  longer when many get on. A usual stop takes about as long as before.

Compromises: doors are open during the whole scene and the station house's door doesn't open (people walk through it);
in a very big crowd someone may push through once; people still slide along without legs until there are models with
a "walk" animation.

Checks: `arrival_check` (new parts: every view, a crowd, nobody through anyone).

## Done (arrival scenes part 2: little scenes, 28 Dec 2026)

- **`LittleScenes`:** `pick()` chooses up to three for a stop (two in a big crowd) from what the Journey's steps allow,
  not the last four shown. Scenes about a passenger or parcel hook into ArrivalScene's casting with `role_of()`; the
  others are bystanders, put up last, where there is room. Nothing is saved.
- **Staying:** a Walker with `bolStays` outlives the scene: `_finish()` keeps those in a node "Stayed" on the station,
  taken away once the train is 250 m off or the next scene starts. The rest go with the scene as before.
- **Making way:** someone held up for a second has people who just stand there step aside (`ask_to_make_way()`).
- **Animations:** `PersonMoves` finds them by name in any model. People waiting on a platform now play `idle` too.
- **Part 3 (regulars):** give a passenger's dictionary something to remember and a role for it in `pick()`.

Compromises: a latecomer who was standing on the platform is gone from there when the scene starts; now and then on a
crowded platform someone still has to push through (once in about 70 scenes in the checks, up to twice with 23 people).

Checks: `little_scenes_check` (new), `arrival_check`.

## Done (arrival scenes part 3: the regulars, 29 Dec 2026)

- **`Regulars`** (one on the Journey) knows how far each story is. `begin_call()` picks at most one chapter for a stop: two
  stories at a time are open, the one that waited longest goes first, one with something aboard waits until it gets there.
  Loads are ordinary passengers and parcels with "story" and "at" in their dictionary, so everything else (seats, room,
  points, the route map, saving) treats them as usual. `step_taken()` and `finished()` move a story on.
- **Lost loads:** after a new journey a story whose load went with the old one steps back to sending it off.
- **`RegularScenes`** acts them out; ArrivalScene asks it wherever a load has a "story". A platform scene keeps the
  whistle waiting until its end.
- **`ArrivalScene.meet()`** is the one place two people meet: hug, reunion, child, gift or handshake.
- **Cameras:** `FLT_STORY` shots go before the others and are tried again; at night a soft light goes with the close shots.

Checks: `regulars_check` (new), `little_scenes_check`, `arrival_check`.

## Done (About screen, 29 Dec 2026)

- About on the title screen (not the pause menu): `AboutMenu` shows `credits.txt`, then the licence, copyright and
  licence texts `Engine` supplies for itself. Anything brought in from someone else gets its lines in `credits.txt`.
- `.txt` files are left out of exports, so `addons/credits_export` adds it (as ModelOverride does its `.cfg`).

Checks: `title_check` (new part), `title_shots -- --about`.

## Done (lit carriages, Return to driving, Replay, bridge fixes, 29 Dec 2026)

- **`CarriageWindows`** (made by `TrainCar` for meshes named "Windows...", the buildings' rule): an additive
  `material_overlay`, so it works over your own model's material, and one shadowless `OmniLight3D` a carriage. The people
  are cut-outs in the shader, each at a real place in the carriage, so they shift behind the frames as the view moves. Not
  decals: the Compatibility renderer (web) doesn't draw those. `Journey.changed` tells the train how many are aboard.
- **Return to driving** (`GameSettings.bolReturnToDriving`, off to begin with): the station view stays until the player
  continues, with the mate and on free rides too; ticked it goes back by itself (`fltReturnWait`, `fltReturnWaitComplete`).
  This replaces the mate's own 10 seconds and the free ride's click to skip.
- **Replay** (`SceneReplay`): it records, it doesn't act anything out again. Every `ArrivalScene.film()` that matters
  `FLT_STORY` or more is written down (20 times a second: places, animation names, what's carried, bubbles) for the seconds
  given there, or until everyone in it has gone off; at a stop without a story the best of the rest from `FLT_SOON` up.
  Playing hides and pauses the cast and moves script-less copies. So a new scene needs nothing but `film()` at its first beat,
  with seconds that cover it, or `film()` again for a later beat. Only the cast node's children are recorded.
- **Track on every bridge drawn:** `LineView._get_crossing_chunks()`. Before, only the track 3 km ahead and 1.5 km behind
  along the line was there, but the bridge itself shows from either line through it.
- **Flicker:** faces at the same height in the placeholders (bridge seat, face, deck end and ground; window seat panel and
  sill). Keep faces that show at least 1 cm apart close up, 5 cm on bridges.
- **Route map button** gone (the HUD button hides the map too); M still works.

Checks: `crossing_check` (new), `train_model_check`, `arrival_check`, `regulars_check` (Replay), `career_check -- --part=station` and `--part=matestops`.

## Done (slow stories, 29 Dec 2026)

- **`SlowStories`** is only tables: fifteen stories, 91 chapters, each a cast, things and a list of beats. **`StoryPlayer`** finds
  room on the platform (or a bench), puts everyone there and does the beats in order; its bubbles come one at a time, each
  once the camera is on whoever has it, and people who greet each other have theirs only when it isn't on. A new story needs a table and models, no code.
- **Pacing** (`Regulars.begin_call()`): one story moves on at a stop, none at 15% (`FLT_QUIET`) or where a story's load arrives.
  Three ordinary stories are open at a time and two more that wait for a season or an hour, so those hold up nobody. In
  the check's long career (the seasons and hours going round) everything is over after about 200 stops, the romance runs from
  stop 12 to 68 and the puppy from 21 to 115.
- **Cameras:** `stay_with()` keeps one view for a whole small scene, `face_of()` looks lower for children and dogs, and what
  stands right where the camera looks (a chess table) no longer counts as in the way.
- **Replay** has the whole scene: `story_over()` ends the recording with the last beat.
- The kite is stuck on a signpost, not the station house roof: up there no platform camera sees it.
- "Dawn", "dusk" and "night" follow the hour the game shows (the clock), so someone who always plays at noon doesn't get those.

Checks: `regulars_check` (with `--story=` for each of the fifteen), `little_scenes_check`, `arrival_check`.

## Done (train lights, calmer arrivals, 29 Dec 2026)

- **`TrainLights`**: one `SpotLight3D` (24 bright, 110 m, no shadows) and one short red one, a lamp of each kind at
  either end, of which one is on; swapped by `Train.get_direction()`. The beam aims at the rails 32 m ahead. On your own
  models without markers a line along the middle of the car finds its front or back (`find_place()`). The embers' light
  is what tints the smoke, whose puffs are lit.
- **Opening of a stop** (`ArrivalScene._go_on_opening()`): the guard's view (6 s), the platform as the doors open (8 s), and with
  the next cut everyone else (`_others_come()`), so nobody pops up in a view. Waiting people are hidden until then;
  those who only get on, and whoever meets someone, walk out of the station house, on the right of its door.
- **Views twice as long** (owner's wish): 6 to 13 s, 20 once everyone's aboard. **Nothing cuts a view short of 6 s any more**, not
  even a story: a `StoryPlayer` bubble that needs another view waits for it (`may_look()`), so do the latecomer and the last
  whistle; hugs and goodbyes wait a moment for the camera (`when_on()`). People walk and act at the same pace as before. A
  stop takes 35 to 60 s; `fltLongest` is 160 of the scene's seconds (was 80).
- **Replay** has the same least time between its cuts, and records up to 100 s (was 45).
- **Card:** Continue this journey alone on its row; Replay and "Return to engine" (was "Return to driving") below it.

Checks: `arrival_check` (the opening, how long views stay), `train_model_check` (lamps), `regulars_check`, `little_scenes_check`.

## Done (waiting people from the start, 29 Dec 2026)

- **Whoever is waiting to get on stands on the platform from the first view** (owner's wish, instead of the empty platform
  above): `_start()` takes them over as walkers (`_arrGettingOn`), and they set off for the doors in `_open_doors()`, or in
  `_others_come()` when they have something to do first. Someone late is the exception: not there until they run up.
  Only those who come to meet someone walk out of the station house.
- The guard's view allows someone partly in front of him rather than not beginning with him (`_show_guard()`).
- The card no longer mentions the C key ("C: another view"); the key still works.

Checks: `arrival_check`, `regulars_check`, `little_scenes_check`, `career_check -- --part=station`.

## Done (starting sooner, 29 Dec 2026)

- **The loading screen no longer waits for nearly all of the ground.** It wanted full detail within 1.5 km all round and
  4 km ahead, while the finest cells by the train were built last. Now `fltReadyRadius` is 300 m, and the 4 km ahead
  (`fltReadyAhead`) may be one level coarser than it will be (`intReadyCoarser`). The rest fills in once the ride has started.
- **Changes in the NoiseTerrain addon itself** (not in NoisyTerrain yet: an addon update must keep them):
  - `first_distance` (300 in `main.tscn`, the same as `fltReadyRadius`): the finest cells that near come first. It goes by
    the whole square of four, as none of them shows before all are built.
  - `hurry`: every processor but one builds, without pacing. `LoadingScreen` turns it on, and off in `hide_now()`. Anything
    else that covers the view and hides it itself should do the same.
  - `is_ready_around()` takes `coarser`, and `count_unready_around()` says how many cells it still waits for. The
    percentage on the loading screen counts those only.
- Measured (4 cores, headless, new Alpine ride): seed 3 loads in 11.1 s (was 20.0), seed 8 in 10.3 s (was 23.0).
  Shots at that moment and with everything built look the same ahead and near the train; behind, trees were missing
  on a far hillside. Not tried: a real graphics card, the web build.

## Done (new title screen, 29 Dec 2026)

Owner's wish: quicker to continue, easier to start a new game with options, after NoisyRacer's title.

- `game/start.tscn` (`TitleStart`) is the main scene now. With a journey saved the title **is** the main scene
  (`SnowTrainMain.bolTitle`): the train is held (`Train.bolHeld`), the HUD hidden, `TitleMenu` on a layer over the
  loading screen, and `TitleCamera` takes over when `LoadingScreen.finished` comes. Continue only lets go
  (`_leave_title()`); pressed early, the loading screen stays for the rest. `TitleMenu` swallows every key, so
  nothing reaches the ride behind it. Another detail in the options loads the ride again on Continue.
- `game/title.tscn` is for new journeys (`NewJourneyMenu`) and for when nothing is saved. Its choices are only
  saved on All aboard; Back goes to `TitleStart.go()`. A season picked (`GameSettings.intSeasonPick`) reloads the scene.
- Two saves (owner's decision): `SaveGame.path()`, picked by `GameSettings.bolFreeRide`, which now means the
  ride in hand. `Journey` keeps to the one it began with. The regulars' stories are kept apart too. An old free
  ride is moved once (`SaveGame.part_free_ride()`).
- The pause menu has no seed or mountains any more. After a completed journey the upgrades can be left for later.
- Compromise: leaving the title for New journey drops the ride being loaded, so Back loads it again.

Checks: `title_ride_check`, `title_check`, `career_check`, `journey_check`.

## Done (NoiseTunes music, 31 Dec 2026)

- The glider's music is gone; `RideMusic` now tells NoiseTunes (`addons/noise_tunes`, an unchanged copy) what to play. How it behaves: README, Music.
- The player is at the tree's root and stays there, so nothing is carried between scenes any more.
- The Music bus has no effects of its own now: NoiseTunes brings its low-pass and reverb. Loudness set to about that of the old music.
- `ArrivalScene.whistle_blown` drives the change at a station. Back to the ride music: when the player returns to the train, or at the guard's last
  whistle where Return to engine is ticked.
- `TuneMaker` is there for the web: without it a change took 1.4 to 1.8 s with threads and 3 to 8 s without, against 1.75 s of whistle. With it, 0.7 s in
  both. Without threads the next tune needs about 10 to 20 s of ride, or 20 to 50 s at a station, to be ready (60 and 30 frames a second); leave sooner and
  the change takes the longer time.
- Measured in small web builds with only the music in them. Not checked: the whole game in a browser, and how the whistle and levels sound.

## Done (web build standing still while it loads, 29 Dec 2026)

The owner's web build (Firefox, GTX 980, Direct3D 11) stood still for about 80 s behind the title menu.

- Cause: shaders. Browsers keep none between visits, and Godot 4.8's Compatibility renderer first prepares each
  scene shader in four versions with its default specialization: every kind of light, area lights included. Nothing
  is drawn with those (here `DISABLE_LIGHTMAP` and `DISABLE_LIGHT_AREA` are always set), but the Direct3D compiler
  takes 1.5 to 4 s for each lit one. Leaving only area lights out already took them from 52 s to 8 s.
- `WebShaders` has the page put an empty shader in their place. Measured by feeding the web build's own shaders to
  ANGLE's Direct3D 11 back end with Microsoft's d3dcompiler_47 (under Wine): all of them 64 s before, 15 s now, of
  which 3.4 s are two that Godot prepares before any script runs.
- `GradualView`: behind the loading screen, one new look a frame, so buttons get their turn. The longest standstill
  after the menu is up is about 2 s (the ground, whose shader takes 0.5 to 1.2 s for each version).
- The console says which shaders took over 0.25 s, and the total when loading is done.
- Tested as a real web export in Chromium with a software renderer: no draw used an emptied shader, Continue and New
  journey work while it loads.
- The owner's first log after it (30 Dec): loaded in 56.7 s instead of 102.7 s. Of 36.9 s of shaders, 24.4 s were
  the two that move the smoke's `GPUParticles3D` (under 1 s each in the test above). `EngineSmoke` now uses a
  `CPUParticles3D` in web builds; the desktop smoke is as it was. **Avoid new `GPUParticles3D` in the game** for that reason.
- Never give a moving `CPUParticles3D` a sorted `draw_order` (Godot 4.8): on each move it mixes up the puffs' places and colours,
  so they flicker. The web smoke did until it went back to the plain order.
- At night `GradualView` also shines a faint lamp ahead: ground and trees lit by a lamp but not the headlamp's beam have
  shaders of their own, which used to come a minute into the ride.
- After a Godot update, or with a LightmapGI or AreaLight3D in the game: read the top of `web_shaders.gd`.

Also: less than 1 m too far past a platform is a good stop (`RailStation.overhang()`); "Peeep!" and the bubbles
over people are drawn after the glow of lit windows; "♪" is gone (no font for it in a browser).

## Done (conductors of special days, 31 Dec 2026)

- `SpecialGuards.today()` is asked at each stop, so one comes or goes at midnight. Owner's decisions: the real date,
  not the journey's season; nine of them, no birthday (that date isn't to be collected).
- Where two fall together the single day wins: on 1 April 2029, Easter Sunday, it is the dog, with the rabbit on the
  days round it.
- Options > Conductor (`SpecialGuards.strTry`) isn't saved, so nobody is left with a pirate for good.
- `GuardExtras` draws the fireworks and hearts as `Sprite3D` pictures like the icons, not particles (see above). The
  fireworks burst in the part of the sky the camera sees, and go on until the train is 250 m away.
- They whistle with the left arm down, unlike the guard: it hid their faces from the first view.

Checks: `special_guards_check`, `arrival_check`.

## Notes

- `moisture()` is kept at 0.45 or more on purpose: NoiseTerrain skips tree squares where it
  is under 0.43 when a world has no `tree_moisture()` of its own; the clumps here come from it.
- Conifers use the same models everywhere (snow-laden in winter), also below the snow line.
- The [ / ] snow line keys only move the ground colour; trees keep to `tree_line`.
- Tested here with Godot 4.8-stable on a software renderer (lavapipe), so frame rates in
  the shots mean nothing; the first full build takes about 2.5 minutes there.
- `SnowMountainSettings.valley_side(x, z)` (0 on a valley line, 1 up the mountain) is used
  by the route planner to keep to the valleys.
- Screenshots here take 3 to 4 minutes each (software renderer); the 2 fps in them is that.

## Next (milestones, see project notes)

2. Stations: done (above).
3. Junctions and dead-end sidings, more cameras: done (above), with tunnels.
4. Passenger jobs, arrival scene, route map, lag fix, station loops: done (above).
5. Cozy polish: cleaner HUD, scoreboard, music, door markers, thaws: done (above).
   Refuelling was dropped. Still open: train sounds, lights, real models.
6. Farmland and buildings: done (above).
7. Valley forks, valley lines, lake lines: done (above).
8. Career (22 Dec 2026): journeys, points, tickets, upgrades, driver's mate, coffee: done. See
   `game/career/` and the README. Owner's rules: resets are offered, never forced; upgrades are
   tiny and the page never says how much; no stations locked, the parcels lead the way.
   Compromises: loads aboard are dropped when a journey is finished; the mate never takes a valley
   spur or picks a valley at a fork (straight on), and stays out of passing loops; prices are a
   first guess (about 7 tickets for 40 minutes with the whole train). Headless tools that want the
   whole train set `Career.bolEnabled = false`.
