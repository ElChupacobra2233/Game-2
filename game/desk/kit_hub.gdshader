shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// The actual rotating reels only, during fast rewind. Measure how much of the
// exposure each tooth, paint mark and pair of dark pips spends over a point.
// This avoids backwards-looking motion when multiple teeth pass per frame.
uniform vec3 shaft;
uniform vec3 across;
uniform float witness;
uniform float arc;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec2 radial;
varying vec3 face;

void vertex() {
	radial = vec2(dot(VERTEX,across),dot(VERTEX,cross(across,shaft)));
	face = mat3(MODELVIEW_MATRIX)*shaft;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float integral(float x, float span, float period) {
	return floor(x/period)*span + min(mod(x,period),span);
}

float exposed(float angle, float span, float period) {
	float start = angle + .5*(span-arc);
	return (integral(start+arc,span,period)-integral(start,span,period))/arc;
}

void fragment() {
	float r = length(radial);
	float angle = atan(radial.x,radial.y+.0000001);
	float turn = smoothstep(.17,.62,arc);
	float rim = smoothstep(.0077,.0081,r);
	float teeth = exposed(angle,.0024/max(.0051,r),TAU/6.);
	float paint = exposed(angle-witness,.375,TAU);
	float pips = exposed(angle-witness-PI+.132,.127,TAU)
		+ exposed(angle-witness-PI-.132,.127,TAU);
	// Face averages of the baked, aged glTF colours, including recess AO.
	vec3 base = vec3(.112,.107,.094);
	vec3 bone = vec3(.546,.489,.385);
	vec3 mark = vec3(.401,.113,.081);
	vec3 band = mix(base,bone,rim);
	band = mix(band,mark,paint*smoothstep(.0080,.0083,r));
	band = mix(band,vec3(.133,.127,.111),pips*(1.-smoothstep(.00044,.00083,abs(r-.0092))));
	band = mix(band,vec3(.610,.569,.480),teeth*smoothstep(.0051,.0054,r)
		*(1.-smoothstep(.0078,.0081,r)));
	vec4 surface = texture(wear,UV);
	NORMAL = normalize(mix(NORMAL,face,turn*(1.-smoothstep(.0098,.0104,r))));
	ROOM_SURFACE(room_linear(mix(COLOR.rgb,band,turn)*surface.rgb),mix(.93,.69,rim)*surface.a,0.,1.,vec3(0.))
}
