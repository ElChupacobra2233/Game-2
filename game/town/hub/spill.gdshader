shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Lamplight from the line room on the tiles of the hall. u runs from the hall to
// the sill, v along the wall. It opens like a fan and frays at its edges.
uniform vec3 warm : source_color = vec3(1.,.55,.22);
uniform float level = .085;
varying vec3 at;

void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }

void fragment() {
	float away = max(0.,.895-at.x);
	float side = at.z-5.33-away*.34;
	float open = .115+away*.24;
	float soft = .012+away*.20;
	float lit = smoothstep(open+soft,open-soft,abs(side))/(1.+3.2*away+5.*away*away);
	lit *= smoothstep(1.25,.55,away);
	// The joints between the tiles lie deeper and stay darker.
	ALBEDO = warm*level*lit;
}
