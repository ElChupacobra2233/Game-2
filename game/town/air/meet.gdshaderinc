// Finds what stands behind a mirror in the picture itself, for water. Whoever
// includes this is drawn after everything solid and blended over it.
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;

// What a ray that leaves the water meets in the picture. Alpha is how sure that is.
vec4 air_meet(vec3 p, vec3 ray, vec3 eye, mat4 lens, mat4 back, float luck) {
	float t = .22;
	float before = 0.;
	vec2 last = vec2(-1.);
	for (int i=0; i<15; i++) {
		vec3 q = p+ray*(t*(1.+.35*luck));
		vec4 clip = lens*vec4(q,1.);
		if (clip.w<=.02) break;
		vec2 at = clip.xy/clip.w*.5+.5;
		if (abs(at.x-.5)>.499 || abs(at.y-.5)>.499) break;
		last = at;
		vec4 hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
		vec3 there = hit.xyz/hit.w;
		float stands = distance(eye,there);
		float off = distance(eye,q)-stands;
		float was = distance(eye,p+ray*before);
		// It stands between the last step and this one, or the ray went by behind it.
		if (off>.015 && stands>was-.06-.03*was && there.y>p.y+.004) {
			// Between the last two steps. Halve them until it is found.
			float a = before;
			float b = t*(1.+.35*luck);
			for (int k=0; k<5; k++) {
				float m = .5*(a+b);
				clip = lens*vec4(p+ray*m,1.);
				at = clip.xy/clip.w*.5+.5;
				hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
				if (distance(eye,p+ray*m)>distance(eye,hit.xyz/hit.w)) b = m;
				else a = m;
			}
			vec2 rim = smoothstep(vec2(0.),vec2(.06),.5-abs(at-.5));
			return vec4(min(night_linear(textureLod(below,at,0.).rgb),vec3(3.)),rim.x*rim.y);
		}
		before = t*(1.+.35*luck);
		t *= 1.55;
		if (t>240.) break;
	}
	// Nothing in the way as far as the picture goes: it is the sky, if it is in it.
	if (t<60. || last.x<0.) return vec4(0.);
	vec4 clip = lens*vec4(eye+ray*150.,1.);
	if (clip.w<=.02) return vec4(0.);
	vec2 at = clip.xy/clip.w*.5+.5;
	vec2 rim = smoothstep(vec2(0.),vec2(.06),.5-abs(at-.5));
	if (abs(at.x-.5)>.499 || abs(at.y-.5)>.499) return vec4(0.);
	return vec4(min(night_linear(textureLod(below,at,0.).rgb),vec3(3.)),rim.x*rim.y);
}


#ifdef GROUND_INCLUDED
// A puddle with what was found behind it. Alpha is how much of the pixel that is.
vec4 ground_mirrored(Ground g, vec3 p, vec3 eye, vec4 light, vec2 pixel, mat4 lens, mat4 back) {
	float pool = ground_pool(g);
	if (pool<.02) return vec4(0.);
	vec3 v = normalize(eye-p);
	float rough;
	float white;
	vec3 m = ground_water(g,p,v,distance(eye,p),rough,white);
	float fresnel = .02+.98*pow(1.-clamp(dot(m,v),.02,1.),5.);
	if (fresnel<.03) return vec4(0.);
	vec3 ray = reflect(-v,m);
	ray.y = max(abs(ray.y),.004);
	vec4 found = air_meet(p,normalize(ray),eye,lens,back,air_noise(pixel)+.5);
	if (found.a<.01) return vec4(0.);
	AirLit lit = air_lamps(p,m,v,rough,vec3(.02),vec4(light.gba,1.));
	vec3 bed = ground_bed(g,g.colour*mix(1.,.46,g.thirst));
	return vec4(bed*(night_dome(vec3(0.,1.,0.))*light.r+lit.matt)*(1.-fresnel)+found.rgb*fresnel+lit.gloss,pool*found.a);
}
#endif
