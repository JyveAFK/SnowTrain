// Hides the ground over tunnel portals, so the snowy hillside shows the portal and the
// tunnel's lining instead of its own skin. Copied from JyveAFK/TerrainTunnel
// (addons/mega_tunnel/shaders/tunnel_cutout.gdshaderinc), unchanged but for this header.
// Include it in the host's shader and call tunnel_cut() in fragment():
//
//     #include "res://shaders/tunnel_cutout.gdshaderinc"
//     varying vec3 tunnel_world_pos;   // set in vertex(): (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz
//     ...
//     if (tunnel_cut(tunnel_world_pos)) { discard; }
//
// TunnelPortal (game/tunnel/tunnel_portal.gd) fills the uniforms (the Railway hands it the
// terrain's material). The test is a short cylinder along each mouth's axis.

uniform mat4 tunnel_cut_inverse[8];  // World to mouth space (+Z out of the host).
uniform vec4 tunnel_cut_size[8];     // Cut radius, depth behind the mouth, reach in front, unused.
uniform int tunnel_cut_count = 0;

bool tunnel_cut(vec3 world_pos) {
	for (int i = 0; i < tunnel_cut_count; i++) {
		vec3 l = (tunnel_cut_inverse[i] * vec4(world_pos, 1.0)).xyz;
		vec4 s = tunnel_cut_size[i];
		if (l.z > -s.y && l.z < s.z && dot(l.xy, l.xy) < s.x * s.x) {
			return true;
		}
	}
	return false;
}
