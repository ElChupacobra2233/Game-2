shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://desk/resin_light.gdshaderinc"

uniform sampler2D logos : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform bool red = false;
uniform bool mains = true;
uniform bool lamp = true;
varying vec3 world;
varying vec2 local;
varying float pad;

void vertex() {
	pad = smoothstep(.51,.85,NORMAL.y);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	local = (VERTEX.xz + vec2(.21,-.77)*VERTEX.y)*6.8;
}

void fragment() {
	vec4 polish = texture(wear,local);
	float crown = smoothstep(.421,.82,COLOR.r);
	// The second shot of plastic sits only on the upper mould. Never
	// extrude the neighbouring legend down a tall cap's drafted wall.
	vec3 plastic = red ? vec3(.815,.727,.587) : vec3(.672,.594,.468);
	vec3 dye = mix(plastic,texture(logos,UV).rgb,pad)*(COLOR.rgb*.77+.23);
	float soil = smoothstep(.43,.68,polish.r);
	vec3 tint = mix(vec3(.86,.807,.703),vec3(.995,.978,.967),pad);
	ALBEDO = dye*tint*(red?.859:.813)*(.785+.301*polish.g-.265*soil);
	float rough = .356+.178*polish.b-.081*crown+.076*soil;
	ROUGHNESS = rough;
	SPECULAR = .384;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 sheen = reflected_station(world,ray,dot(VIEW,NORMAL),.292,lamp,mains);
	float pickup = red ? mix(1.22,.424,pad) : mix(.779,.401,pad);
	EMISSION = ALBEDO*station_bounce(lamp,mains)*pickup+sheen*(.025+.077*crown);
}
