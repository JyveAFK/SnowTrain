# SnowTrain: handoff notes (16 Dec 2026, first build)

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

## Notes

- `moisture()` is kept at 0.45 or more on purpose: NoiseTerrain skips tree squares where it
  is under 0.43, and the clumps come from `tree_moisture()`.
- Trees use one model everywhere (snow-laden), also below the snow line.
- The [ / ] snow line keys only move the ground colour; trees keep to `tree_line`.
- Tested here with Godot 4.8-stable on a software renderer (lavapipe), so frame rates in
  the shots mean nothing; the first full build takes about 2.5 minutes there.
- `SnowMountainSettings.valley_side(x, z)` (0 on a valley line, 1 up the mountain) and
  `floor_height(x, z)` are there for laying the railway along valley floors next.

## Next (rest of the build list, see project notes)

The track along the valleys, the train and its controls, stations and sidings, junctions and
the route map, tunnels (TerrainTunnel), and the chase camera.
