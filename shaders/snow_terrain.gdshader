shader_type spatial;
// SnowTrain ground: the DownhillTerrain snowy look above the snow line, and rocky, patchy
// grass below it, with a ragged line between (drifts reach down the gullies, grass pokes up
// on the ridges). Goes on NoiseTerrain.terrain_material with a SnowMountainSettings world.
//
// Per-vertex values from NoiseTerrain / SnowMountainSettings:
// COLOR.r = moisture (wind-packed to fresh powder), COLOR.g = forest cover,
// COLOR.b = ice (frozen ponds).
// Rock shows on steep faces (by slope), with snow caught on its flatter ledges. Under trees
// the snow is shaded and littered (the grass goes to dark forest floor). Ice is glassy
// blue-grey with frost streaks. Cloud shadows and the edge stitching work as in the
// NoiseTerrain terrain shader.
//
// snow_line is set from the settings' snow_line when the terrain starts; the game's HUD can
// move it live ([ and ]) to judge where it looks best. In thaws the line lifts by up to
// thaw_height (SnowMountainSettings.apply_thaw() sets the thaw_* uniforms; thaw_amount()
// here mirrors SnowMountainSettings.thaw(), so the game knows where the snow line is).
//
// Beside the railway, COLOR.r (moisture) drops below 0.43 (SnowMountainSettings.moisture()):
// that band is drawn as trodden, grey snow (dirt and gravel below the snow line).
//
// Over tunnel portals the ground is cut away (tunnel_cutout.gdshaderinc, from TerrainTunnel).
//
// The snow and grass patterns are read at the true world position (world_origin, wrapped
// every PATTERN_WRAP metres, which all their scales divide), so they don't jump when the
// floating origin moves.

#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://addons/noise_terrain/shaders/tree_fade.gdshaderinc"
// Tunnel portals: the ground over each mouth is cut away (TunnelPortal fills the uniforms).
#include "res://shaders/tunnel_cutout.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sea_level = -1000.0; // Set by NoiseTerrain; unused here (no water).
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3); // Towards the sun.
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.55;

// Every pattern scale below divides this (m), and the floating origin moves in whole
// NoiseTerrain cells (4096 m), so the wrapped world position never shows a seam.
const float PATTERN_WRAP = 6144.0;

group_uniforms snow_line;
uniform float snow_line = 1000.0; // Height (m) where snow and grass meet.
uniform float snow_blend = 60.0; // Half the height (m) of the mixed band.
uniform float snow_ragged = 260.0; // How far (m) drifts and grass reach past the line.
// Snow lying in patches below the line, fading out this far (m) below it.
uniform float patch_snow_depth = 220.0;
// Steepest ground (1 - normal.y) that holds snow before rock shows.
uniform float snow_slope = 0.42;
group_uniforms;

group_uniforms thaws;
uniform float thaw_height = 0.0; // Most the snow line lifts in a thaw (m); 0: no thaws.
uniform float thaw_scale = 5000.0; // Metres across one thaw.
uniform float thaw_start = 0.65; // Noise level where a thaw begins.
uniform int thaw_seed = 1;
group_uniforms;

group_uniforms snow;
uniform vec3 snow_color : source_color = vec3(0.88, 0.9, 0.94);
uniform vec3 snow_packed_color : source_color = vec3(0.76, 0.8, 0.88); // Wind-packed, bluer.
uniform vec3 snow_forest_floor_color : source_color = vec3(0.66, 0.72, 0.8); // Shaded snow under trees.
uniform vec3 snow_canopy_color : source_color = vec3(0.16, 0.24, 0.2); // Snowy canopy from afar.
uniform float snow_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float snow_specular : hint_range(0.0, 1.0) = 0.22;
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.3;
group_uniforms;

group_uniforms grass;
uniform vec3 grass_dry_color : source_color = vec3(0.47, 0.45, 0.3);
uniform vec3 grass_lush_color : source_color = vec3(0.27, 0.36, 0.18);
uniform vec3 grass_forest_floor_color : source_color = vec3(0.24, 0.25, 0.17);
uniform vec3 grass_canopy_color : source_color = vec3(0.09, 0.17, 0.1);
// Rock poking through the grass on flat ground (0 none, 1 lots).
uniform float grass_rockiness : hint_range(0.0, 1.0) = 0.45;
group_uniforms;

group_uniforms trodden;
// COLOR.r right beside the line (SnowMountainSettings.FLT_TRODDEN_MOISTURE).
uniform float trodden_moisture = 0.1;
uniform float trodden_strength : hint_range(0.0, 1.0) = 0.75;
uniform vec3 trodden_snow_color : source_color = vec3(0.64, 0.64, 0.66); // Grey, trodden snow.
uniform vec3 trodden_ground_color : source_color = vec3(0.4, 0.37, 0.32); // Dirt and gravel below the snow line.
// The band fades out this far (m) from the camera, where the ground cells get too coarse to
// draw it narrow.
uniform float trodden_fade_distance = 700.0;
group_uniforms;

group_uniforms rock_and_ice;
uniform vec3 rock_color : source_color = vec3(0.36, 0.35, 0.36);
uniform vec3 rock_dark_color : source_color = vec3(0.16, 0.16, 0.18);
// How much snow stays on rock where the rock faces up (0 = bare rock).
uniform float rock_snow_cover : hint_range(0.0, 1.0) = 0.65;
uniform vec3 ice_color : source_color = vec3(0.55, 0.7, 0.8);
uniform vec3 ice_deep_color : source_color = vec3(0.2, 0.34, 0.46);
uniform float ice_roughness : hint_range(0.0, 1.0) = 0.22;
uniform float forest_floor_strength : hint_range(0.0, 1.0) = 0.6;
group_uniforms;

varying vec3 world_pos;
varying vec3 world_normal;
varying float sun_shade;

// How many levels coarser the shown cell across each edge is; set per cell by NoiseTerrain
// (see terrain.gdshader in the addon).
instance uniform vec4 edge_drop = vec4(0.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 0 to 1 for a thaw cell: the same 32-bit hash as SnowMountainSettings._cell_hash().
float thaw_hash(int x, int z) {
	uint h = uint(x) * 0x5bd1e995u;
	h = h ^ (uint(z) * 0x27d4eb2du);
	h = h ^ (uint(thaw_seed + 1013) * 0x165667b1u);
	h = (h ^ (h >> 15u)) * 0x2c1b3c6du;
	h = (h ^ (h >> 12u)) * 0x297a2d39u;
	h = h ^ (h >> 15u);
	return float(h & 0xFFFFFFu) / 16777215.0;
}

float thaw_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	int x = int(i.x);
	int z = int(i.y);
	float a = mix(thaw_hash(x, z), thaw_hash(x + 1, z), u.x);
	float b = mix(thaw_hash(x, z + 1), thaw_hash(x + 1, z + 1), u.x);
	return mix(a, b, u.y);
}

// How much of a thaw a point (true world x, z) is in, 0 to 1.
float thaw_amount(vec2 world_xz) {
	if (thaw_height <= 0.0) {
		return 0.0;
	}
	vec2 p = world_xz / thaw_scale;
	float n = thaw_noise(p) * 0.65 + thaw_noise(p * 2.3 + vec2(17.3, -9.1)) * 0.35;
	return smoothstep(thaw_start, thaw_start + 0.08, n);
}

// Noise read from three sides and blended by the normal, so steep faces are not streaked.
float tri_noise(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(detail_noise, p.zy / scale).r * w.x + texture(detail_noise, p.xz / scale).r * w.y + texture(detail_noise, p.xy / scale).r * w.z;
}

void vertex() {
	int edge = int(UV.x + 0.5);
	if (edge > 0) {
		float d = edge == 1 ? edge_drop.x : (edge == 2 ? edge_drop.y : (edge == 3 ? edge_drop.z : edge_drop.w));
		VERTEX.y += d < 0.5 ? 0.0 : (d < 1.5 ? CUSTOM0.x : (d < 2.5 ? CUSTOM0.y : (d < 3.5 ? CUSTOM0.z : CUSTOM0.w)));
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	if (tunnel_cut(world_pos)) {
		discard;
	}
	vec3 n = normalize(world_normal);
	vec2 xz = world_pos.xz + mod(world_origin, vec2(PATTERN_WRAP));
	float dist = length(VERTEX);
	float n_fine = texture(detail_noise, xz / 16.0).r;
	float n_mid = texture(detail_noise, xz / 128.0).r;
	float n_big = texture(detail_noise, xz / 1024.0).r;
	float n_huge = texture(detail_noise, xz / PATTERN_WRAP).r;

	// The trodden band beside the railway (COLOR.r below 0.43), only near enough to draw well.
	float trodden = (1.0 - smoothstep(trodden_moisture, 0.43, COLOR.r)) * smoothstep(trodden_fade_distance, trodden_fade_distance * 0.6, dist);
	float moist = max(COLOR.r, 0.45) + (n_big - 0.5) * 0.12;
	float forest = COLOR.g;
	float ice = clamp(COLOR.b, 0.0, 1.0);
	float h = world_pos.y;
	float slope = 1.0 - n.y;

	// How snowy: the line, made ragged by big and middle noise; drifts reach down gullies
	// (concave, flatter ground), grass shows first on the steeper, sunnier faces.
	float ragged = (n_huge - 0.5) * snow_ragged * 1.2 + (n_big - 0.5) * snow_ragged + (n_mid - 0.5) * snow_ragged * 0.3;
	// The snow line here: lifted in a thaw.
	float line = snow_line + thaw_amount(world_pos.xz + world_origin) * thaw_height;
	float above = smoothstep(line - snow_blend, line + snow_blend, h + ragged - slope * 120.0);
	// Patches of snow left lying below the line, thinning out with depth.
	float patch_fade = smoothstep(line - patch_snow_depth, line, h + ragged * 0.5);
	float patches = smoothstep(0.55, 0.7, n_mid * 0.6 + n_fine * 0.4 + patch_fade * 0.35 - 0.2) * patch_fade;
	float snowy = max(above, patches);

	// Soft drifts in the snow, rougher bumps in the grass, close to the camera.
	vec3 bump = texture(detail_normal, xz / mix(32.0, 24.0, snowy)).rgb * 2.0 - 1.0;
	n = normalize(n + vec3(bump.x, 0.0, bump.y) * mix(0.35, 0.18, snowy) * (1.0 - ice) * smoothstep(400.0, 20.0, dist));

	// Snow: fresh powder where it is "wet" (snowfall), packed and bluer where it is dry.
	vec3 snow = mix(snow_packed_color, snow_color, smoothstep(0.25, 0.7, moist)) * (0.94 + 0.08 * n_mid);
	// Grass: patchy, dry and green mixed, with rocks poking through.
	vec3 grass = mix(grass_dry_color, grass_lush_color, smoothstep(0.35, 0.65, n_mid * 0.7 + n_big * 0.3)) * (0.82 + 0.36 * n_fine);
	vec3 stones = mix(rock_dark_color, rock_color, n_fine);
	grass = mix(grass, stones, smoothstep(0.62, 0.72, n_fine * 0.5 + n_mid * 0.5 + (grass_rockiness - 0.5) * 0.3));

	// Forest: shaded snow or dark floor under the trees, the canopy colour as trees thin out.
	float trees_here = pow(clamp(forest, 0.0, 1.0), 0.6);
	float canopy = trees_here * (1.0 - tree_drawn_share(tree_metric(world_pos)));
	snow = mix(snow, snow_forest_floor_color * (0.85 + 0.3 * n_mid), trees_here * forest_floor_strength);
	snow = mix(snow, snow_canopy_color * (0.75 + 0.5 * n_mid), canopy * 0.85);
	grass = mix(grass, grass_forest_floor_color * (0.75 + 0.5 * n_mid), trees_here * 0.85);
	grass = mix(grass, grass_canopy_color * (0.7 + 0.6 * n_mid), canopy * 0.9);

	vec3 colour = mix(grass, snow, snowy);
	vec3 trod = mix(trodden_ground_color, trodden_snow_color, snowy) * (0.86 + 0.18 * n_fine + 0.08 * n_mid);
	colour = mix(colour, trod, trodden * trodden_strength);

	// Rock on the steep faces, with snow caught on the parts that face up (above the line).
	vec3 rock_pos = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	float r_fine = tri_noise(rock_pos, n, 12.0);
	float r_mid = tri_noise(rock_pos, n, 90.0);
	vec3 rock = mix(rock_dark_color, rock_color, clamp(r_fine * r_mid * 2.0 + (r_mid - 0.5) * 0.4, 0.0, 1.0));
	// Bands of strata across the faces.
	rock *= 0.85 + 0.3 * smoothstep(0.35, 0.65, texture(detail_noise, vec2(rock_pos.y / 7.0 + r_mid * 3.0, 0.5)).r);
	float caught = smoothstep(0.55, 0.85, n.y + (r_fine - 0.5) * 0.3) * rock_snow_cover * above;
	rock = mix(rock, snow_packed_color, caught);
	float rock_mix = smoothstep(snow_slope - 0.08, snow_slope + 0.1, slope + (n_mid - 0.5) * 0.18);
	colour = mix(colour, rock, rock_mix);

	// Ice: glassy, darker where "deeper" (noise), pale frost streaks across it.
	float streak = smoothstep(0.6, 0.85, texture(detail_noise, vec2(xz.x / 48.0, xz.y * 0.25)).r);
	vec3 ice_col = mix(ice_deep_color, ice_color, n_mid) + vec3(0.25) * streak;
	colour = mix(colour, ice_col, ice);

	// A little glitter on the snow in the sun, close up.
	float glint = step(0.9985, hash12(mod(floor(xz * 9.0), vec2(PATTERN_WRAP * 9.0)))) * smoothstep(25.0, 3.0, dist) * snowy * (1.0 - rock_mix) * (1.0 - ice) * (1.0 - trodden);

	ALBEDO = colour;
	ROUGHNESS = mix(mix(mix(mix(0.95, snow_roughness, snowy), 0.95, trodden), 0.95, rock_mix), ice_roughness, ice);
	SPECULAR = mix(mix(0.15, snow_specular, snowy), 0.6, ice);
	EMISSION = vec3(glint * sparkle_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
	// Specular, so the ice and snow catch the sun (the addon's ground shader has none).
	vec3 half_v = normalize(LIGHT + VIEW);
	float gloss = mix(8.0, 120.0, 1.0 - ROUGHNESS);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, half_v), 0.0, 1.0), gloss) * (1.0 - ROUGHNESS) * ATTENUATION * LIGHT_COLOR * 0.5 * shade;
}
