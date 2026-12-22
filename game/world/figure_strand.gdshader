shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// Loose hair: a few strands to a strip. UV2.x counts the strips and runs
// across one of them, UV2.y runs from the root to the tip.
varying float open;

void vertex() {
	open = CUSTOM0.x;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	float strip = floor(UV2.x);
	float across = fract(UV2.x);
	float along = UV2.y;
	float width = max(fwidth(UV2.x),1e-4);
	float seen = 0.;
	for (int i=0; i<4; i++) {
		vec3 luck = fract(sin(vec3(strip,strip+17.,strip+41.)*(12.9898+float(i)*7.13))*43758.547);
		float at = .5+(float(i)-1.5)*.21*(1.-.35*along)+.16*(luck.x-.5)+.11*sin(along*(3.+4.*luck.y)+6.28*luck.z);
		float thick = .034*(1.-.55*along);
		// A strand thinner than a pixel darkens it by its share.
		float reach = max(thick,.75*width);
		seen += (1.-smoothstep(.0,reach,abs(across-at)))*min(1.,thick/reach)*step(along,.62+.38*luck.y);
	}
	vec3 v = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 colour = room_linear(COLOR.rgb)*2.2;
	RoomLight behind = room_lit(room_position,-v,-v,-v);
	RoomLight before = room_lit(room_position,v,normalize(v+vec3(0.,.6,0.)),v);
	room_seen = colour*(before.falling*.8+behind.falling*1.6)*mix(.4,1.,open);
	room_base = colour*.5;
	room_mirror = vec3(.02);
	room_rough = .6;
	ALBEDO = vec3(1.);
	IRRADIANCE = vec4(room_seen,1.);
	ROUGHNESS = 1.;
	METALLIC = 0.;
	SPECULAR = 0.;
	ALPHA = clamp(seen,0.,1.)*(1.-smoothstep(.8,1.,along)*.6);
}
