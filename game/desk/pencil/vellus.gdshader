shader_type spatial;
render_mode blend_mix,depth_draw_never,shadows_disabled;
#define ROOM_OWN_VERTEX
#define ROOM_OWN_LIGHT
#include "res://world/room_light.gdshaderinc"
// A hair is narrower than a pixel. A highlight on a triangular shaft gave
// isolated white flashes as the finger moved, so the strand is lit as a
// fibre: by the room around it and by the bulb, from whichever side.
varying float fall;

void vertex() {
	fall = smoothstep(.011,.071,VERTEX.y);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec3 yarn = COLOR.rgb;
	vec3 n = normalize(room_normal);
	vec3 bulb = room_bulb(room_position);
	float side = .5+.5*dot(n,normalize(ROOM_BULB-room_position));
	RoomLight room = room_lit(room_position,n,n,n);
	vec3 seen = room_linear(yarn*vec3(.94,.74,.69)+vec3(.043,.024,.014))*(room.falling+bulb*side);
	room_seen = seen;
	ALBEDO = vec3(1.);
	IRRADIANCE = vec4(seen,1.);
	ROUGHNESS = 1.;
	SPECULAR = 0.;
	ALPHA = clamp(.49+1.2*(.2-yarn.r),.29,.606)*.81;
}

void light() {
}
