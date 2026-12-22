shader_type canvas_item;
render_mode unshaded, blend_mul, skip_vertex_transform;
// The blunt red pencil of game/duty/wax.gdshader on the open leaves of the log.
// UV is the way along and across the line in sizes of the writing. The colour
// carries the seed, the distance to the nearer end, the width and the force.
#include "res://ui/book.gdshaderinc"
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec3 layout = vec3(0.,0.,1.);
uniform vec2 view = vec2(-4000.,4000.);
uniform float slip = 0.;
varying vec2 flat_at;
varying vec4 hand;

void vertex() {
	flat_at = ((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-layout.xy)/layout.z+vec2(0.,slip);
	VERTEX = layout.xy+open_of(flat_at)*layout.z;
	hand = COLOR;
}

void fragment() {
	float wide = hand.b*.2;
	vec2 p = vec2(UV.x,UV.y*wide)+hand.r*vec2(17.3,9.1);
	float tooth = texture(relief,p*.11).b*.6+texture(relief,p*.047+.31).b*.4;
	float drag = texture(relief,p*vec2(.019,.23)).b;
	float round_end = max(0.,1.-hand.g/(wide*1.2));
	float lane = length(vec2(round_end,UV.y));
	float body = 1.-smoothstep(.70,1.18,lane+(tooth-.5)*1.1);
	float bite = hand.a+(.5-tooth)*2.1+(drag-.5)*1.3-.10*lane;
	float held = body*smoothstep(.22,.80,bite)*.94*step(view.x,flat_at.y)*step(flat_at.y,view.y);
	vec3 wax = mix(vec3(.940,.270,.215),vec3(.700,.110,.100),clamp(bite,0.,1.));
	COLOR = vec4(mix(vec3(1.),wax,held),1.);
}
