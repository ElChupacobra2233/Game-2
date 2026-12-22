shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The reserve car in the flood. One pair of sheets (tools/storm/car_sedan.py)
// serves the paint, the trim and the lenses, and part tells which one it is.
#include "res://storm/car_wet.gdshaderinc"
uniform int part;
uniform float beam = 0.;	// How far her head lamps have come up.

const vec3 STOP = vec3(.820,.710,-2.528);
const vec3 RED = vec3(1.,.0135,.0032);

void vertex() {
	CAR_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = NIGHT_NORMAL;
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float open = COLOR.a*mix(.22,1.,form.b);
	vec2 slope = form.xy*2.-1.;
	vec3 n = normalize(flat_+car_right*slope.x+car_up*slope.y);
	vec3 at = vec3(abs(car_still.x),car_still.yz);
	vec3 seen;
	if (part==1) {
		// Her glass as the flood shows it.
		seen = car_finish(p,flat_,flat_,v,vec3(.0015),.08,0.,.9,car_lit,.4,0.);
	} else if (part==2) {
		// Two bulbs to a side behind pressed red plastic. The outer one is the
		// newer of the two.
		vec2 d = at.xy-STOP.xy;
		vec2 e = d+vec2(.190,.004);
		float hot = exp(-dot(d,d)/.0019)+.42*exp(-dot(e,e)/.0016);
		float wide = exp(-dot(d*vec2(.72,1.),d*vec2(.72,1.))/.0088)+.55*exp(-dot(e,e)/.0080);
		float cells = paint.r;
		seen = RED*(.13+1.15*wide+10.*hot)*mix(.35,1.25,cells);
		seen += car_finish(p,flat_,n,v,vec3(.10,.004,.003)*cells,.10,0.,open,car_lit,.8,0.);
	} else if (part==3) {
		float cells = paint.g;
		vec2 d = vec2(at.z-2.30,at.y-.652);
		seen = vec3(1.,.30,.022)*(.16+1.25*exp(-dot(d,d)/.006))*mix(.4,1.2,cells);
		seen += car_finish(p,flat_,n,v,vec3(.30,.085,.010)*cells,.10,0.,open,car_lit,.8,0.);
		seen += vec3(1.,.96,.88)*(beam*.9*cells);
	} else if (part==4) {
		// A dead lamp is a dish of grey light behind ribs.
		vec3 dish = car_round(p,reflect(-v,normalize(flat_-car_right*(fract((at.x-.40)/.40)*2.-1.)*.9+car_up*.25)));
		seen = dish*.55*paint+car_finish(p,flat_,n,v,vec3(.02),.08,0.,open,car_lit,.8,0.);
		seen += vec3(1.,.95,.86)*(beam*14.*mix(.4,1.2,paint.g));
	} else if (part==5) {
		// The beacons are off. What light there is goes in and comes out dyed, but
		// for where the lamps and their mirrors stand in its way.
		float works = smoothstep(.30,.62,abs(fract(car_still.x/.205+.31)*2.-1.));
		seen = car_finish(p,flat_,n,v,paint*.30,.12,0.,open,car_lit,.8,0.);
		seen += paint*car_round(p,normalize(-v+vec3(0.,.25,0.)))*mix(.07,.30,works);
	} else {
		seen = car_finish(p,flat_,n,v,paint,coat.a,UV2.y,open,car_lit,1.,1.);
		// The tail lamps reach the bumper, the pocket of the plate and the rain on both.
		vec3 way = vec3(STOP.x,STOP.y,-2.60)-at;
		float far = dot(way,way)+.004;
		float back = (1.-smoothstep(-2.52,-2.35,car_still.z));
		seen += RED*(back*open*.030/far)*(paint+.02)*max(.12,dot(car_side*vec3(sign(car_still.x),1.,1.),way/sqrt(far)));
	}
	ALBEDO = night_film_grain(night_air(night_eye,p,car_dim(seen)),FRAGCOORD.xy);
}
