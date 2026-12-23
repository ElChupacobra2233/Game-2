// What the smoked glass of the two displays holds: the room behind whoever stands
// before the board. Next to nothing of it comes back through the filter and the
// dust, only the open door: the hall is grey in it, and the coat that hangs on the
// far side of the hall is a dark drop. The panes have sagged in their frames and
// show the doorway small, a different piece of it for every place to stand.
//
// Places on the glass are metres from the middle of the board, x to the right.
uniform float leaf_edge = 6.;	// Where the free edge of the door cuts off the doorway, seen from the board.

const vec2 GLASS_SCALE = vec2(18.5,28.5);		// Metres of the room to one of the glass.
const vec2 GLASS_EYE = vec2(6.010,1.460);		// Whoever works the board has her eyes here.
const vec4 GLASS_DOOR = vec4(5.180,0.,6.080,2.150);

float glass_within(float x, float a, float b, float soft) {
	return smoothstep(a-soft,a+soft,x)*smoothstep(b+soft,b-soft,x);
}

vec3 glass_holds(vec2 at, vec2 door, vec3 eye) {
	vec2 stray = clamp(eye.zy-GLASS_EYE,vec2(-1.6),vec2(1.6))*vec2(.030,.016);
	vec2 wall = vec2(5.630,1.130)+(at-door-stray)*GLASS_SCALE;
	float edge = min(GLASS_DOOR.z,leaf_edge);
	float open = glass_within(wall.x,GLASS_DOOR.x,edge,.105)*glass_within(wall.y,GLASS_DOOR.y,GLASS_DOOR.w,.150);
	// It hangs from a peg and is wider at the hem.
	float down = 1.590-wall.y;
	float wide = .125*sqrt(smoothstep(-.03,.50,down));
	float coat = smoothstep(wide+.070,wide-.070,abs(wall.x-5.800-.012*down))*glass_within(down,.02,.800,.075);
	float hall = open*mix(.72,1.,smoothstep(.2,1.5,wall.y))*(1.-.97*coat);
	// The wall round it is lit by the tubes above the paint line, and the leaf keeps
	// the light from what is behind it.
	float lit = mix(.60,1.,smoothstep(1.15,1.55,wall.y))*(.55+.45*room_bell((wall.x-4.6)/1.5));
	lit *= 1.-.40*glass_within(wall.x,edge,GLASS_DOOR.z+.10,.09)*smoothstep(2.25,2.0,wall.y);
	float lamps = sqrt(clamp(wing_power.x/30.,0.,1.));
	return vec3(.0062,.0062,.0058)*(.4+.6*lamps)+vec3(.0034,.0034,.0030)*lit*(1.-open)*lamps
			+vec3(.0098,.0102,.0101)*hall*sqrt(clamp(wing_power.w/.0865,0.,5.));
}

// Dust that has settled on the lower lip of the frame and crept up the pane, and a
// thinner film in its corners. at is measured from the foot of the glass.
float glass_dust(vec2 at, float high, vec4 pores) {
	float up = at.y;
	return clamp((.75+.6*pores.z)*exp(-up/.0042)+(.22+.25*pores.z)*exp(-up/.016)+.10*exp(-(high-up)/.005),0.,1.);
}

// Cells that are not lit stand grey in the dark, five dots by seven, letters being
// their places in characters. Too far off to tell the dots apart, each is one grey.
float glass_unlit(vec2 letters) {
	vec2 wide = fwidth(letters)*vec2(6.,8.);
	vec2 at = fract(letters)*vec2(6.,8.);
	float fine = 1.-smoothstep(.16,.42,max(wide.x,wide.y));
	return mix(.42,smoothstep(.52,.30,length(fract(at)-.5)),fine)*step(at.x,5.)*step(at.y,7.);
}

// The pane in the header has the lamps right over it. A newer one, clearer than the
// other and wiped more often, or it would be the brightest thing up there.
vec3 glass_body(float up, float unlit, inout float dust) {
	float clear = up>.3 ? .16 : 1.;
	dust *= mix(.32,1.,step(.9,clear));
	return mix((vec3(.0060,.0058,.0052)+.0080*unlit)*clear,vec3(.120,.108,.086),clamp(dust,0.,.85));
}
