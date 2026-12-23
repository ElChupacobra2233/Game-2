shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never;
#define ROOM_OWN_VERTEX
#define DESK_PANES .35
#define DESK_VEIL 0.
#include "res://desk/kit_bay.gdshaderinc"
// The lid of the cassette bay, smoked acrylic. Twenty years of one cloth went
// from side to side over it, so that a lamp above draws out to one long smear
// that runs towards whoever looks.
varying vec3 local;

void vertex() {
	local = VERTEX;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	DeskTouch marks = desk_handled(local,vec3(0.,1.,0.),mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX));
	float wiped = .30+.45*marks.lines.z;
	marks.lines = vec3(1.,0.,1.)*wiped;
	marks.u = mat3(VIEW_MATRIX)*BAY_ACROSS;
	marks.v = mat3(VIEW_MATRIX)*BAY_DOWN;
	// Dirt stays where the lid is bent, and at the hinge.
	float nook = smoothstep(.86,.98,UV.y)+smoothstep(.05,.0,UV.y);
	DESK_SURFACE(vec3(.012,.010,.008),.095+.10*marks.grease,0.,1.,vec3(0.),marks,marks.dust*(.018+.05*nook),1.,0.)
	ALPHA = clamp(.40+.12*nook+.5*desk_dust,0.,.8);
}
