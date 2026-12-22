shader_type spatial;
render_mode cull_disabled;
#define DESK_SHEET
#include "res://desk/desk_light.gdshaderinc"
uniform sampler2D ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crumple : filter_linear_mipmap_anisotropic, repeat_enable;

// Printed forms and slips. The vertex carries the tint of the stock with its
// contact, the mesh its folds and curls; what a hand has done is in here.
void fragment() {
	vec3 p = room_position;
	vec3 print = texture(ink,UV).rgb;
	float side = 1.-smoothstep(.35,.7,abs(room_normal.y));
	// The cut edge of a pile, one streak to a few sheets.
	float along = abs(room_normal.x)>abs(room_normal.z) ? p.z : p.x;
	float leaves = texture(rag,vec2(along*1.7,p.y*61.)).r+texture(rag,vec2(along*.6+.3,p.y*147.)).g-1.;

	vec3 fibre = texture(rag,p.xz*12.1).rgb-.5;
	vec2 at = vec2(p.x*.89-p.z*.45,p.x*.45+p.z*.89)*4.1667+floor(p.x*7.)*.37;
	vec3 fold = texture(crumple,at).rgb;
	vec2 slope = vec2((fold.r-.498)*.89+(fold.g-.498)*.45,(fold.g-.498)*.89-(fold.r-.498)*.45);
	DeskTouch marks = desk_handled(vec3(p.z,0.,p.x)+.041,vec3(0.,1.,0.),mat3(VIEW_MATRIX));

	vec3 base = room_linear(print)*vec3(.84,.81,.75)*clamp(COLOR.rgb,0.,1.);
	base *= 1.+.26*fibre.z*(1.-side)+.9*leaves*side;
	// Skin leaves paper a little clear, and ink cracks where it was folded.
	base *= 1.-vec3(.10,.13,.19)*marks.grease;
	base = mix(base,vec3(.60,.53,.41),.35*fold.b);
	NORMAL = normalize(NORMAL-mat3(VIEW_MATRIX)*(vec3(slope.x,0.,slope.y)*.62+vec3(fibre.x,0.,fibre.y)*.10)*(1.-side));
	marks.lines = vec3(0.);
	DESK_SURFACE(base,clamp(.84+.2*fibre.z-.10*marks.grease,.55,1.),0.,1.-.25*side,vec3(0.),marks,.004+.010*marks.dust,0.,.0)
}
