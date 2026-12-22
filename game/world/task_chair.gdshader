shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// Pebbled hide, 34 cm of it: grain, handling, splits.
uniform sampler2D vinyl : filter_linear_mipmap_anisotropic, repeat_enable;
// The covers as they lie on their foam, seat left and back right, 54 cm each:
// slope of the folds, how far the hide is worn through, how open the place is.
uniform sampler2D folds : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pressure = 0.;
varying vec3 p;
varying vec3 facing;

const vec3 DUST = vec3(.098,.090,.074);
const vec3 CLOTH = vec3(.255,.200,.125);	// What the hide was cast on.

void vertex() {
	p=VERTEX;
	facing=NORMAL;
	if (p.y>.426 && p.y<.55 && floor(UV.x)>=2.) {
		vec2 q=p.xz/vec2(.184,.164);
		float pad=exp(-dot(q,q))*smoothstep(.431,.479,p.y);
		VERTEX.y -= .019*pressure*pad;
		VERTEX.xz += p.xz*.009*pressure;
		NORMAL.xz -= .149*q*pressure*pad;
		NORMAL=normalize(NORMAL);
	}
	room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

vec3 raised(vec3 normal, vec3 at, float height, float relief) {
	vec3 dx = dFdx(at), dy = dFdy(at);
	vec3 a = cross(dy,normal), b = cross(normal,dx);
	float det = dot(dx,a);
	vec3 grad = (dFdx(height)*a+dFdy(height)*b)*sign(det)*relief/max(abs(det),1e-9);
	return normalize(normal-grad/(1.+length(grad)*3.));
}

void fragment() {
	int kind=int(floor(UV.x));
	bool back=p.y>.62;
	vec2 xy=back ? p.xy+vec2(.18,.43)*p.z : p.xz+vec2(.17,.69)*p.y;
	vec4 hide=vec4(texture(vinyl,xy*2.93).rgb,1.);
	vec3 far=texture(vinyl,xy.yx*.61+.37).rgb;
	vec3 local=normalize(facing);
	float open=clamp(COLOR.a,0.,1.);
	float shine=UV.y;
	float grain=hide.x-.45;
	float wear=hide.y;
	float metal=0.;
	float cavity=mix(.16,1.,open);
	float lying=smoothstep(.55,.95,local.y);
	vec3 ink=room_linear(clamp(COLOR.rgb,0.,1.));
	if (kind==2) {
		vec2 at=back ? vec2(p.x/.54+.5,(.793-p.y)/.54+.5) : p.xz/.54+.5;
		float flat_on=smoothstep(.25,.75,back ? abs(local.z) : local.y);
		vec4 lie=mix(vec4(.5,.5,0.,1.),texture(folds,vec2(at.x*.5+(back ? .5 : 0.),at.y)),flat_on);
		vec2 slope=(lie.rg*2.-1.)*.9;
		vec2 panel=back ? (p.xy-vec2(0.,.793))/vec2(.227,.153) : (p.xz+vec2(0.,.008))/vec2(.252,.232);
		float round_=pow(pow(abs(panel.x),3.5)+pow(abs(panel.y),3.5),.286);
		float edge=smoothstep(.78,1.,round_);
		// Trousers and backs have rubbed the pebbles flat and left a shine.
		float sat=back ? exp(-dot(panel*vec2(.9,1.1)-vec2(0.,-.25),panel*vec2(.9,1.1)-vec2(0.,-.25))*1.6) : exp(-dot(panel-vec2(0.,.05),panel-vec2(0.,.05))*1.7);
		float split=clamp(max(lie.b*1.5-.5*wear,hide.b*edge*smoothstep(.35,.6,far.y)*1.4-.25),0.,1.);
		split=smoothstep(.35,.62,split+.35*grain);
		ink*=.62+.62*wear+.55*grain*(1.-.6*sat);
		ink*=1.-.30*sat*smoothstep(.3,.7,far.y);
		// The colour has gone from the crest of every fold and from the rim.
		float crest=smoothstep(.55,.9,far.y+.4*edge-.15);
		ink=mix(ink,ink*1.7+vec3(.012,.011,.008),.55*crest*edge);
		ink=mix(ink,CLOTH*(.55+.8*wear),split);
		shine=mix(.46+.22*(wear-.45)+.30*grain,.33+.20*(wear-.45),sat);
		shine=mix(shine,.88,split);
		float seam=1.-smoothstep(.004,.020,abs(round_-.583)*.24);
		cavity*=lie.a;
		lying*=(.18+.5*(1.-lie.a)*2.+.35*seam)*(1.-.75*sat);
		vec3 u=(VIEW_MATRIX*MODEL_MATRIX*vec4(1.,0.,0.,0.)).xyz;
		vec3 v=(VIEW_MATRIX*MODEL_MATRIX*(back ? vec4(0.,-1.,0.,0.) : vec4(0.,0.,1.,0.))).xyz;
		NORMAL=normalize(raised(NORMAL,VERTEX,grain*(1.-.55*sat)-.30*split,.00125)-(u*slope.x+v*slope.y)*flat_on);
	} else if (kind==3) {
		// Piping cracks where it bends and goes grey where it rubs.
		float rub=smoothstep(.45,.70,wear+.5*grain);
		ink=mix(ink*(.7+.6*wear),vec3(.17,.15,.115),.55*rub);
		shine+=.25*grain;
		lying*=.4;
	} else if (kind==1) {
		metal=.72;
		ink*=.55+.6*wear+.7*grain;
		ink=mix(ink,vec3(.060,.034,.018),.5*smoothstep(.52,.72,far.y));
		metal*=1.-.6*smoothstep(.52,.72,far.y);
		shine+=.25*(wear-.4);
		lying*=.5;
	} else {
		// Moulded nylon: black once, then grey from shoes, desks and dust.
		float scuffed=smoothstep(.50,.78,wear+.55*(far.y-.45)+.25*hide.b);
		float reach=max(smoothstep(.17,.05,p.y),back ? smoothstep(.80,1.,length((p.xy-vec2(0.,.793))/vec2(.227,.153))*.82) : 0.);
		ink*=.75+.5*wear;
		ink=mix(ink,ink*1.5+vec3(.030,.028,.024),scuffed*(.25+.75*reach));
		shine=clamp(shine+.22*grain+.16*(wear-.45)+.22*scuffed,.34,.95);
		NORMAL=raised(NORMAL,VERTEX,grain,.0003);
		lying*=.75;
	}
	lying=clamp(lying*(.6+.8*far.y),0.,.8);
	ink=mix(ink,DUST,lying);
	shine=mix(shine,.94,lying);
	metal*=1.-lying;
	cavity*=.62+.38*smoothstep(.0,.18,room_position.y);
	ROOM_SURFACE(clamp(ink,vec3(0.),vec3(1.)),clamp(shine,.24,.98),metal,cavity,vec3(0.))
}
