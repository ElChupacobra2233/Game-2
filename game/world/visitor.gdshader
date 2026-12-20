shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://world/room_shading.gdshaderinc"

uniform sampler2D twill : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scuffs : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	int finish = int(floor(UV.x));
	vec3 dye = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		dye = mix(pow((dye+.055)/1.055,vec3(2.4)),dye/12.92,lessThanEqual(dye,vec3(.04045)));
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float incidence = clamp(dot(NORMAL,VIEW),0.,1.);
	float rim = pow(1.-incidence,3.);
	vec3 field = texture(twill,UV2*6.61).rgb;
	vec3 wear = texture(scuffs,UV2*2.94).rgb;
	float brightness = UV.y;
	float polish = .31;
	if (finish==2 || finish==3) {
		float weave = field.r-.431;
		float fade = field.b-.44;
		dye *= clamp(.918+.43*weave+.232*fade-.083*wear.g,.711,1.13);
		dye=mix(dye,vec3(dot(dye,vec3(.32,.48,.2))),.24);
		NORMAL = finish_normal(NORMAL,VERTEX,field.ggg,.00032);
		brightness += .237*weave-.23*fade;
		polish = .231;
	} else if (finish==1) {
		METALLIC=.648;
		dye *= .72+.39*wear.y+.22*wear.r;
		brightness += .29*wear.g;
	} else {
		dye *= .68+.47*wear.r+.23*wear.y;
		brightness += .26*(wear.g-.42);
		if (finish==5) polish=.13;
	}
	float shade = room_occlusion(normalize(room_normal))*mix(.61,1.,smoothstep(0.,.22,room_position.y));
	// The edge of the old wool picks up the west bank. Metal flashes
	// briefly at the same angle but the back must stay dark from the door.
	float west = .5-.5*room_normal.x;
	float edge = (finish==2||finish==3) ? .024+.019*west : .014;
	EMISSION = shade*(.053*dye+vec3(.56,.76,.85)*edge*rim);
	ALBEDO = dye*shade;
	ROUGHNESS = clamp(brightness,.27,.99);
	SPECULAR = polish;
}
