shader_type spatial;
render_mode cull_disabled;
// The leaf under the duty form. Lead and wax arrive as two plain masks and
// become part of the stock, so they take the light of the room with it.
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform sampler2D marks : filter_linear, repeat_disable;	// Wax, then lead.
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform vec2 span;	// Metres.
uniform vec2 rule;	// The first line and the distance to the next.
varying vec2 at;

void vertex() {
	at = UV*span;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// The traced map of the desk top has the shape and the grain of what lay
	// here then. A sheet reads the air above the wood instead.
	room_position.y = max(room_position.y,.7942);
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	// The hand in the picture of CAM 03 lies where this lies.
	if ((CAMERA_VISIBLE_LAYERS & 16u)!=0u) discard;
	vec3 fibre = texture(rag,at*12.1).rgb-.5;
	vec3 pulp = texture(rag,at*37.).rgb-.5;
	vec2 edge = min(at,span-at);
	float worn = 1.-smoothstep(.0,.016,min(edge.x,edge.y)+.006*fibre.x);
	vec3 stock = vec3(.600,.520,.345)*(1.+.13*fibre.z-.16*worn);

	// Seen from the chair a row is a few pixels high. Nothing is stored
	// smaller, so the page is read all over the pixel.
	vec2 across = dFdx(UV), down = dFdy(UV);
	vec2 mark = vec2(0.);
	for (int i=0;i<8;i++) for (int j=0;j<3;j++)
		mark += texture(marks,UV+down*((float(i)+.5)/8.-.5)+across*((float(j)+.5)/3.-.5)).rg;
	mark /= 24.;
	float line = abs(fract((at.y-rule.x)/rule.y+.5)-.5)*rule.y;
	float soft = .00016+.5*fwidth(at.y);
	stock *= 1.-vec3(.30,.22,.14)*(1.-smoothstep(0.,soft,line))*min(1.,.00032/soft)*step(rule.x-.004,at.y);
	stock *= mix(vec3(1.),vec3(.135,.14,.155),clamp(mark.g*(1.02+.5*pulp.z),0.,1.));
	float wax = clamp(mark.r*1.15,0.,1.);
	stock = mix(stock,room_linear(mix(vec3(.800,.235,.180),vec3(.560,.080,.075),mark.r)),wax*.94);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(fibre.x,0.,fibre.y)*.10);
	ROOM_SURFACE(stock,clamp(.88+.2*fibre.z-.30*wax,.5,1.),0.,1.,vec3(0.))
}
