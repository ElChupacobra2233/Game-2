// The flexible section of each lead starts at the tip of the strain
// relief. The tube and the soft contact ribbon share that socket.
uniform sampler2D path_table : filter_linear, repeat_disable;
uniform vec3 plug;
uniform vec3 jack;
uniform vec3 entry;
uniform vec3 rim;
uniform vec3 return_pin;
uniform vec3 outlet;
uniform vec3 left;
uniform mat3 align;
uniform float turns;
uniform float lift;
uniform bool red = true;

// Decode the high and low bytes before interpolating them. Some GLES
// drivers round the output of filtering an 8-bit texture to 8 bits. That
// loses up to 2 mm on the high byte and kinks a narrow contact strip.
vec3 station_at(ivec2 index) {
	vec3 whole = texelFetch(path_table,index,0).rgb;
	vec3 fine = texelFetch(path_table,index+ivec2(0,1),0).rgb;
	return ((whole*256.+fine)/257.-.5)*.5;
}

vec3 line_at(float t) {
	float u = clamp(t,0.,1.)*1023.;
	ivec2 index = ivec2(min(int(u),1022),red?0:3);
	vec3 local = mix(station_at(index),station_at(index+ivec2(1,0)),u-float(index.x));
	return jack+align*(local-entry);
}

vec3 pull(float t, vec3 baseline) {
	// Pull slack from the mouthpiece end first. Preserve the wound loop
	// on the wood until the tension reaches that part of the spring.
	vec3 delta = plug-return_pin;
	float tension = smoothstep(.11,1.04,length(delta));
	float delay = mix(.45,.11,tension);
	float q = smoothstep(delay,1.,t);
	float open = smoothstep(.0,.42,lift);
	vec3 p = baseline+delta*q;
	p.y -= (.168+.11*tension)*sin(PI*q)*open;
	p.z += (.081+.075*tension)*sin(PI*q)*open;
	// Lead out of the strain relief in the correct direction. At the mouth
	// the cord now hangs straight down, clearing the wrist as it turns.
	float f = clamp((1.-t)/.32,0.,1.);
	vec3 collar = outlet*(.078*f);
	if (red) { collar += left*.020*f*f-vec3(0.,.035,0.)*f*f*f; }
	p = mix(p,plug+collar,smoothstep(.60,.774,t)*smoothstep(.19,.81,lift));
	// Carry the turn across the 8 mm roundover before it falls away.
	float support = (1.-smoothstep(.5292,.5812,abs(p.z)))*(1.-smoothstep(1.33,1.375,abs(p.x)));
	float rest = red ? .77286 : .76931;
	// The final path to the socket is allowed to leave the desk.
	p.y += max(0.,rest-p.y)*support*(1.-smoothstep(.88,1.,t));
	float casing = 1.-smoothstep(.103,.174,abs(p.x-(red?.314:-.686)));
	float below = 1.-smoothstep(.847,.939,p.y);
	p.z += max(0.,(red?.493:.065)-p.z)*casing*below*smoothstep(.18,.46,t)*(1.-smoothstep(.72,1.,t))*open;
	if (p.x>-.23 && p.y<1.07 && p.z<.46) {
		vec2 d = p.xz-rim.xz;
		float front = smoothstep(-.369,-.158,d.y)*(1.-smoothstep(.082,.284,abs(d.x)));
		float low = 1.-smoothstep(.02,.16,d.y);
		p.z += max(0.,.121-d.y)*front*low*(1.-smoothstep(.84,1.,t));
		float lip = 1.-smoothstep(.081,.124,length(p.xz-rim.xz));
		p.y += max(0.,rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,t));
	}
	// On a diagonal pickup the slack can run across the dial.
	// Bridge the sloped face and both cradle horns, then release at
	// the far edge. Preserve the stationary portion beside the jack.
	if (red && t>.045 && t<.995 && p.y<.904) {
		vec3 local = transpose(align)*(p-jack)+entry;
		float edge = max(abs(local.x)-.095,abs(local.z-.010)-.120);
		float touch = (1.-smoothstep(.013,.046,edge))*smoothstep(.0007,.0032,length(p.xz-baseline.xz));
		touch *= smoothstep(.045,.099,t)*(1.-smoothstep(.943,.995,t));
		float across = 1.-smoothstep(.053,.092,abs(local.x));
		float roof = clamp(.106-.471*local.z,.047,.115)+.015+across*.009;
		p.y += max(.0,roof-local.y)*touch;
	}
	return p;
}
