shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// The ground under the trees: silt, needles and moss, with water in every hollow.
#include "res://storm/night.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec4 wide = texture(weather,p.xz*.083);
	vec4 fine = texture(weather,p.zx*.71+wide.rg*.3);
	vec3 n = NIGHT_NORMAL;
	float litter = fine.g;
	// The water stands between the tufts, so the shore has no clean line.
	if (p.y-storm_state.w<.13*(wide.b-.35)+.10*(fine.b-.4)) discard;
	// Silt shows close to the water, moss and needles above it.
	float dry = smoothstep(.02,.34,p.y-storm_state.w+.25*(wide.g-.5));
	vec3 colour = mix(vec3(.026,.021,.015),mix(vec3(.020,.017,.011),vec3(.022,.030,.012),wide.r),dry)*(.45+1.1*litter);
	n = normalize(n+vec3(fine.r-.5,0.,fine.b-.5)*.7);
	float puddle = smoothstep(.56,.70,1.-litter+.35*(1.-dry));
	vec3 seen = colour*(night_dome(n)*.5+night_lamps(p,n));
	seen += night_gloss(p,n,v,mix(.62,.18,puddle),vec3(.03))*.8;
	// What little lies open mirrors the trees behind it, and the sky only
	// close to the eye.
	vec3 r = reflect(-v,normalize(mix(n,vec3(0.,1.,0.),.7)));
	float f = .02+.98*pow(clamp(1.-dot(n,v),0.,1.),5.);
	seen += night_deck(vec3(r.x,abs(r.y),r.z))*(f*puddle*smoothstep(.22,.62,r.y));
	// The timber of night_valley.gdshader stands on it from 62 m on, and from
	// 88 m beside the channel. No more air than that lies in front of the rest.
	float limit = mix(88.,62.,smoothstep(.55,1.02,abs(atan(p.x,-p.z))));
	vec3 way = p-night_eye;
	ALBEDO = night_film_grain(night_air(night_eye,night_eye+way*min(1.,limit/length(way.xz)),seen),FRAGCOORD.xy);
}
