// Finds what stands behind a mirror in the picture itself, for water. Whoever
// includes this is drawn after everything solid and blended over it.
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;

// Blur is how far apart, in metres for each metre of the way, neighbouring parts
// of the water look. It is averaged, not scattered. Limit is the depth of the water
// and which way it grows: what stands before the water is not in the mirror.
vec4 air_met(vec2 at, float way, float far, float blur, mat4 lens, vec2 limit) {
	vec2 rim = smoothstep(vec2(0.),vec2(.06),.5-abs(at-.5));
	float wide = blur*way/max(.5,far)*lens[1][1]*.5;
	vec3 sum = min(night_linear(textureLod(below,at,0.).rgb),vec3(3.))*2.;
	float all = 2.;
	for (int i=0; i<6; i++) {
		vec2 to = at+vec2(.35*sin(float(i)*2.4),(float(i)-2.5)*.4)*wide;
		if (abs(to.x-.5)>.499 || abs(to.y-.5)>.499 || (textureLod(deep,to,0.).r-limit.x)*limit.y<0.) continue;
		sum += min(night_linear(textureLod(below,to,0.).rgb),vec3(3.));
		all += 1.;
	}
	return vec4(sum/all,rim.x*rim.y);
}

// What a ray that leaves the water meets in the picture. Alpha is how sure that is.
vec4 air_meet(vec3 p, vec3 ray, vec3 eye, mat4 lens, mat4 back, float blur) {
	vec4 here = lens*vec4(mix(eye,p,.97),1.);
	vec4 behind = lens*vec4(mix(eye,p,1.3),1.);
	vec2 limit = vec2(here.z/here.w*.5+.5,sign(behind.z/behind.w-here.z/here.w));
	float t = .25;
	float before = 0.;
	vec2 last = vec2(-1.);
	for (int i=0; i<18; i++) {
		vec3 q = p+ray*t;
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
			float b = t;
			for (int k=0; k<5; k++) {
				float m = .5*(a+b);
				clip = lens*vec4(p+ray*m,1.);
				at = clip.xy/clip.w*.5+.5;
				hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
				stands = distance(eye,hit.xyz/hit.w);
				// A sign before the water is not what the ray meets on its way.
				if (distance(eye,p+ray*m)>stands && stands>was-.06-.03*was) b = m;
				else a = m;
			}
			clip = lens*vec4(p+ray*b,1.);
			at = clip.xy/clip.w*.5+.5;
			return air_met(at,b,distance(eye,p)+b,blur,lens,limit);
		}
		before = t;
		t *= 1.48;
		if (t>240.) break;
	}
	// Nothing in the way as far as the picture goes: it is the sky, if it is in it.
	if (t<60. || last.x<0.) return vec4(0.);
	vec4 clip = lens*vec4(eye+ray*150.,1.);
	if (clip.w<=.02) return vec4(0.);
	vec2 at = clip.xy/clip.w*.5+.5;
	if (abs(at.x-.5)>.499 || abs(at.y-.5)>.499) return vec4(0.);
	// What stands before the water hides the sky from the eye, not from the water.
	if ((textureLod(deep,at,0.).r-limit.x)*limit.y<0.) return vec4(0.);
	return air_met(at,1.,1.,blur,lens,limit);
}


#ifdef GROUND_INCLUDED
// A puddle with what was found behind it. Alpha is how much of the pixel that is.
vec4 ground_mirrored(Ground g, vec3 p, vec3 eye, vec4 light, mat4 lens, mat4 back) {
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
	vec4 found = air_meet(p,normalize(ray),eye,lens,back,.10+.5*rough*rough);
	if (found.a<.01) return vec4(0.);
	AirLit lit = air_lamps(p,m,v,rough,vec3(.02),vec4(light.gba,1.));
	vec3 bed = ground_bed(g,g.colour*mix(1.,.46,g.thirst));
	return vec4(bed*(night_dome(vec3(0.,1.,0.))*light.r+lit.matt)*(1.-fresnel)+found.rgb*fresnel+lit.gloss,pool*found.a);
}
#endif
