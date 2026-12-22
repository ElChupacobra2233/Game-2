shader_type canvas_item;
render_mode unshaded;
// A blunt red pencil on a page. The wax lies on the tooth of the stock, skips
// its hollows and drags in streaks along the way of the hand.
// UV is the way along and across the line in sizes of the writing. The colour
// carries the seed, the distance to the nearer end, the width and the force.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform bool plate = false;	// Only how thick it lies, for a page in the room.
varying vec4 hand;

void vertex() {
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
	float held = body*smoothstep(.22,.80,bite);
	vec3 wax = mix(vec3(.800,.235,.180),vec3(.560,.080,.075),clamp(bite,0.,1.));
	COLOR = plate ? vec4(1.,0.,0.,held*clamp(.55+.45*bite,0.,1.)) : vec4(wax,held*.94);
}
