shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#define DESK_SHEET
#include "res://desk/desk_light.gdshaderinc"
uniform sampler2D form : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform sampler2D crumple : filter_linear_mipmap_anisotropic, repeat_enable;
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

// The sheet that was on top before was written on harder than this one.
float pressed(vec2 uv) {
	vec3 mark = textureLod(form,uv*vec2(.94,.98)+vec2(.075,-.275),1.).rgb;
	return smoothstep(.62,.34,mark.g);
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
	vec3 fold = texture(crumple,offset*3.3+vec2(.62,.11)).rgb;
	vec3 n = vec3(-fibre.x,0.,-fibre.y)*.107+vec3(fold.r-.498,0.,fold.g-.498)*.55;
	// Look for the edge of a dent on either side, in the lined half only.
	float lined = smoothstep(.36,.42,UV.y)*(1.-smoothstep(.62,.66,UV.y))*smoothstep(.05,.09,UV.x)*(1.-smoothstep(.70,.76,UV.x));
	if (lined>0.) {
		const vec2 STEP = vec2(.0016,.0013);
		float here = pressed(UV);
		n.x += (here-pressed(UV+vec2(STEP.x,0.)))*.16*lined;
		n.z += (here-pressed(UV+vec2(0.,STEP.y)))*.16*lined;
	}
	NORMAL = normalize(NORMAL-mat3(VIEW_MATRIX)*n);
	// The heel of the hand rests on the lower right of it all night.
	DeskTouch marks = desk_handled(vec3(offset.x*.83,0.,offset.y*.83)+.019,vec3(0.,1.,0.),mat3(VIEW_MATRIX));
	float heel = smoothstep(.115,.02,length(offset-vec2(.055,.075)));
	stock *= 1.-vec3(.10,.13,.19)*marks.grease*(.35+heel)-vec3(.05,.06,.08)*heel;
	marks.lines = vec3(0.);
	DESK_SURFACE(stock,clamp(.86+.2*fibre.z-.08*curl-.10*heel*marks.grease,.58,1.),0.,cavity,vec3(0.),marks,.003+.008*marks.dust,0.,0.)
}
