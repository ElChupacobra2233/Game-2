shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// The operator's own coat and trousers. UV.x names the part: cloth, cuffs,
// then metal and leather.
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 axes;

void vertex() {
	local = VERTEX;
	axes = NORMAL;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	int part = int(floor(UV.x));
	vec3 weave = abs(axes);
	weave = weave*weave;
	vec3 grain = texture(fibers,local.xy*28.).rgb*weave.z+
		texture(fibers,local.xz*28.).rgb*weave.y+texture(fibers,local.zy*28.).rgb*weave.x-.5;
	vec3 tone = COLOR.rgb;
	vec2 bias = vec2(local.x+local.z*.28,local.z+local.y*.87);
	vec3 nap = texture(patina,bias*5.3).rgb;
	float rub = nap.r*.45+nap.g*.46+nap.b*.09;
	float metal = 0.;
	float cavity = 1.;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (part==3) {
		metal = .82;
		tone *= .99+grain.b;
	} else if (part==4) {
		tone *= .8+.38*grain.b;
	} else {
		tone *= 1.25;
		float high = part==2 ? grain.b : grain.g;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 u = cross(dy,NORMAL);
		vec3 v = cross(NORMAL,dx);
		float det = dot(dx,u);
		vec3 grad = sign(det)*(u*dFdx(high)+v*dFdy(high));
		NORMAL = normalize(max(abs(det),.000000001)*NORMAL-.00036*grad);
		tone *= .69+.5*high+.12*grain.r+.63*rub;
		if (part==0) {
			// The coat closes over the lap and shades itself there.
			float gap = smoothstep(.0,.23,abs(local.x));
			float knee = smoothstep(.0,.31,-local.z);
			cavity = mix(.45,1.,smoothstep(.38,.59,local.y))*mix(.35,1.,min(1.,gap+.56*knee));
		}
	}
	ROOM_SURFACE(room_linear(tone),UV.y,metal,cavity,vec3(0.))
}
