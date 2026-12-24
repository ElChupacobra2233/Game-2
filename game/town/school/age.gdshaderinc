// What thirty winters have done to the front of the school. Local metres of the place.
float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
	vec4 h = fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.,0.),vec2(127.1,311.7)),dot(i+vec2(0.,1.),vec2(127.1,311.7)),dot(i+1.,vec2(127.1,311.7))))*43758.5);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}


// x soot and runs, y mud and moss at the foot, z wet.
vec3 age(vec3 at, bool level) {
	if (level) return vec3(.35*cloud(at.xz*3.),0.,.8);
	float along = at.x+at.z;
	float fine = cloud(vec2(along*9.,at.y*.35)), wide = cloud(vec2(along*1.7,3.));
	// Under the ledge, each run as long as it likes.
	float run = smoothstep(.35+1.9*wide*fine,.0,3.2-at.y)*(.35+.65*fine);
	// Water leaves a sill at its ends.
	if (at.z>5.3) for (int i = 0; i<4; i++) {
		float middle = i==0 ? 3.6 : i==1 ? 7.8 : i==2 ? 12. : -5.2;
		float off = abs(abs(at.x-middle)-1.56);
		run = max(run,smoothstep(.20,.03,off+.09*(fine-.5))*smoothstep(-.15-.5*wide,.80,at.y)*step(at.y,.82)*.9);
		run = max(run,.45*step(abs(at.x-middle),1.56)*smoothstep(.35,.80,at.y)*step(at.y,.82)*fine);
	}
	float ragged = .16*cloud(vec2(along*3.,1.))+.10*cloud(vec2(along*15.,at.y*9.));
	float foot = smoothstep(.42,.05,at.y-ragged+.08);
	float wet = max(smoothstep(1.15,.25,at.y+.5*cloud(vec2(along*1.3,at.y))),run*.7);
	return vec3(clamp(run,0.,.9),foot,wet);
}
