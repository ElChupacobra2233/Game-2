shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

uniform float phase = 0.;
uniform vec2 wind = vec2(0.);
varying vec2 local;

void vertex() {
	local = VERTEX.xz;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	// The coffee climbs the glaze in a shallow meniscus. Short ripples travel
	// ahead of the fan and pull reflections out of line.
	vec2 p = local/.0445;
	float edge = smoothstep(.868,1.,length(p));
	vec2 ripple = vec2(
		sin(room_position.z*340.+room_position.x*53.-phase*4.1),
		sin(room_position.x*211.+room_position.z*168.-phase*3.3));
	vec3 up = (MODEL_MATRIX*vec4(-p.x*edge*.31,1.,-p.y*edge*.31,.0)).xyz;
	up.xz += ripple*.0076*length(wind);
	NORMAL = mat3(VIEW_MATRIX)*normalize(up);
	ROOM_SURFACE(mix(vec3(.010,.0035,.0012),vec3(.05,.018,.006),edge),.10,0.,.8,vec3(0.))
}
