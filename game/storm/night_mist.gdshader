shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Rags of mist that drift over the water, on top of the even haze that every
// surface takes. Each sheet is one distance. What stands between two of them
// has mist behind it and in front of it.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D valley : repeat_enable, filter_linear_mipmap;
uniform float rain = .65;
varying float radius;

void vertex() {
	NIGHT_VERTEX
	radius = length(VERTEX.xz);
}

void fragment() {
	vec3 p = night_point;
	float h = p.y-storm_state.w;
	if (h<0.) discard;
	float t = runoff_phase(TIME);
	float turn_ = atan(p.x,-p.z);
	// The two sheets in the south lie across the place where the angle starts over.
	if (turn_<0. && (abs(radius-13.05)<.2 || abs(radius-22.4)<.2)) turn_ += 6.2831853;
	float along = turn_*radius;
	// The scraps of land_valley.webp, 70 m of them to a turn. They lie flat
	// here, and each sheet has its own stretch and its own pace.
	vec2 uv = vec2((along+t*(.55+.11*sin(radius)))/70.+radius*.317,
			(1608.+216.+clamp((1.7-h)*86.+18.*sin(t*.11+along*.05+radius),-200.,200.))/2048.);
	vec2 step_ = vec2(length(vec2(dFdx(along),dFdy(along)))/70.,length(vec2(dFdx(h),dFdy(h)))*86./2048.);
	vec4 rag = textureLod(valley,uv,max(0.,log2(max(step_.x,step_.y)*2048.)));
	float low = exp(-h/(.55+.9*rag.a));
	float thick = (rag.g*1.25+rag.a*.55)*low+.10*exp(-h*1.9);
	// It thins out before the sheet ends and over its top. Looking down on the
	// water, only the mist between the sheet and that water counts.
	thick *= smoothstep(0.,.34,UV.y)*COLOR.r;
	float up = night_eye.y-storm_state.w;
	float deep = COLOR.g*20.;
	if (h<up) thick *= min(1.,distance(p.xz,night_eye.xz)*h/((up-h)*deep));
	thick *= min(1.2,deep/8.5);
	vec3 v = normalize(night_eye-p);
	thick *= smoothstep(.10,.45,abs(dot(normalize(night_face),v)));
	vec3 level = normalize(vec3(-v.x,.06,-v.z));
	vec3 lamps = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS-1; i++) {
		float share;
		night_toward(i,p,share);
		lamps += NIGHT_LAMP[i]*share;
	}
	vec3 came;
	night_carried(p,came);
	lamps += came;
	vec3 seen = night_deck(level)*(.60+.35*rag.b)+lamps*(.080*(.6+.6*rag.b));
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
	ALPHA = clamp(thick*(.34+.46*rain),0.,.55);
}
