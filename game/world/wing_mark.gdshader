shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
// The corners that show which place on the board is chosen: a line of light with
// a little bloom, as wide in every size of frame.
uniform vec4 ember = vec4(1.,.7,.2,1.);
uniform float energy = .7;

const float LINE = .0021;

void fragment() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	vec2 p = abs(UV-.5)*size*1.2;
	vec2 half_ = size*.5-LINE;
	vec2 q = p-half_;
	// Two legs that meet in the corner, each cut to a length.
	float across = max(abs(q.x),max(half_.y-.024-p.y,p.y-half_.y));
	float along = max(abs(q.y),max(half_.x-.030-p.x,p.x-half_.x));
	float off = min(across,along);
	float wide = max(LINE*.5,.5*fwidth(p.x));
	float core = 1.-smoothstep(wide*.5,wide*1.6,off);
	ALBEDO = ember.rgb*energy*(core+.16*exp(-max(off,0.)/.0050));
}
