shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

uniform sampler2D twill : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scuffs : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 facing;

const vec3 DUST = vec3(.098,.090,.074);

void vertex() {
	p = VERTEX;
	facing = NORMAL;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

vec3 woven(vec3 normal, vec3 vertex, float height, float relief) {
	vec3 sx = dFdx(vertex), sy = dFdy(vertex);
	vec3 rx = cross(sy,normal), ry = cross(normal,sx);
	float det = dot(sx,rx);
	vec3 grad = (dFdx(height)*rx+dFdy(height)*ry)*sign(det)*relief/max(abs(det),1e-9);
	return normalize(normal-grad/(1.+length(grad)*3.8));
}

// The waiting chair. UV.x names wool, its welt, metal and the glides. COLOR.a
// is how much of the room a point can see past the rest of the chair.
void fragment() {
	int finish = int(floor(UV.x));
	vec3 dye = room_linear(clamp(COLOR.rgb,0.,1.));
	vec3 field = texture(twill,UV2*6.61).rgb;
	vec3 local = normalize(facing);
	// Cloth keeps its own cut. Hard parts are scuffed from the side they face.
	vec2 side = finish==2 || finish==3 ? UV2 : abs(local.y)>.62 ? p.xz : abs(local.x)>.62 ? p.zy : p.xy;
	vec3 wear = texture(scuffs,side*2.94).rgb;
	vec3 far = texture(scuffs,side.yx*.71+.19).rgb;
	float rough = UV.y;
	float metal = 0.;
	float cavity = mix(.16,1.,clamp(COLOR.a,0.,1.));
	float lying = smoothstep(.5,.95,local.y);
	bool back = p.y>.58;
	if (finish==2 || finish==3) {
		float weave = field.r-.431;
		vec2 at = back ? (p.xy-vec2(0.,.814))/vec2(.262,.179) : p.xz/vec2(.273,.257);
		float rim = smoothstep(.72,1.,length(at));
		// One bolt of cloth, once blue. Coats have pressed the nap flat where people
		// sit and lean, and the cord in the seam has rubbed through in places.
		float sat = exp(-dot(at-vec2(0.,back ? -.15 : -.1),at-vec2(0.,back ? -.15 : -.1))*2.1);
		float cord = finish==3 ? 1. : 0.;
		float bare = cord*smoothstep(back ? .1 : -.2,.8,at.y)*smoothstep(.40,.66,far.y+.30*weave);
		dye *= .80+.9*weave+.30*(field.b-.44)+.22*wear.y;
		dye = mix(dye,dye*1.18+vec3(.004),.5*sat);
		dye = mix(dye,vec3(.118,.122,.108)*(.75+weave),.7*bare);
		// Somebody waited here with a cup. Water has carried the brown to the edge of the mark.
		vec2 spill = (p.xz-vec2(.085,.062))*(1.+.30*(far.xy-.45));
		float tide = length(spill)-.062-.030*(wear.y-.45)-.022*(far.y-.45);
		float mark = back ? 0. : step(.44,p.y);
		dye *= 1.-mark*(.22*smoothstep(.004,-.004,tide)+.34*exp(-tide*tide/.000016));
		NORMAL = woven(NORMAL,VERTEX,field.g*(1.-.5*sat),.00021);
		rough = clamp(rough+.20*weave-.16*sat,.55,.98);
		lying *= .30+.45*rim;
	} else if (finish==1) {
		float rust = smoothstep(.50,.74,far.y+.25*(wear.y-.45));
		metal = .7*(1.-rust);
		dye *= .55+.6*wear.y;
		dye = mix(dye,vec3(.070,.032,.015)*(.6+wear.y),.75*rust);
		rough = clamp(rough+.26*(wear.y-.45)+.2*rust,.25,.95);
		lying *= .6;
	} else {
		// Arm pads shine from sleeves, the rest has gone grey.
		float pad = (p.z-.02)/.115;
		float sleeve = finish==4 ? smoothstep(.55,.95,local.y)*exp(-pad*pad) : 0.;
		float scuffed = smoothstep(.48,.76,wear.y+.5*(far.y-.45)+.3*wear.b);
		dye *= .72+.6*wear.y;
		dye = mix(dye,dye*1.4+vec3(.022,.021,.018),scuffed*(1.-sleeve)*.8);
		rough = clamp(mix(rough+.24*(wear.y-.45)+.16*scuffed,.34,.75*sleeve),.27,.96);
		NORMAL = woven(NORMAL,VERTEX,wear.x*(1.-.7*sleeve),.00028);
		lying *= .75*(1.-.85*sleeve);
	}
	lying = clamp(lying*(.55+.8*far.y),0.,.8);
	dye = mix(dye,DUST,lying);
	rough = mix(rough,.94,lying);
	metal *= 1.-lying;
	cavity *= mix(.7,1.,smoothstep(0.,.22,room_position.y));
	ROOM_SURFACE(clamp(dye,vec3(0.),vec3(1.)),clamp(rough,.27,.99),metal,cavity,vec3(0.))
}
