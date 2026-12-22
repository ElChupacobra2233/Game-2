shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, fog_disabled;
// The first print inside the south door runs on over whatever lies there. Paper
// takes the water up: it darkens under the whole sole, dries with a brown edge,
// and keeps the mud in the grain. The place and turn of the print are those of
// _trail() in station.gd, so that it meets the half that is on the tiles.
uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stands = vec3(.1049,7.477,-.0424);	// Place on the floor, and turn.
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 off = at.xz-stands.xy;
	float s = sin(stands.z), c = cos(stands.z);
	vec2 uv = vec2(c*off.x-s*off.y,s*off.x+c*off.y)/vec2(.31,.62)+.5;
	vec4 mark = texture(treads,(vec2(1.,0.)+clamp(uv,.002,.998))*.5);
	float edge = (mark.g*2.-1.)*.016;
	float soaked = smoothstep(-.0105,-.0085,edge);
	float tide = soaked*smoothstep(-.0050,-.0095,edge);
	float mud = mark.r;
	ALBEDO = mix(vec3(.17,.125,.080),vec3(.040,.029,.021),mud);
	ROUGHNESS = mix(.62,.42,soaked);
	SPECULAR = .4;
	ALPHA = clamp(max(mud*.80,soaked*.20+tide*.20),0.,1.);
}
