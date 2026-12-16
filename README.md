# SnowTrain

A cozy train game in endless snowy mountains (Godot 4.8, GDScript and shaders).
This first build is the world only: fly round the mountains and judge the snow line.

Open the project and run it (`game/main.tscn`). Right mouse held (or Tab) to look, WASD to
fly, Q / E down / up, Shift to go fast, mouse wheel to change fly speed. **[** and **]**
move the drawn snow line down / up 25 m so you can see where it looks best; the HUD shows
it and the ground height under you.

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
| `FlyCamera` | The Camera3D (`game/fly_camera.gd`). Move it in the editor to set where you start (now a valley floor at 0, 0). |
| `HUD/Info` | Read-out and the snow line keys (`game/hud.gd`). |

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

## Tools

Run from the project folder (`godot --headless --path . -s tools/<name>.gd`):

- `check_scripts.gd`: loads every script and shader, prints any that fail, exits 1 if any did.
- `height_check.gd`: how the valley floors sit against the snow line, steepness, tree and
  ice cover, and spots to start the camera (`-- --size=20000 --step=100`).
- `build_tree.gd`: rebuilds `game/snowy_tree.tres` from `game/snowy_tree.gd`.
- `screenshot.gd` (needs a display, not headless): test shots to `user://shots`;
  `-- --view=name:x:y:z:pitch:yaw` for your own (negative y = metres above the ground),
  `--quick` for less detail.

## Credits

`addons/noise_terrain` is JyveAFK/NoisyTerrain's addon, copied unchanged.
