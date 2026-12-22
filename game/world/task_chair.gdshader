shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform sampler2D vinyl : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pressure = 0.;
varying vec3 p;

void vertex() {
	p=VERTEX;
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

void fragment() {
	int kind=int(floor(UV.x));
	bool back=p.y>.62;
	vec2 xy=back ? p.xy+vec2(.18,.43)*p.z : p.xz+vec2(.17,.69)*p.y;
	vec3 relief=texture(vinyl,xy*2.93).rgb;
	vec3 ink=COLOR.rgb;
	float shine=UV.y;
	float grain=relief.x-.45;
	float wear=relief.y;
	float metal=0.;
	if (!FRONT_FACING) NORMAL=-NORMAL;
	if (kind==2 || kind==3) {
		vec2 panel=back ? (p.xy-vec2(0.,.793))/vec2(.227,.153) : (p.xz+vec2(0.,.008))/vec2(.252,.232);
		float edge=smoothstep(.783,.997,max(abs(panel.x),abs(panel.y)));
		float rub=clamp(1.72*wear-.67,0.,1.);
		float cut=relief.b*(.17+.83*edge)*(.42+rub);
		ink *= .78+.42*wear+.68*grain;
		ink=mix(ink,vec3(.46,.365,.24),cut);
		float groove=back ? abs(abs(p.x)-.132) : abs(abs(p.x)-.154);
		float face=back ? step(p.z,.246) : step(.476,p.y);
		float crease=(1.-smoothstep(.001,.006,groove))*(1.-edge)*face;
		ink*=1.-.43*crease;
		shine=clamp(shine+.33*grain+.126*wear-.178*rub+.281*cut,.273,.861);
		vec3 dx=dFdx(VERTEX);
		vec3 dy=dFdy(VERTEX);
		vec3 a=cross(dy,NORMAL);
		vec3 b=cross(NORMAL,dx);
		float det=dot(dx,a);
		float high=grain-.17*cut;
		vec3 grad=(dFdx(high)*a+dFdy(high)*b)*sign(det)/max(.000001,abs(det));
		NORMAL=normalize(NORMAL-.00125*grad);
	} else if (kind==1) {
		metal=.72;
		ink*=.79+.29*wear+grain;
		shine+=.18*wear;
	} else {
		ink*=.77+.28*wear+grain;
		shine=clamp(shine+.26*grain,.32,.98);
	}
	ROOM_SURFACE(room_linear(ink),shine,metal,.62+.38*smoothstep(.0,.18,room_position.y),vec3(0.))
}
