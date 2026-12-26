shader_type spatial;
// SnowTrain ground: the DownhillTerrain snowy look above the snow line, and rocky, patchy
// grass below it, with a ragged line between (drifts reach down the gullies, grass pokes up
// on the ridges). Goes on NoiseTerrain.terrain_material with a SnowMountainSettings world.
//
// Per-vertex values from NoiseTerrain / SnowMountainSettings:
// COLOR.r = moisture (wind-packed to fresh powder), COLOR.g = forest cover,
// COLOR.b = ice above 0.5 (frozen ponds), farmland below it (0.5 is
// neither, 0.25 the farmland's outer edge, 0 well inside).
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
// The season (Seasons, set by SnowMountainSettings.apply_season()) lifts the whole snow line by
// season_lift, sets the grass colours, opens the water of the ponds and scatters flowers.
//
// Beside the railway, COLOR.r (moisture) drops below 0.43 (SnowMountainSettings.moisture()):
// that band is drawn as trodden, grey snow (dirt and gravel below the snow line).
//
// Farmland (Farmland, game/scenery/farmland.gd): COLOR.b says which ground is farmed; the
// fields, their crops, furrows and hedges are worked out here from the same grid and hashes
// (farm_field() mirrors Farmland.sample(); keep the two in step), with the season's colours.
// Above the snow line they lie under thin snow, the furrows and stubble showing through.
//
// Over tunnel portals the ground is cut away (tunnel_cutout.gdshaderinc, from TerrainTunnel).
//
// The shade round far trees is stored per vertex too (UV.y and UV2.y), and shows where the sun's
// real shadows end, as in the addon's terrain shader. Its colour is tree_shade_color.
//
// On steep faces the smaller snow and grass patterns are read from the sides as well as from
// above (side_noise()), so they don't stretch into streaks down the slope.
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
uniform float season_lift = 0.0; // Metres the line lifts with the season.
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

group_uniforms season;
uniform float open_water : hint_range(0.0, 1.0) = 0.0; // Ponds: 0 frozen, 1 open.
uniform float ice_snow : hint_range(0.0, 1.0) = 0.0; // Snow blown over the ice in drifts.
uniform float ice_floes : hint_range(0.0, 1.0) = 0.0; // Ice still afloat on open water.
uniform vec3 water_color : source_color = vec3(0.24, 0.42, 0.52);
uniform vec3 water_deep_color : source_color = vec3(0.07, 0.17, 0.25);
uniform float flower_amount : hint_range(0.0, 1.0) = 0.0; // Flowers in the grass, close up.
uniform vec3 flower_color_a : source_color = vec3(1.0);
uniform vec3 flower_color_b : source_color = vec3(1.0);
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

group_uniforms farmland; // Set by Farmland.apply().
uniform float farm_angle = 0.0;
uniform int farm_seed_mix = 0;
uniform float farm_warp = 28.0;
uniform vec4 farm_warp_phase = vec4(0.0);
uniform vec4 farm_warp_freq = vec4(0.0011, 0.0023, 0.0013, 0.0019);
uniform vec4 farm_grid = vec4(170.0, 95.0, 200.0, 0.35); // Column width, row min, row max, split share.
uniform vec4 farm_shares = vec4(0.3, 0.5, 0.07, 4.0); // Tree-lined edges, hedges, woods, tree strip half-width.
uniform vec3 farm_pasture_a : source_color = vec3(0.43, 0.45, 0.28);
uniform vec3 farm_pasture_b : source_color = vec3(0.53, 0.52, 0.34);
uniform vec3 farm_roots : source_color = vec3(0.27, 0.36, 0.2);
uniform vec3 farm_stubble : source_color = vec3(0.66, 0.57, 0.36);
uniform vec3 farm_ploughed : source_color = vec3(0.35, 0.26, 0.19);
uniform vec3 farm_young_crop : source_color = vec3(0.38, 0.48, 0.24);
uniform vec3 farm_hedge : source_color = vec3(0.2, 0.17, 0.13);
uniform float farm_edge_reach = 8.0; // Metres from the outer edge that COLOR.b covers.
// How much of a ploughed or stubble field shows through the snow.
uniform float farm_show_through : hint_range(0.0, 1.0) = 0.85;
group_uniforms;

varying vec3 world_pos;
varying vec3 world_normal;
varying float sun_shade;
varying float under_trees; // Shade from the trees round this point (UV.y, NoiseTerrain's tree_shade_* settings).

// How many levels coarser the shown cell across each edge is, 4 bits for every eighth of an edge;
// set per cell by NoiseTerrain (see terrain.gdshader in the addon, whose vertex() this follows
// without the easing: keep swap_style at INSTANT).
instance uniform ivec4 edge_drop = ivec4(0);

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

// 0 to 1 from three integers and the seed, as Farmland._h01().
float farm_h01(int a, int b, int c) {
	uint h = uint(a) * 374761393u + uint(b) * 668265263u + uint(c) * 1274126177u + uint(farm_seed_mix);
	h = (h ^ (h >> 13u)) * 1103515245u;
	h = (h ^ (h >> 16u)) * 1540483477u;
	h ^= h >> 15u;
	return float(h >> 8u) / 16777216.0;
}

vec2 farm_to_grid(vec2 w) {
	float c = cos(farm_angle);
	float s = sin(farm_angle);
	return vec2(
		w.x * c + w.y * s + farm_warp * (sin(w.y * farm_warp_freq.x + farm_warp_phase.x) + 0.4 * sin(w.x * farm_warp_freq.y + farm_warp_phase.y)),
		-w.x * s + w.y * c + farm_warp * (sin(w.x * farm_warp_freq.z + farm_warp_phase.z) + 0.4 * sin(w.y * farm_warp_freq.w + farm_warp_phase.w)));
}

float farm_column_edge(int i) {
	return (float(i) + (farm_h01(i, 0, 1) - 0.5) * 0.5) * farm_grid.x;
}

float farm_row_edge(int i, int j, float row, float off) {
	return (float(j) + off + (farm_h01(i, j, 4) - 0.5) * 0.5) * row;
}

// As Farmland.sample(), for ground known to be farmed: (field kind, metres to the nearest
// edge, what stands on it: 0 nothing, 1 hedge, 2 trees; the field's shade).
vec4 farm_field(vec2 p) {
	int i = int(floor(p.x / farm_grid.x));
	if (p.x < farm_column_edge(i)) {
		i -= 1;
	} else if (p.x >= farm_column_edge(i + 1)) {
		i += 1;
	}
	float left = farm_column_edge(i);
	float right = farm_column_edge(i + 1);
	float row = mix(farm_grid.y, farm_grid.z, farm_h01(i, 0, 2));
	float off = farm_h01(i, 0, 3);
	int j = int(floor(p.y / row - off));
	if (p.y < farm_row_edge(i, j, row, off)) {
		j -= 1;
	} else if (p.y >= farm_row_edge(i, j + 1, row, off)) {
		j += 1;
	}
	float left_hash = farm_h01(i, 0, 7);
	float right_hash = farm_h01(i + 1, 0, 7);
	int k = 0;
	if (farm_h01(i, j, 5) < farm_grid.w) {
		float mid = mix(left, right, 0.4 + 0.2 * farm_h01(i, j, 6));
		if (p.x >= mid) {
			k = 1;
			left = mid;
			left_hash = farm_h01(i, j, 9);
		} else {
			right = mid;
			right_hash = farm_h01(i, j, 9);
		}
	}
	float r = farm_h01(i, j * 2 + k, 10);
	float kind = 6.0;
	if (r >= farm_shares.z) {
		float t = (r - farm_shares.z) / (1.0 - farm_shares.z);
		kind = t < 0.4 ? 0.0 : (t < 0.47 ? 1.0 : (t < 0.64 ? 2.0 : (t < 0.82 ? 3.0 : (t < 0.94 ? 4.0 : 5.0))));
	}
	float e = p.x - left;
	float edge_hash = left_hash;
	if (right - p.x < e) {
		e = right - p.x;
		edge_hash = right_hash;
	}
	float to_row = p.y - farm_row_edge(i, j, row, off);
	if (to_row < e) {
		e = to_row;
		edge_hash = farm_h01(i, j, 8);
	}
	to_row = farm_row_edge(i, j + 1, row, off) - p.y;
	if (to_row < e) {
		e = to_row;
		edge_hash = farm_h01(i, j + 1, 8);
	}
	float edge = edge_hash < farm_shares.x ? 2.0 : (edge_hash < farm_shares.x + farm_shares.y ? 1.0 : 0.0);
	return vec4(kind, e, edge, farm_h01(i, j * 2 + k, 11));
}

// Share of a pixel `pw` metres across, `e` metres from an edge, covered by a strip reaching
// `halfw` either side of it.
float farm_strip(float e, float halfw, float pw) {
	return clamp((min(e + pw * 0.5, halfw) - max(e - pw * 0.5, -halfw)) / pw, 0.0, 1.0);
}

// Rows `period` metres apart, 0 to 1, evening out before they shimmer (`pw`: a pixel, m).
float farm_rows(float x, float period, float pw) {
	return mix(0.5 + 0.5 * sin(x * TAU / period), 0.5, smoothstep(0.2, 0.5, pw / period));
}

// Noise read from three sides and blended by the normal, so steep faces are not streaked.
float tri_noise(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(detail_noise, p.zy / scale).r * w.x + texture(detail_noise, p.xz / scale).r * w.y + texture(detail_noise, p.xy / scale).r * w.z;
}

// How much of a pattern is read from the sides (x: along world x, y: along world z), and from
// above (z). The sides count for nothing up to 25 to 35 degrees, so gentle ground looks just as
// it does read from above alone, and most of it on the steep faces.
vec3 side_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	w.xz = max(w.xz - 0.05, 0.0);
	return vec3(w.xz, w.y) / (w.x + w.y + w.z);
}

// `top` (the noise at p.xz / scale) with the noise read from the sides blended in by
// side_weights(). Mixing evens noise out, so its contrast is put back. `dx` and `dy` are the
// derivatives of p: this is called in a branch.
float side_noise(float top, vec3 p, vec3 dx, vec3 dy, vec3 w, float scale) {
	float x_side = textureGrad(detail_noise, p.zy / scale, dx.zy / scale, dy.zy / scale).r;
	float z_side = textureGrad(detail_noise, p.xy / scale, dx.xy / scale, dy.xy / scale).r;
	float mixed = x_side * w.x + z_side * w.y + top * w.z;
	return clamp(0.5 + (mixed - 0.5) / length(w), 0.0, 1.0);
}

void vertex() {
	// UV.x: which edge the point is on (1 to 4) and how far along it, or which corner it is (5 to 8).
	int edge = int(UV.x);
	if (edge > 0) {
		int drop;
		if (edge > 4) { // A corner has two edges: the coarser one counts.
			int row = (edge - 5) & 1;
			int column = (edge - 5) >> 1;
			drop = max((edge_drop[row] >> (column * 28)) & 15, (edge_drop[2 + column] >> (row * 28)) & 15);
		} else {
			int part = min(int(fract(UV.x) / 0.875 * 8.0 + 0.01), 7);
			drop = (edge_drop[edge - 1] >> (part * 4)) & 15;
		}
		VERTEX.y += drop > 4 ? CUSTOM2[drop - 5] : (drop > 0 ? CUSTOM0[drop - 1] : 0.0);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	under_trees = 0.0;
	if (UV.y > 0.0) { // UV2.y holds three whole numbers: level, shade left, shadow left (unused here).
		float level = floor(UV2.y / 65536.0);
		float shade_left = floor(mod(UV2.y, 65536.0) / 256.0) / 255.0;
		under_trees = tree_shade_left(UV.y, shade_left, level, tree_metric(world_pos));
	}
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
	// Steep faces: read the smaller patterns from the sides too, or they stretch into streaks.
	vec3 pattern_pos = vec3(xz.x, world_pos.y, xz.y);
	vec3 pattern_dx = dFdx(world_pos);
	vec3 pattern_dy = dFdy(world_pos);
	vec3 sides = side_weights(n);
	bool steep = sides.x + sides.y > 0.0;
	if (steep) {
		n_fine = side_noise(n_fine, pattern_pos, pattern_dx, pattern_dy, sides, 16.0);
		n_mid = side_noise(n_mid, pattern_pos, pattern_dx, pattern_dy, sides, 128.0);
	}

	// The trodden band beside the railway (COLOR.r below 0.43), only near enough to draw well.
	float trodden = (1.0 - smoothstep(trodden_moisture, 0.43, COLOR.r)) * smoothstep(trodden_fade_distance, trodden_fade_distance * 0.6, dist);
	float moist = max(COLOR.r, 0.45) + (n_big - 0.5) * 0.12;
	float forest = COLOR.g;
	float ice = clamp(COLOR.b * 2.0 - 1.0, 0.0, 1.0);
	// Metres into the farmland from its outer edge (negative outside), and the share of the
	// pixel inside it.
	float farm_in = (0.25 - COLOR.b) * 4.0 * farm_edge_reach;
	vec2 farm_w = fwidth(world_pos.xz);
	float farm_pw = max(max(farm_w.x, farm_w.y), 0.01);
	float farmed = clamp(farm_in / farm_pw + 0.5, 0.0, 1.0);
	float h = world_pos.y;
	float slope = 1.0 - n.y;

	// How snowy: the line, made ragged by big and middle noise; drifts reach down gullies
	// (concave, flatter ground), grass shows first on the steeper, sunnier faces.
	float ragged = (n_huge - 0.5) * snow_ragged * 1.2 + (n_big - 0.5) * snow_ragged + (n_mid - 0.5) * snow_ragged * 0.3;
	// The snow line here: lifted in a thaw.
	float line = snow_line + season_lift + thaw_amount(world_pos.xz + world_origin) * thaw_height;
	float above = smoothstep(line - snow_blend, line + snow_blend, h + ragged - slope * 120.0);
	// Patches of snow left lying below the line, thinning out with depth.
	float patch_fade = smoothstep(line - patch_snow_depth, line, h + ragged * 0.5);
	float patches = smoothstep(0.55, 0.7, n_mid * 0.6 + n_fine * 0.4 + patch_fade * 0.35 - 0.2) * patch_fade;
	float snowy = max(above, patches);

	// Soft drifts in the snow, rougher bumps in the grass, close to the camera.
	float bump_scale = mix(32.0, 24.0, snowy);
	vec3 bump_top = texture(detail_normal, xz / bump_scale).rgb * 2.0 - 1.0;
	vec3 bump = vec3(bump_top.x, 0.0, bump_top.y);
	if (steep) {
		vec2 bump_x = textureGrad(detail_normal, pattern_pos.zy / bump_scale, pattern_dx.zy / bump_scale, pattern_dy.zy / bump_scale).rg * 2.0 - 1.0;
		vec2 bump_z = textureGrad(detail_normal, pattern_pos.xy / bump_scale, pattern_dx.xy / bump_scale, pattern_dy.xy / bump_scale).rg * 2.0 - 1.0;
		bump = bump * sides.z + vec3(0.0, bump_x.y, bump_x.x) * sides.x + vec3(bump_z.x, bump_z.y, 0.0) * sides.y;
	}
	n = normalize(n + bump * mix(0.35, 0.18, snowy) * (1.0 - ice) * smoothstep(400.0, 20.0, dist));

	// Snow: fresh powder where it is "wet" (snowfall), packed and bluer where it is dry.
	vec3 snow = mix(snow_packed_color, snow_color, smoothstep(0.25, 0.7, moist)) * (0.94 + 0.08 * n_mid);
	// Grass: patchy, dry and green mixed, with rocks poking through.
	vec3 grass = mix(grass_dry_color, grass_lush_color, smoothstep(0.35, 0.65, n_mid * 0.7 + n_big * 0.3)) * (0.82 + 0.36 * n_fine);
	vec3 stones = mix(rock_dark_color, rock_color, n_fine);
	grass = mix(grass, stones, smoothstep(0.62, 0.72, n_fine * 0.5 + n_mid * 0.5 + (grass_rockiness - 0.5) * 0.3));

	// Forest: shaded snow or dark floor under the trees, the canopy colour as trees thin out.
	float trees_here = pow(clamp(forest, 0.0, 1.0), 0.6) * (1.0 - farmed);
	float canopy = trees_here * (1.0 - tree_drawn_share(tree_metric(world_pos)));
	snow = mix(snow, snow_forest_floor_color * (0.85 + 0.3 * n_mid), trees_here * forest_floor_strength);
	snow = mix(snow, snow_canopy_color * (0.75 + 0.5 * n_mid), canopy * 0.85);
	grass = mix(grass, grass_forest_floor_color * (0.75 + 0.5 * n_mid), trees_here * 0.85);
	grass = mix(grass, grass_canopy_color * (0.7 + 0.6 * n_mid), canopy * 0.9);

	// Flowers in drifts through the open grass, near enough to see.
	if (flower_amount > 0.0 && dist < 90.0) {
		vec2 spot = mod(xz * 4.0, vec2(PATTERN_WRAP * 4.0));
		vec2 square = floor(spot);
		float pick = hash12(square);
		float bloom = step(1.0 - 0.16 * flower_amount * smoothstep(0.45, 0.65, n_mid), pick);
		vec2 off = spot - square - vec2(0.3 + 0.4 * hash12(square + 17.0), 0.3 + 0.4 * hash12(square + 31.0));
		bloom *= 1.0 - smoothstep(0.16, 0.26, length(off));
		bloom *= (1.0 - trees_here) * smoothstep(90.0, 45.0, dist);
		grass = mix(grass, mix(flower_color_a, flower_color_b, step(0.5, hash12(square + 53.0))), bloom);
	}

	vec3 colour = mix(grass, snow, snowy);
	// Farmland: the crop, and how much of it shows through the snow. A hedge on the outer edge
	// reaches a little outside.
	if (farm_in > -3.0) {
		vec2 farm_p = farm_to_grid(world_pos.xz + world_origin);
		vec4 f = farm_field(farm_p);
		vec3 crop = mix(farm_pasture_a, farm_pasture_b, f.w);
		float through = 0.05; // Pasture and mown grass: white over.
		if (f.x > 5.5) { // A little wood: its floor, or its canopy where the trees thin out.
			float drawn = tree_drawn_share(tree_metric(world_pos));
			crop = mix(grass_canopy_color, grass_forest_floor_color, drawn);
			through = 0.75;
		} else if (f.x > 4.5) {
			crop *= 0.9 + 0.2 * farm_rows(farm_p.x, 12.0, farm_pw);
		} else if (f.x > 3.5) {
			float rows = farm_rows(farm_p.x, 1.2, farm_pw);
			crop = farm_young_crop * (0.8 + 0.3 * rows);
			through = farm_show_through * (0.1 + 0.6 * rows);
		} else if (f.x > 2.5) {
			float rows = farm_rows(farm_p.x, 1.6, farm_pw);
			crop = farm_ploughed * (0.75 + 0.4 * rows);
			through = farm_show_through * smoothstep(0.1, 0.9, rows);
		} else if (f.x > 1.5) {
			float rows = farm_rows(farm_p.x, 0.9, farm_pw);
			crop = farm_stubble * (0.85 + 0.25 * rows);
			through = farm_show_through * (0.25 + 0.6 * rows);
		} else if (f.x > 0.5) {
			crop = farm_roots * (0.75 + 0.5 * n_fine);
			through = farm_show_through * 0.8 * smoothstep(0.35, 0.65, n_fine);
		}
		crop *= (0.85 + 0.3 * n_mid) * (0.92 + 0.16 * f.w);
		// Deeper drifts here and there hide the rows.
		through *= mix(0.35, 1.0, smoothstep(0.7, 0.4, n_mid));
		vec3 field = mix(crop, mix(snow, crop, through), snowy);
		colour = mix(colour, field, farmed);
		if (f.z > 0.5) {
			// The hedge, or the bare hedge bank under a line of trees, with snow along its top.
			vec3 hedge = farm_hedge * (0.7 + 0.6 * n_fine);
			hedge = mix(hedge, snow, snowy * 0.3 * smoothstep(0.3, 0.75, n_fine));
			colour = mix(colour, hedge, farm_strip(f.y, 1.1 + n_fine * 0.6, farm_pw) * smoothstep(-3.0, -2.0, farm_in) * (1.0 - trodden));
		}
		if (f.z > 1.5) {
			vec3 under = mix(mix(grass_canopy_color, snow_canopy_color, snowy), colour, tree_drawn_share(tree_metric(world_pos)));
			colour = mix(colour, under, farm_strip(f.y, farm_shares.w, farm_pw) * farmed);
		}
	}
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
	// Cracks, and snow blown across it in drifts.
	float crack = 1.0 - smoothstep(0.0, 0.012, abs(texture(detail_noise, xz / 96.0).r - 0.5));
	ice_col = mix(ice_col, vec3(0.86, 0.92, 0.97), crack * 0.6 * smoothstep(500.0, 100.0, dist));
	float drifted = ice_snow * smoothstep(0.46, 0.56, n_mid * 0.6 + n_big * 0.4 + (n_fine - 0.5) * 0.1);
	ice_col = mix(ice_col, snow_color * (0.94 + 0.08 * n_fine), drifted);
	// Or open water, darker away from its edge, with a light ripple.
	vec3 water_col = mix(water_color, water_deep_color, smoothstep(0.3, 1.0, ice)) * (0.92 + 0.16 * n_mid);
	// The last of the ice, afloat in plates, more of it near the shore.
	float plates = texture(detail_noise, xz / 48.0).r + (n_big - 0.5) * 0.35 + 0.12 * (1.0 - ice);
	float floe = ice_floes * 2.0 * smoothstep(0.7, 0.72, plates) * smoothstep(1500.0, 500.0, dist);
	float wet = open_water * (1.0 - clamp(floe, 0.0, 1.0));
	water_col = mix(water_col, vec3(0.82, 0.89, 0.93), open_water - wet);
	colour = mix(colour, mix(ice_col, water_col, open_water), smoothstep(0.0, mix(1.0, 0.35, open_water), ice));
	float ripple = texture(detail_noise, xz / 24.0 + vec2(TIME * 0.012, TIME * 0.007)).r - texture(detail_noise, xz / 24.0 + vec2(0.02, 0.03) - TIME * 0.009).r;
	n = normalize(n + vec3(ripple, 0.0, ripple * 0.7) * 0.12 * ice * wet);

	// A little glitter on the snow in the sun, close up.
	float glint = step(0.9985, hash12(mod(floor(xz * 9.0), vec2(PATTERN_WRAP * 9.0)))) * smoothstep(25.0, 3.0, dist) * snowy * (1.0 - rock_mix) * (1.0 - ice) * (1.0 - trodden);

	// Past the sun's real shadows, the ground round each tree is darkened instead.
	colour *= tree_shade(under_trees, world_pos, -VERTEX.z);

	ALBEDO = colour;
	ROUGHNESS = mix(mix(mix(mix(0.95, snow_roughness, snowy), 0.95, trodden), 0.95, rock_mix), mix(mix(ice_roughness, 0.9, max(drifted, open_water)), 0.08, wet), ice);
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
