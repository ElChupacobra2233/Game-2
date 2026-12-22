shader_type canvas_item;
render_mode unshaded;
// A county camera on its own set, brought close to the eyes. The picture has
// 288 lines and is soft along them. What is lit burns out and runs along the
// line, most of the dark is noise, and it ends where the glass does. The small
// set beside the desk shows the same, see watch/tube.gdshader.
#include "res://ui/feed_lines.gdshaderinc"
global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform float transition = 0.;
uniform bool reduced = false;
uniform bool powerless = false;
uniform float indoors = 0.;	// 1 for the camera over the desk.

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Such a chip sees red better than anybody does.
float level(vec2 uv, vec2 wide) {
	vec2 q = clamp(uv,vec2(.002),vec2(.998))-.5;
	return dot(textureLod(source,q*wide+.5,0.).rgb,vec3(.42,.48,.10));
}

void fragment() {
	// The picture is four by three, as high as the screen.
	vec2 wide = vec2(SCREEN_PIXEL_SIZE.x/SCREEN_PIXEL_SIZE.y*4./3.,1.);
	vec2 p = (SCREEN_UV-.5)/wide;
	float square = dot(p,p);
	vec2 rim = pow(abs(p)/FEED_GLASS,vec2(11.));
	float glass = pow(rim.x+rim.y,1./11.);

	vec2 uv = p*(.962+.066*square)+.5;
	float line = floor(uv.y*FEED_LINES);
	// With flashes reduced the noise is fixed to the glass, and only what the
	// camera sees moves.
	float field = reduced ? 0. : floor(TIME*24.);
	float roll = reduced ? 0. : exp(-abs(fract(TIME*.113-uv.y+.33)-.8)*92.);
	vec2 at = vec2(uv.x,(line+.5)/FEED_LINES);
	if (!reduced) at.x += (hash(vec2(line,field))-.5)*.0011+.0034*roll+.0005*sin(TIME*1.8+uv.y*13.);

	// Some six hundred dots along a line. A cheap camera sharpens what it has
	// lost, so everything bright gets a dark border and the other way round.
	vec2 dot_ = vec2(1./600.,0.);
	float centre = level(at,wide);
	float next = .5*(level(at-dot_*.9,wide)+level(at+dot_*.9,wide));
	float far = .5*(level(at-dot_*2.7,wide)+level(at+dot_*2.7,wide));
	float signal = max(.46*centre+.42*next+.12*far+.30*(next-far),0.);
	float grain = hash(floor(vec2(uv.x*760.,uv.y*FEED_LINES*2.))+vec2(3.,field*5.));
	float burn = .5*(level(at-dot_*(6.+21.*grain),wide)+level(at+dot_*(4.+16.*grain),wide));
	burn = max(burn-.30,0.)*1.5;

	// With the desk lamp out the gain goes up as far as it can, and most of what
	// it finds in the dark is itself.
	float dark = indoors*(1.-smoothstep(0.,.6,room_power.x+.05*room_power.y));
	float lum = pow(signal*mix(1.45,3.4,dark),mix(.90,.96,dark))+burn*(.30+2.2*burn);
	lum = 1.06*lum/pow(1.+lum*lum*lum,.3333);
	float snow = .55*hash(vec2(floor(uv.x*440.),line)+vec2(17.,3.)*field)+.45*grain-.5;
	lum += .020+2.*snow*(.012+mix(.040,.075,dark)*(1.-smoothstep(0.,.55,lum)));
	lum += .05*roll*(.4+grain);
	lum = mix(lum,.44*grain,reduced ? 0. : transition);
	if (powerless) lum = .016+.075*grain*(.5+.5*hash(vec2(floor(uv.x*440.),line)+vec2(17.,3.)*field));

	lum *= feed_beam(uv.y,lum);
	lum *= 1.-.52*smoothstep(.30,.74,sqrt(square));
	// Whatever burns lights up the glass in front of it.
	vec3 seen = vec3(.86,1.,.97)*max(lum,0.)+vec3(.006,.012,.012);

	// The room in the glass: the lamp over the desk, and the grease it finds.
	vec3 grime = texture(wear,p*vec2(1.33,1.)*.62+.3).rgb;
	vec2 q = (p-vec2(.31,-.33))/vec2(.17,.105);
	float lamp = clamp(room_power.x/.9,0.,1.2)*exp(-dot(q,q));
	seen += vec3(1.,.80,.52)*lamp*(.020+.050*smoothstep(.40,.78,grime.b))+vec3(.010,.012,.012)*smoothstep(.45,.75,grime.g);

	// Dark glass runs on for a little behind the bezel.
	float shown = 1.-smoothstep(.972,1.,glass);
	seen *= mix(1.,.45,smoothstep(.86,.985,glass));
	vec3 bezel = vec3(.010,.011,.011)*(1.-smoothstep(1.,1.06,glass))+vec3(.004,.005,.005);
	COLOR = vec4(mix(bezel,seen,shown),1.);
}
