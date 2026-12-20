shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform bool lit = true;
uniform bool lamp = true;
varying vec3 local;
varying vec3 surface;
varying vec3 axes;

void vertex() {
	local=VERTEX;
	axes=NORMAL;
	surface=mat3(MODEL_MATRIX)*NORMAL;
}

void fragment() {
	int part=int(floor(UV.x));
	vec3 weave=abs(axes);
	weave=weave*weave;
	vec3 grain=texture(fibers,local.xy*28.).rgb*weave.z+
		texture(fibers,local.xz*28.).rgb*weave.y+texture(fibers,local.zy*28.).rgb*weave.x-.5;
	vec3 tone=COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tone=mix(pow((tone+.055)/1.055,vec3(2.4)),tone/12.92,lessThanEqual(tone,vec3(.04045)));
	}
	float face=clamp(dot(normalize(surface),normalize(vec3(-.47,.7,-.81))),0.,1.);
	float gold=clamp(dot(normalize(surface),normalize(vec3(.66,.56,-.63))),0.,1.);
	vec2 bias=vec2(local.x+local.z*.28,local.z+local.y*.87);
	vec3 nap=texture(patina,bias*5.3).rgb;
	float rub=nap.r*.45+nap.g*.46+nap.b*.09;
	tone*=mix(1.55,1.,step(2.5,float(part)));
	SPECULAR=.22;
	ROUGHNESS=UV.y;
	if (!FRONT_FACING) NORMAL=-NORMAL;
	if (part==3) {
		METALLIC=.82;
		SPECULAR=.45;
		tone*=.99+grain.b;
		EMISSION=tone*(.14+gold*.19)*(lamp?.93:.38);
	} else if (part==4) {
		SPECULAR=.3;
		tone*=.8+.38*grain.b;
	} else {
		float high=part==2 ? grain.b : grain.g;
		vec3 dx=dFdx(VERTEX);
		vec3 dy=dFdy(VERTEX);
		vec3 u=cross(dy,NORMAL);
		vec3 v=cross(NORMAL,dx);
		float det=dot(dx,u);
		vec3 grad=sign(det)*(u*dFdx(high)+v*dFdy(high));
		NORMAL=normalize(max(abs(det),.000000001)*NORMAL-.00036*grad);
		tone*=.69+.5*high+.12*grain.r+.63*rub;
		tone*=.63+.47*face+.17*gold;
		if(part==0) {
			float gap=smoothstep(.0,.23,abs(local.x));
			float knee=smoothstep(.0,.31,-local.z);
			float shade=smoothstep(.38,.59,local.y);
			tone*=mix(.61,1.29,shade)*mix(.43,.98,gap+.56*knee);
		}
		vec3 glow=vec3(.035,.042,.045);
		if(lit) glow+=vec3(.083,.085,.084)+vec3(.145,.113,.086)*face;
		if(lamp) glow+=vec3(.225,.129,.044)*gold;
		EMISSION=tone*glow;
	}
	ALBEDO=tone;
}
