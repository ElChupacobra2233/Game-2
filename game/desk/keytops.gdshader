shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

uniform sampler2D logos : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform bool red = false;
varying vec2 local;
varying float pad;

void vertex() {
	pad = smoothstep(.51,.85,NORMAL.y);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local = (VERTEX.xz + vec2(.21,-.77)*VERTEX.y)*6.8;
}

void fragment() {
	vec4 polish = texture(wear,local);
	float crown = smoothstep(.421,.82,COLOR.r);
	// The second shot of plastic sits only on the upper mould. Never extrude
	// the neighbouring legend down a tall cap's drafted wall.
	vec3 plastic = red ? vec3(.815,.727,.587) : vec3(.672,.594,.468);
	vec3 dye = mix(plastic,texture(logos,UV).rgb,pad)*(COLOR.rgb*.77+.23);
	float soil = smoothstep(.43,.68,polish.r);
	dye *= mix(vec3(.86,.807,.703),vec3(.995,.978,.967),pad)*(red?.94:.90)*(.84+.26*polish.g-.22*soil);
	// Fingers polish the crown and leave a grey film around the legend.
	float rough = .47+.16*polish.b-.17*crown+.12*soil;
	ROOM_SURFACE(room_linear(dye),rough,0.,mix(.55,1.,max(pad,crown)),vec3(0.))
}
