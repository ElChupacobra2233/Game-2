// The surface of the flood as tools/storm/flood.py worked it out: wind waves in
// three bands, the rings of the rain, what drifts on it and what stands in it.
// Slopes are true slopes, metres are metres, and nothing repeats in time.
uniform sampler2D swell : repeat_enable, filter_linear_mipmap;
uniform sampler2D chop : repeat_enable, filter_linear_mipmap;
uniform sampler2D fine : repeat_enable, filter_linear_mipmap;
uniform sampler2D shower : repeat_enable, filter_linear_mipmap;
uniform sampler2D scum : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ring : repeat_disable, filter_linear_mipmap;
uniform sampler2D survey : repeat_disable, filter_linear_mipmap;

const float FLOOD_SPAN = 4.2;	// A map covers so many standard deviations.
const vec2 FLOOD_WIND = vec2(.8689,.4949);	// The way squall() travels.
const vec2 FLOOD_DRAIN = vec2(-.6225,.7826);	// The way the current sets, to the south-west.
const vec4 FLOOD_AREA = vec4(-18.,-24.,36.,42.);	// tools/storm/survey.gd

// A band drifts with the speed of its groups and turns at the rest of its rate.
vec3 flood_band(sampler2D map, vec2 p, vec2 heading, float tile, float drift, vec2 turn, float lod) {
	vec2 side = vec2(-heading.y,heading.x);
	vec4 s = (textureLod(map,vec2(dot(p,heading)-drift,dot(p,side))/tile,lod)*255.-128.)*(FLOOD_SPAN/127.);
	vec2 slope = s.xz*turn.x+s.yw*turn.y;
	// z is the height of the crest in units of the wave: k times eta.
	return vec3(heading*slope.x+side*slope.y,s.y*turn.x-s.x*turn.y);
}

// Share of a band's variance that a map still holds at a texel of so many metres.
vec4 flood_kept(float texel) {
	return 1./(1.+pow(vec4(texel)/vec4(.073,.028,.0082,.0070),vec4(2.45)));
}

// Distance to the nearest thing in the water, the way out from it, and the
// share of the wind that reaches this place.
vec4 flood_survey(vec2 p) {
	vec4 s = texture(survey,(p-FLOOD_AREA.xy)/FLOOD_AREA.zw);
	vec2 rim = smoothstep(vec2(0.),vec2(.8),min(p-FLOOD_AREA.xy,FLOOD_AREA.xy+FLOOD_AREA.zw-p));
	return mix(vec4(2.5,0.,0.,1.),vec4(2.5*s.r*s.r,s.gb*2.-1.,s.a),rim.x*rim.y);
}
