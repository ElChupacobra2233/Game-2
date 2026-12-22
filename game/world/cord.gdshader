shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform vec3 jack;
uniform vec3 hang;
uniform float turn;

void vertex() {
	float t = .5-VERTEX.y;
	// The stationary end exits towards the telephone. Taking up the slack
	// brings the hanging end clear of the shoulder as the head rotates.
	vec3 edge = mix(vec3(-.442,.382,.103), vec3(-.006,.77,-.521), turn);
	vec3 desk = vec3(-.318,.792,-.521);
	vec3 a = mix(jack,hang,t);
	vec3 b = mix(hang,edge,t);
	vec3 c = mix(edge,desk,t);
	vec3 left = mix(a,b,t);
	vec3 right = mix(b,c,t);
	vec3 axis = normalize(right-left);
	vec3 u = normalize(cross(axis,vec3(1.,0.,0.)));
	vec3 v = cross(axis,u);
	vec3 offset = u*VERTEX.x+v*VERTEX.z;
	VERTEX = mix(left,right,t)+offset;
	NORMAL = normalize(offset);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	// It is thinner than a pixel from the door. A polished one would sparkle.
	ROOM_SURFACE(vec3(.011,.012,.009),.8,0.,.8,vec3(0.))
}
