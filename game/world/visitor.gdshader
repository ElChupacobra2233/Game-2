shader_type spatial;
render_mode cull_disabled;
#include "res://world/room_light.gdshaderinc"

uniform sampler2D twill : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scuffs : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 woven(vec3 normal, vec3 vertex, float height, float relief) {
	vec3 sx = dFdx(vertex), sy = dFdy(vertex);
	vec3 rx = cross(sy,normal), ry = cross(normal,sx);
	float det = dot(sx,rx);
	vec3 grad = (dFdx(height)*rx+dFdy(height)*ry)*sign(det)*relief/max(abs(det),1e-9);
	return normalize(normal-grad/(1.+length(grad)*3.8));
}

// The waiting chair. UV.x names wool, its welt, metal and the glides.
void fragment() {
	int finish = int(floor(UV.x));
	vec3 dye = COLOR.rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 field = texture(twill,UV2*6.61).rgb;
	vec3 wear = texture(scuffs,UV2*2.94).rgb;
	float rough = UV.y;
	float metal = 0.;
	if (finish==2 || finish==3) {
		float weave = field.r-.431;
		float fade = field.b-.44;
		dye *= clamp(.918+.43*weave+.232*fade-.083*wear.g,.711,1.13);
		dye = mix(dye,vec3(dot(dye,vec3(.32,.48,.2))),.24);
		NORMAL = woven(NORMAL,VERTEX,field.g,.00032);
		rough += .237*weave-.23*fade;
	} else if (finish==1) {
		metal = .7;
		dye *= .72+.39*wear.y+.22*wear.r;
		rough += .29*wear.g;
	} else {
		dye *= .68+.47*wear.r+.23*wear.y;
		rough += .26*(wear.g-.42);
	}
	ROOM_SURFACE(room_linear(dye),clamp(rough,.27,.99),metal,mix(.7,1.,smoothstep(0.,.22,room_position.y)),vec3(0.))
}
