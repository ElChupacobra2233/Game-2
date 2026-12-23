shader_type spatial;
render_mode unshaded,fog_disabled,blend_add,cull_disabled,depth_draw_never;
// Rain in the beam. A box of streaks goes with the truck; each falls, and comes
// towards the glass as fast as she drives. Only what the lamp meets is seen.
#include "res://storm/night.gdshaderinc"
uniform mat4 body;
uniform vec3 gone = vec3(0.);		// What the truck has driven, in its own axes
uniform vec3 pace = vec3(0.);		// Metres a second, in its own axes
uniform vec3 lamp = vec3(-.66,.80,-2.60);
uniform float power = 1.;
varying float lit;
varying vec2 card;

void vertex() {
	vec3 h = INSTANCE_CUSTOM.xyz;
	const vec3 room = vec3(9.,5.,17.);
	vec3 fall = vec3(.6,-8.2,0.);
	vec3 p = mod(h*room+fall*TIME*(.85+.3*INSTANCE_CUSTOM.w)-gone,room);
	p += vec3(-room.x*.5,0.,-room.z-2.7);
	vec3 run = (fall-pace)*.016;
	vec3 eye = (inverse(body)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	vec3 side = normalize(cross(run,p-eye));
	card = VERTEX.xy;
	vec3 at = p+run*VERTEX.y+side*VERTEX.x*(.0016+.0011*length(p-eye)*.35);
	vec3 d = p-lamp;
	float far = length(d);
	float c = dot(d/far,normalize(vec3(.02,-.055,-1.)));
	lit = smoothstep(.90,.985,c)*power/(1.+far*far*.05);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*body*vec4(at,1.);
}

void fragment() {
	float soft = (1.-card.x*card.x)*(1.-card.y*card.y);
	ALBEDO = night_film(vec3(1.,.80,.55)*lit*soft*.42);
}
