shader_type spatial;
// Snow lying on whatever faces up: roofs, ledges, chimney tops. Buildings puts it on as the
// material_overlay of every mesh of a building that stands above the snow line, so it works
// on your own models whatever materials they have.
//
// The overlay is the same mesh, pushed out a little to give the snow some thickness, with
// everything but the snow cut away.

uniform vec3 snow_color : source_color = vec3(0.9, 0.92, 0.96);
uniform float snow_amount : hint_range(0.0, 1.0) = 1.0; // Less: patches, near the snow line.
uniform float depth = 0.09; // m of snow.
uniform float hold = 0.5; // Flattest-to-steepest (normal.y) that holds snow.

varying vec3 local_pos;
varying float up;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float patches(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

void vertex() {
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	local_pos = VERTEX;
	VERTEX += NORMAL * depth * step(hold * 0.5, up);
}

void fragment() {
	if (up < hold || patches(local_pos * 0.9 + 40.0) > snow_amount * 1.05) {
		discard;
	}
	ALBEDO = snow_color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
