shader_type spatial;
#define ROOM_OWN_VERTEX
#define DESK_CUP
#define DESK_PANES .20
#define DESK_VEIL 0.
#include "res://desk/desk_light.gdshaderinc"

uniform float phase = 0.;
uniform vec2 wind = vec2(0.);

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	desk_brim = (MODEL_MATRIX*vec4(VERTEX.x,0.,VERTEX.z,0.)).xz/DESK_BRIM;
}

void fragment() {
	// Black but for a brown rim, where it is thin over the glaze. It climbs that
	// in the last three millimetres, and there alone it can show the lamp.
	float out_here = length(desk_brim);
	float gap = max(0.,1.-out_here)*DESK_BRIM;
	float climb = 1.25*exp(-gap/.0013);
	vec2 ripple = vec2(
		sin(room_position.z*340.+room_position.x*53.-phase*4.1),
		sin(room_position.x*211.+room_position.z*168.-phase*3.3));
	vec3 up = vec3(0.,1.,0.);
	up.xz -= desk_brim/max(out_here,.01)*climb;
	up.xz += ripple*.0076*length(wind);
	NORMAL = mat3(VIEW_MATRIX)*normalize(up);
	DeskTouch marks = DeskTouch(0.,0.,vec3(0.),vec3(1.,0.,0.),vec3(0.,1.,0.));
	DESK_SURFACE(mix(vec3(.0050,.0020,.0009),vec3(.060,.022,.007),exp(-gap/.0016)),.07,0.,.9,vec3(0.),marks,0.,0.,.0)
}
