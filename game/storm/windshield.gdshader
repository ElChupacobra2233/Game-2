shader_type spatial;
render_mode unshaded, cull_back, blend_premul_alpha, depth_draw_never, fog_disabled;
// The panes of the vehicles. They mirror the sky and the lamps, the rain stands
// on them, and behind them it is dark.
#include "res://storm/car_wet.gdshaderinc"
#include "res://storm/car_pane.gdshaderinc"
uniform float smoke = .30;		// What the tinted glass keeps back, on this side and on the other.

void vertex() {
	CAR_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = normalize(night_face);
	vec3 side = abs(car_side);
	bool ends = side.z>side.x;
	vec2 q = ends ? vec2(car_still.x,car_still.y*1.6) : vec2(car_still.z,car_still.y);
	vec3 along = normalize(ends ? car_ax : car_az);
	vec3 rise = normalize(cross(flat_,along));
	rise *= rise.y<0. ? -1. : 1.;
	vec4 rain = texture(drops,q*CAR_RAIN);
	vec4 more = texture(drops,q*CAR_RAIN*.61+vec2(.37,.11));
	float near = 1.-smoothstep(.9,2.6,length(fwidth(q))*CAR_RAIN*512.);
	float strings = max(rain.a,more.a*.8)*mix(.3,1.,storm_state.z);
	float cover = max(rain.b,more.b*.85)*(1.-strings);
	vec2 tilt = (mix(rain.rg,more.rg,step(rain.b,more.b*.85))*2.-1.)*near;
	// Under the drops a film comes down the pane in uneven sheets. Where it is
	// thick it bends the sky, and lets less of the cab through.
	vec2 way = vec2(q.x*2.3+q.y*.31,q.y*.62+TIME*.017);
	float film = texture(weather,way).r;
	float beside = texture(weather,way+vec2(.012,0.)).r;
	float thick = smoothstep(.34,.74,film)*mix(.55,1.,storm_state.z);
	tilt.x += (film-beside)*1.6;
	vec3 wet = normalize(flat_+along*tilt.x+rise*tilt.y);
	float ndv = max(dot(wet,v),.05);
	float f = .045+.93*pow(max(0.,1.-ndv),5.);
	vec3 seen = car_round(p,reflect(-v,wet))*f;
	seen += car_gloss(p,wet,v,.10,vec3(.04),car_lit);
	seen += car_gloss(p,flat_,v,.40,vec3(.03),car_lit)*.6;
	// Every drop holds the view behind it upside down, so the sky stands at its foot.
	vec3 through = refract(-v,wet,.75);
	vec3 round = car_round(p,vec3(through.x,-through.y*.8+.12,through.z));
	float drop = max(cover,strings*.7);
	seen += round*drop*mix(.045,.34,near);
	// The film between them scatters a little of the deck and the lamps.
	seen += car_matt(p,flat_,COLOR.a,car_lit)*mix(.025,.05,thick);
	float held = clamp(smoke+f+drop*mix(.12,.30,near)+.17*thick,0.,.96);
	vec3 colour;
	float share;
	night_pane(car_dim(seen),held,car_round(p,-v),FRAGCOORD.xy,colour,share);
	ALBEDO = colour;
	ALPHA = share;
}
