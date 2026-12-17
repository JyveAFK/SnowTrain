# SnowTrain: handoff notes (16 Dec 2026, milestone 1: a train on a line)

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
  editor; scripts point at them and never create or change the Environment.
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
   `TrainDrive` does the sums (also used by `tools/route_check.gd`).
7. Chase camera: `ChaseCamera`, behind the last car; C swaps with the fly camera. The terrain
   follows whichever camera is current (`target` left empty).

Checks: `tools/check_scripts.gd`, `tools/route_check.gd` (30 km: grade, radius, levelling,
trees, drive), `tools/scene_check.gd` (main scene headless for a minute).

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
  works (R when stopped) but the line behind the start is a dead end.
- **No cant (banking) on curves**, and the train does not lean. Speed is not limited on
  curves; the curves are gentle enough at 80 km/h.
- **Placeholder train models** made of boxes and cylinders; no steam, sound or lights yet.
- **Ground detail under the track:** the finest terrain cells have a vertex every 2.7 m, so
  the edge of the bed is a little ragged where the ground is cut; the ballast covers most of it.
  Ground cells built before the line reached them (more than 9 km away, coarse) are not
  levelled; they are swapped for fresh, levelled cells as you get closer.
- **Line nodes are 10 m apart** and stored as 32-bit floats: fine for a few hundred km from
  the start; the whole line is kept in memory (about 1 MB per 100 km).

## Notes

- `moisture()` is kept at 0.45 or more on purpose: NoiseTerrain skips tree squares where it
  is under 0.43, and the clumps come from `tree_moisture()`.
- Trees use one model everywhere (snow-laden), also below the snow line.
- The [ / ] snow line keys only move the ground colour; trees keep to `tree_line`.
- Tested here with Godot 4.8-stable on a software renderer (lavapipe), so frame rates in
  the shots mean nothing; the first full build takes about 2.5 minutes there.
- `SnowMountainSettings.valley_side(x, z)` (0 on a valley line, 1 up the mountain) is used
  by the route planner to keep to the valleys.
- Screenshots here take 3 to 4 minutes each (software renderer); the 2 fps in them is that.

## Next (milestones, see project notes)

2. Stations (platforms beside the line where it is level and straight; the planner could be
   asked for a level straight every few km).
3. Junctions and dead-end sidings, more cameras.
4. Passenger jobs and the route map.
5. Tunnels (TerrainTunnel), in place of the deepest cuttings.
6. Cozy polish (steam, sounds, lights, real models).
