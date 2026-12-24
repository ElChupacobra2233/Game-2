shader_type spatial;
render_mode unshaded, fog_disabled;
// Both sleeves. The cloth is the one of desk/pencil/writing.gdshaderinc and has to follow
// it. UV2.x: 0 the plaid, 1 the plain shirt, 2 a loose thread.
#define HALL_OWN_VERTEX
#include "res://town/held/held_light.gdshaderinc"
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
varying flat float kind;

void vertex() {
	int arm = int(UV2.y+.5);
	kind = UV2.x;
	VERTEX = held_arm(arm,VERTEX);
	NORMAL = held_turn(arm,NORMAL);
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	mat3 plus, minus;
	held_look(plus,minus);
	held_plus = plus;
	held_minus = minus;
	POSITION = held_shown(VERTEX,arm==0 ? -1. : 1.,PROJECTION_MATRIX,MODELVIEW_MATRIX);
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	vec3 tangent = gradient/max(abs(det),.000000001);
	return normalize(n-tangent*inversesqrt(1.+3.25*dot(tangent,tangent)));
}

void fragment() {
	bool thread = kind>1.5;
	vec3 base = COLOR.rgb;
	vec3 tex = texture(fibers,UV*1.81).rgb-.5;
	vec3 tuft = texture(fibers,vec2(UV.x-UV.y,UV.x+UV.y)*1.92).rgb-.5;
	float weave = tex.g+.39*tuft.g+.19*tuft.b;
	vec2 block = abs(fract(UV+vec2(.431,.316))-.5);
	float warp = smoothstep(.143,.156,block.x);
	float weft = smoothstep(.163,.174,block.y);
	float line = 1.-smoothstep(.023,.042,min(abs(block.x-.326),abs(block.y-.327)));
	float stripe = 1.-smoothstep(.009,.025,min(abs(block.x-.411),abs(block.y-.412)));
	float lock = 1.-smoothstep(.011,.021,min(abs(block.x-.094),abs(block.y-.094)));
	vec3 ground = mix(vec3(.356,.413,.461),vec3(1.242,1.213,1.121),.51*(warp+weft));
	vec3 plaid = base*ground;
	plaid = mix(plaid,plaid*vec3(1.067,1.031,.937)+vec3(.059,.042,.012),.61*line);
	plaid += base*vec3(.461,.397,.276)*stripe;
	plaid *= 1.-.39*lock;
	float nap = clamp(weave*1.7+tex.b*.19+tuft.r*.29,-.29,.73);
	vec3 wool = kind>.5 ? base : plaid;
	NORMAL = relief(NORMAL,VERTEX,weave*(thread ? .000025 : .00021));
	vec3 cloth = hall_linear(clamp(wool*(1.+nap),vec3(0.),vec3(1.)));
	vec3 v = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	ALBEDO = hall_grain(hall_encode(held_eyes(hall_shade_surface(hall_position,normalize(hall_normal),n,v,cloth,.88,0.,1.))),FRAGCOORD.xy);
}
