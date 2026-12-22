shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform sampler2D form : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform vec2 point;
uniform vec2 shaft;
uniform bool parked=true;
uniform bool on_loan=false;
varying vec2 offset;

void vertex() {
	offset = VERTEX.xz;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec3 fibre = texture(rag,offset*12.1).rgb-.5;
	vec3 stock = room_linear(texture(form,UV).rgb)*vec3(.80,.78,.73);
	// Dull cotton stock. The upper sheet is cleaner towards the pad and
	// darkened along the two edges that are handled on every shift.
	float edge = smoothstep(.055,.125,abs(offset.y));
	float margin = smoothstep(.082,.104,abs(offset.x));
	float curl = .69*margin+.31*edge;
	stock *= 1.+.30*fibre.z-.10*edge-.09*margin;
	stock *= mix(vec3(1.),vec3(1.,.94,.82),curl);
	float cavity = 1.;
	// The pencil in its clip. Only the CAM 03 transmission may borrow it.
	if (parked && !(on_loan && (CAMERA_VISIBLE_LAYERS & 16u)!=0u)) {
		vec2 d = offset-point;
		float t = clamp(dot(d,shaft),.01,.156);
		cavity = .42+.58*smoothstep(.001,.011,length(d-t*shaft));
	}
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(fibre.x,.0,fibre.y)*.107);
	ROOM_SURFACE(stock,clamp(.86+.2*fibre.z-.08*curl,.62,1.),0.,cavity,vec3(0.))
}
