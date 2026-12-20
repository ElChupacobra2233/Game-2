shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D vinyl : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pressure = 0.;
uniform bool lit = true;
varying vec3 p;

varying vec3 room;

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
	room=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	int kind=int(floor(UV.x));
	bool back=p.y>.62;
	vec2 xy=back ? p.xy+vec2(.18,.43)*p.z : p.xz+vec2(.17,.69)*p.y;
	vec3 relief=texture(vinyl,xy*2.93).rgb;
	vec3 ink=COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		ink=mix(pow((ink+.055)/1.055,vec3(2.4)),ink/12.92,lessThanEqual(ink,vec3(.04045)));
	}
	float shine=UV.y;
	float grain=relief.x-.45;
	float wear=relief.y;
	float spec=.37;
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
		if (!FRONT_FACING) NORMAL=-NORMAL;
		vec3 dx=dFdx(VERTEX);
		vec3 dy=dFdy(VERTEX);
		vec3 a=cross(dy,NORMAL);
		vec3 b=cross(NORMAL,dx);
		float det=dot(dx,a);
		float high=grain-.17*cut;
		vec3 grad=(dFdx(high)*a+dFdy(high)*b)*sign(det)/max(.000001,abs(det));
		NORMAL=normalize(NORMAL-.00125*grad);
		spec=.47;
	} else if (kind==1) {
		METALLIC=.693;
		ink*=.79+.29*wear+grain;
		shine+=.18*wear;
	} else {
		ink*=.77+.28*wear+grain;
		shine=clamp(shine+.26*grain,.32,.98);
		if(kind==5) spec=.158;
	}
	// Broad, broken highlights on rounded hardware from the windows
	// and the high fluorescent. No additional lights or reflection pass.
	vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
	float depth=max(.034,-r.z);
	vec2 aperture=room.xy+(-room.z-1.7)*(-r.xy/depth);
	float bay=(1.-smoothstep(.9,1.79,abs(aperture.x+.46))) *
			(1.-smoothstep(.44,.83,abs(aperture.y-1.48)))*step(0.,-r.z);
	float edge=pow(1.-abs(dot(VIEW,NORMAL)),3.);
	float ceiling=(r.y-.761)*6.;
	float high=lit ? exp(-ceiling*ceiling) : 0.;
	float metal=kind==1 ? 1. : .0;
	float base=smoothstep(.0,.18,room.y);
	float surface=.73+.27*base;
	float reflected=(.041+.31*metal+.081*edge)*(.6+.87*wear);
	EMISSION=surface*reflected*(vec3(.44,.67,.83)*bay+vec3(.71,.75,.71)*high);
	// The west light reaches the edge of the seat and the rolled
	// corner of the back, even after losing the overhead circuit.
	vec3 n=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	vec2 west=room.zy+(room.x+3.7)*(r.zy/max(.034,-r.x));
	float side=(1.-smoothstep(.61,1.89,abs(west.x-.24))) *
			(1.-smoothstep(.32,1.17,abs(west.y-1.69)))*step(0.,-r.x);
	float skim=smoothstep(-.09,.77,dot(n,vec3(-.90,.342,-.263)));
	float soft=(.024+.103*skim+.041*edge)*smoothstep(.2,.81,room.y);
	EMISSION+=surface*(.039+.092*metal)*ink;
	EMISSION+=vec3(.62,.826,.944)*(soft*ink+.835*reflected*side);
	ALBEDO=ink*surface;
	SPECULAR=spec;
	ROUGHNESS=shine;
}
