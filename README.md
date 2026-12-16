# SnowTrain

A cozy train game in endless snowy mountains (Godot 4.8, GDScript and shaders).
Milestone 1: drive a little train along an endless line that winds through the valleys.

Open the project and run it (`game/main.tscn`). The line is planned while the world loads,
then you are behind the train.

**Driving:** W / Up raises the lever (more power), S / Down lowers it (less power, then the
brakes once past coast), X sets it to coast, Space holds the brakes on gently, R changes
direction when stopped. The train has weight: it takes a while to get going, slows on climbs,
runs on downhill and keeps to about 80 km/h on its own. It never derails.

**Camera:** right mouse held to swing round the train (it drifts back behind when you let
go; V keeps your view), mouse wheel closer / further. C swaps to the fly camera (right mouse
or Tab to look, WASD to fly, Q / E down / up, Shift fast, wheel for fly speed) and back.
**[** and **]** move the drawn snow line down / up 25 m.

![Behind the train](docs/train_chase.jpg)
![From the side](docs/train_side.jpg)
![Coming round a curve](docs/train_front.jpg)
![The line winding along a valley](docs/train_above.jpg)
![Ballast, sleepers and rails](docs/track_close.jpg)

From the first build (the world on its own):

![Valley floor above the snow line](docs/valley.jpg)
![Below the snow line: patchy grass, tree clumps, a frozen pond](docs/below_up.jpg)
![From above](docs/overview.jpg)

## The main scene (`game/main.tscn`)

Every node is its own node in the scene, to adjust in the editor:

| Node | What it is |
| --- | --- |
| `WorldEnvironment` | Sky, fog, tonemap, glow. Its Environment is saved in the scene. The sky colours are on Environment > Sky > Sky Material. |
| `Sun` | The DirectionalLight3D. Turn it to change the time of day. |
| `NoiseTerrain` | The streamed ground and trees (the NoiseTerrain addon). `settings` is `game/mountains.tres`, `terrain_material` uses `shaders/snow_terrain.gdshader`, `tree_mesh` is the snowy conifer, water is off. |
| `NoiseTerrainSky` | Cloud height (4200 m, above the peaks), coverage and cloud shadows. Points at the WorldEnvironment; never creates or changes the Environment. |
| `Railway` | The line (`game/railway.gd`): plans it, has the ground levelled under it, lays the track. Route settings (seed, steepest grade, tightest curve, how far ahead to plan) and the ballast, sleeper and rail materials are on it. |
| `Train` | The train (`game/train.gd`): driving settings (top speed, weight, pull, power, brakes, where it starts). Its children are the cars, loco first: `Loco` (`game/loco.tscn`) and `Carriage1` to `3` (`game/carriage.tscn`). Add or remove carriages here. |
| `ChaseCamera` | The Camera3D you start with (`game/chase_camera.gd`): distance, height, how tightly it follows. |
| `FlyCamera` | The free camera (`game/fly_camera.gd`), for looking round; C swaps to it. |
| `HUD/Info` | Read-out, controls and the snow line keys (`game/hud.gd`). |

The NoiseTerrain's `target` is left empty, so the ground follows whichever camera is in use.

## The world (`game/mountains.tres`, a `SnowMountainSettings`)

NoiseTerrain scaled up into long winding valleys between big mountains. Height = valley
floor + mountains, where the mountain part is zero along the valley lines and grows up the
sides. Settings (all in the inspector):

- **Valley floors**: average height (1150 m), how far they rise and fall (380 m), bumps.
- **Valleys**: spacing (9 km), floor width, how gently the sides rise, how much they wind.
- **Mountains**: height above the floor (1400 m), peak size, ridged or rounded.
- **Frozen ponds**: flat hollows on the valley floors, drawn as ice.
- **Snow and trees**: powder / packed snow regions, tree clump size and cover.
- **Climate** (from NoiseTerrainSettings): `snow_line` (1000 m) and `tree_line` (1350 m,
  where trees stop). The Biome, Detail and Lakes groups are not used by this world.

With these values about 80% of the valley floors are above the snow line and about 4% are
more than 150 m below it (`tools/height_check.gd`).

## The snow look (`shaders/snow_terrain.gdshader`)

Ported from DownhillTerrain's snowy terrain: fresh powder and bluer wind-packed snow, shaded
snow under the trees, rock on steep faces with snow caught on the ledges, glassy ice with
frost streaks, a little glitter close up. Below the snow line: patchy dry and green grass
with stones, snow lying in patches that thin out further down, darker floor under trees.
The line itself is ragged (drifts reach down, grass pokes up). All colours and the line's
softness are shader parameters on the NoiseTerrain's `terrain_material`.

## The railway

**The line** (`game/rail_route.gd`, a `RailRoute`) is planned 9 km ahead of the train, 50 m
at a time, from the ground height alone, so the same seed always gives the same line. Each
step looks 900 m ahead along 125 chains of gentle curves and picks the one needing the least
cutting and embankment within the steepest grade (3.5%), keeping off steep hillsides, close to
valley floors, above the snow line where it can, away from track it has already laid, and
roughly along a slowly wandering heading so it goes somewhere. Curves ease in and out and are
never tighter than 280 m. The track height follows the smoothed ground with gentle changes of
grade. It starts at a buffer stop on the flattest spot near `vc2Start`.

![The first 30 km of line (tools/route_map.gd): red where the cutting or embankment is over 12 m](docs/route_map.jpg)

**The ground** under the track is levelled as it is built: `SnowMountainSettings.height()`
asks the route, which makes a flat bed about 8 m wide, then slopes back to the natural ground
(wider slopes for deeper cuttings and higher embankments). No trees grow within 10 m and
frozen ponds are dry under the track. The first 9 km is planned before any ground is built;
after that the line stays further ahead than the ground is drawn in detail.

**The track** (`game/track_mesh.gd`) is ballast (snowy grey), wooden sleepers every 0.65 m
and two flat-bottom rails at standard gauge, swept along the line in 200 m chunks from 1.5 km
behind the train to 3 km ahead. Chunks follow the terrain's floating origin.

**The train** (`game/train.gd`, sums in `game/train_drive.gd`) is placed by distance along
the line: each car sits on its two bogie points, so it turns and tilts with the track, and the
wheels turn. The loco and carriage are simple shapes made by `tools/build_train.gd`, to swap
for real models later (keep the `TrainCar` script on the root).

## Tools

Run from the project folder (`godot --headless --path . -s tools/<name>.gd`):

- `check_scripts.gd`: loads every script and shader, prints any that fail, exits 1 if any did.
- `route_check.gd`: plans 30 km of line and checks grade and curve limits, that the ground is
  levelled under it and free of trees, that it goes somewhere, and drives a train along it
  (top speed, climbing, braking). Prints cutting and embankment sizes. `-- --km=30 --seed=1
  --verbose --every=500` for a profile along the line.
- `scene_check.gd`: runs the main scene headless with full power for a minute: line planned
  before the ground, train placed and moving, track laid, planning keeps ahead, loco on the rails.
- `route_map.gd`: draws the planned line over a shaded map (`-- --km=30 --out=/tmp/map.png`);
  red where the cutting or embankment is over 12 m.
- `build_train.gd`: rebuilds `game/loco.tscn` and `game/carriage.tscn` (overwrites edits).
- `height_check.gd`: how the valley floors sit against the snow line, steepness, tree and
  ice cover, and spots to start the camera (`-- --size=20000 --step=100`).
- `build_tree.gd`: rebuilds `game/snowy_tree.tres` from `game/snowy_tree.gd`.
- `screenshot.gd` (needs a display, not headless): test shots to `user://shots`;
  `-- --view=name:x:y:z:pitch:yaw` for your own (negative y = metres above the ground),
  `--quick` for less detail, `--train` for the train shots above, `--shot=name:metres:view`
  for your own (view: chase, side, front, above, rails).

## Credits

`addons/noise_terrain` is JyveAFK/NoisyTerrain's addon, copied unchanged.
