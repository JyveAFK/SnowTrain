shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled;
// A warm glow over the window panes of your own building models at night, put on by Buildings
// as the material_overlay of every mesh whose name starts with "Windows" (the placeholders'
// panes have night_windows.gdshader instead, which lights them one by one).

global uniform float night_lights;

uniform vec3 warm_color : source_color = vec3(1.0, 0.72, 0.4);
uniform float brightness = 1.2;

void fragment() {
	ALBEDO = warm_color * brightness * smoothstep(0.1, 0.9, night_lights);
	ALPHA = 1.0;
}
