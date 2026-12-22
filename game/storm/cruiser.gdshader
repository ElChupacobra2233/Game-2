shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Vega's car on the road behind the lot, all of it in one draw. UV2.x tells what
// a face belongs to, in eighths (tools/storm/car_patrol.py). She is lit by the
// lamp on the post as she goes by, and by the lamps she carries.
#include "res://storm/car_wet.gdshaderinc"
#include "res://storm/car_road.gdshaderinc"
uniform vec2 rotor;	// Red and blue on the roof, 0 to 1.

const float HUB = .343;
varying flat float kind;

void vertex() {
	kind = floor(UV2.x*8.+.5);
	if (kind>6.5) {
		// Straight from where she is, so that a seek finds them turned right.
		float turned = MODEL_MATRIX[3].x/.345;
		float axle = VERTEX.z>0. ? 1.448 : -1.474;
		mat2 spin = mat2(vec2(cos(turned),-sin(turned)),vec2(sin(turned),cos(turned)));
		VERTEX.yz = spin*(VERTEX.yz-vec2(HUB,axle))+vec2(HUB,axle);
		NORMAL.yz = spin*NORMAL.yz;
		TANGENT.yz = spin*TANGENT.yz;
		BINORMAL.yz = spin*BINORMAL.yz;
	}
	CAR_VERTEX
	car_lit = vec4(1.);		// It is on the move. Nothing is known of its shadows.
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
	vec3 at = car_still;
	vec3 side = car_side;
	vec3 seen;
	if (kind==1.) {
		// Two panes, and between them only the light from the far side.
		vec3 past = p-v*24.;
		seen = night_air(p,past,vec3(0.))*.42+car_finish(p,flat_,flat_,v,vec3(.0015),.08,0.,.9,car_lit,.6,0.);
	} else if (kind==2.) {
		seen = ROAD_TAIL*(1.6+7.*exp(-dot(at.xy-vec2(sign(at.x)*.80,.71),at.xy-vec2(sign(at.x)*.80,.71))/.007))*mix(.4,1.2,paint.r);
	} else if (kind==3.) {
		seen = vec3(1.,.36,.05)*1.7*mix(.4,1.2,paint.g);
	} else if (kind==4.) {
		seen = ROAD_HEAD*(9.*mix(.5,1.2,paint.g));
	} else if (kind==5. || kind==6.) {
		// The mirror behind the glass comes round.
		float now = kind==5. ? rotor.x : rotor.y;
		vec3 dye = kind==5. ? ROAD_RED : ROAD_BLUE;
		float hot = exp(-dot(at.xy-vec2(sign(at.x)*.40,1.514),at.xy-vec2(sign(at.x)*.40,1.514))/.012);
		seen = dye*((.10+.90*now)*(1.1+5.*hot)*mix(.6,1.2,paint.g+paint.r));
		seen += car_finish(p,flat_,n,v,paint*.3,.12,0.,open,car_lit,.8,0.);
	} else {
		seen = car_finish(p,flat_,n,v,paint,coat.a,UV2.y,open,car_lit,1.,1.);
		// What her own lamps throw on her roof, her trunk and the water round her.
		vec3 up = vec3(0.,1.514,-.257)-at;
		float far = dot(up,up)+.02;
		vec3 spill = (ROAD_RED*rotor.x+ROAD_BLUE*rotor.y)*(max(0.,dot(side,up)/sqrt(far))*open*.30/far);
		vec3 back = vec3(sign(at.x)*.80,.71,-2.60)-at;
		far = dot(back,back)+.02;
		spill += ROAD_TAIL*((1.-smoothstep(-2.5,-2.3,at.z))*max(0.,dot(side,back)/sqrt(far))*.10/far);
		seen += spill*(paint/NIGHT_PI+.02);
	}
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
