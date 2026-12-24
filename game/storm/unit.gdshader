shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The radio truck: fleet enamel gone chalky, pitted chrome, rubber, and lamps
// that nobody will switch on again tonight (tools/storm/car_truck.py).
#include "res://storm/car_wet.gdshaderinc"
uniform int part;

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
	vec3 seen;
	if (part==1) {
		seen = car_finish(p,flat_,flat_,v,vec3(.0015),.08,0.,.9,car_lit,.4,0.);
	} else if (part==2) {
		// A silvered dish behind ribbed glass. It gathers the yard upside down: sky
		// at its foot, the dark lot under its brow, and the ribs draw it apart.
		vec2 d = UV2*2.-1.;
		vec3 dish = normalize(flat_-car_right*(d.x*1.05+slope.x*.8)-car_up*(d.y*.75));
		vec3 deep = car_round(p,reflect(-v,dish))*.66;
		deep += car_gloss(p,dish,v,.22,vec3(.62),car_lit);
		seen = deep*paint*mix(1.,.35,smoothstep(.72,1.05,max(abs(d.x),abs(d.y))));
		seen += car_finish(p,flat_,n,v,paint*.02,.07,0.,open,car_lit,.7,.6);
	} else if (part==3) {
		// Amber and red plastic with prisms in it.
		seen = car_finish(p,flat_,n,v,paint*.30,.12,0.,open,car_lit,.8,.6);
		seen += paint*car_round(p,normalize(-v+vec3(0.,.3,0.)))*.30;
		seen += paint*night_beaded(p,normalize(mix(flat_,n,.5)),v)*.16;
		// A small bulb behind the prisms.
		seen += paint*parked*step(car_still.y,1.5)*(1.1+2.*pow(max(0.,dot(flat_,v)),3.))*(.6+.8*form.b);
	} else {
		seen = car_finish(p,flat_,n,v,paint,coat.a,UV2.y,open,car_lit,1.,1.);
		seen += paint*night_beaded(p,normalize(mix(flat_,n,.4)),v)*(form.a*1.55);
	}
	ALBEDO = night_film_grain(night_air(night_eye,p,car_dim(seen)),FRAGCOORD.xy);
}
