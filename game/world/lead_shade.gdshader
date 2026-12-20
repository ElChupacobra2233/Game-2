shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;
#include "res://world/loose_end.gdshaderinc"
varying float penumbra;
varying float density;

void vertex() {
	// Reuse the cord mesh for a soft projection on the printed backplate.
	// Light above the board casts a broader, dimmer band under loose leads.
	vec3 axis;
	vec3 center = VERTEX-NORMAL*.0074;
	bend(UV,TANGENT,center,axis);
	vec2 side = normalize(vec2(-axis.y,axis.x));
	penumbra = dot(NORMAL.xy,side);
	density = mix(.31,.115,smoothstep(.095,.33,center.z));
	vec2 offset = vec2(.061,-.157)*center.z;
	VERTEX = vec3(center.xy+offset+side*penumbra*(.011+.042*center.z),.0063);
}

void fragment() {
	ALBEDO = vec3(.014,.015,.013);
	ALPHA = (1.-smoothstep(.04,.98,abs(penumbra)))*density;
}
