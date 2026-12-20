shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never;
// A hair is narrower than a pixel. Full lamp specular on a triangular
// shaft produced isolated white flashes as the dispatcher moved a finger.
// Resolve the warm reflection against the room light before blending.
uniform bool lit=true;
varying float fall;

void vertex() {
	fall=smoothstep(.011,.071,VERTEX.y);
}

void fragment() {
	vec3 yarn=COLOR.rgb;
	vec3 h=normalize(VIEW+mat3(VIEW_MATRIX)*normalize(vec3(.72,.66,-.25)));
	float shine=pow(max(.0,dot(NORMAL,h)),4.);
	float strand=clamp(.49+1.2*(.2-yarn.r),.29,.606);
	vec3 shaft=yarn*vec3(.94,.74,.69)+vec3(.043,.024,.014);
	ALBEDO=shaft*(lit?.835+.38*fall:.38);
	if(lit) ALBEDO+=vec3(.255,.184,.125)*shine*(.075+1.73*fall*fall);
	ALPHA=strand*.81;
}
