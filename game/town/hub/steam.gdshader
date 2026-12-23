shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Steam over a cup somebody has only just set down. It turns towards whoever looks.
uniform float strength = .055;

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec3 to = normalize(CAMERA_POSITION_WORLD-m[3].xyz);
	vec3 side = normalize(cross(vec3(0.,1.,0.),to));
	VERTEX = (inverse(m)*vec4(m[3].xyz+side*VERTEX.x+vec3(0.,VERTEX.y,0.),1.)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5453); }
float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}

void fragment() {
	float up = 1.-UV.y;
	float x = UV.x-.5+.16*up*sin(up*5.-TIME*.9)+.10*(cloud(vec2(up*3.-TIME*.5,7.))-.5);
	float wisp = cloud(vec2(x*9.,up*3.2-TIME*.42))*cloud(vec2(x*17.+3.,up*6.-TIME*.7));
	float body = exp(-pow(x/(.09+.16*up),2.))*smoothstep(0.,.12,up)*smoothstep(1.,.35,up);
	ALBEDO = vec3(.78,.80,.80);
	ALPHA = body*wisp*strength*4.;
}
