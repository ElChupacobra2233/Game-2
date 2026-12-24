shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Gas: a pale cone close to the hole, a blue veil round it, hardly a tip.
uniform float clock;
varying float up;
varying float who;

void vertex() {
	up = UV.x;
	who = UV.y;
	float t = clock*13.+who*60.;
	VERTEX.xz += NORMAL.xz*(.0012*up*up*sin(t));
	VERTEX.y *= 1.+.10*up*sin(clock*17.+who*91.)+.06*sin(clock*5.+who*31.);
}

void fragment() {
	float rim = 1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	vec3 veil = vec3(.05,.17,1.)*(.35+.9*rim)*(1.-smoothstep(.45,1.,up));
	vec3 cone = vec3(.35,.75,1.)*pow(max(0.,1.-rim),2.)*(1.-smoothstep(.25,.55,up))*.9;
	ALBEDO = veil+cone;
}
