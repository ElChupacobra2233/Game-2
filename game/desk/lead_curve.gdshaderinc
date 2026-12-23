// The flexible section of each lead starts at the tip of the strain
// relief. The tube and the soft contact ribbon share that socket.
uniform sampler2D path_table : filter_linear, repeat_disable;
uniform sampler2D folds : filter_nearest, repeat_disable;
uniform vec3 plug;
uniform vec3 jack;
uniform vec3 entry;
uniform vec3 rim;
uniform vec3 roof;
uniform vec2 lane = vec2(1.,0.);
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

// Twenty years of pacing. Each lead has places that were pulled open for
// good (where, over what share of the length, how far), and one where the
// rubber has turned over, so that it winds the other way from there on.
// telephone.py lays the resting leads by the same law.
const vec3 OPEN[8] = vec3[8](
	vec3(.212,.011,.34),vec3(.548,.020,.80),vec3(.640,.008,.42),vec3(.725,.011,.36),
	vec3(.180,.011,.40),vec3(.420,.020,.76),vec3(.590,.010,.38),vec3(.735,.013,.50));
const float HAIRPIN = 2.6;

// Turns laid up to s, and how many there are to the whole length here.
vec2 laid(float s) {
	float run = s+.05/(6.*PI)*(cos(.7)-cos(6.*PI*s+.7));
	float rate = 1.+.05*sin(6.*PI*s+.7);
	for (int i=0; i<4; i++) {
		vec3 gap = OPEN[red?i:i+4];
		float h = tanh(clamp((s-gap.x)/gap.y,-12.,12.));
		run += gap.z*gap.y*(2.*s-1.-h);
		rate += gap.z*(2.*gap.y-1.+h*h);
	}
	return vec2(run,rate)*turns;
}

// Angle of the winding, its slope along s, and the radius that is left.
vec3 wound(float s) {
	float crossing = laid(red?.352:.655).x;
	vec2 at = laid(s);
	float x = at.x-crossing;
	float bend = sqrt(x*x+HAIRPIN*HAIRPIN);
	float size = .955+.045*sin(27.*s+1.)-.17*exp(-x*x/5.76);
	return vec3(TAU*(crossing+HAIRPIN-bend),-TAU*x/bend*at.y,size);
}

vec3 line_at(float t) {
	float u = clamp(t,0.,1.)*1023.;
	ivec2 index = ivec2(min(int(u),1022),red?0:3);
	vec3 local = mix(station_at(index),station_at(index+ivec2(1,0)),u-float(index.x));
	return jack+align*(local-entry);
}

// Two elevations from the folded field map. RG gives the rolling
// clearance for a spring. B follows the paper for its contact shadow.
vec2 stock_at(ivec2 p) {
	vec3 code = texelFetch(folds,p,0).rgb;
	return vec2((code.r*256.+code.g)*(.84/257.),code.b*.032);
}

vec2 fold_at(vec2 desk) {
	vec2 grid = (desk+vec2(.96,.04))*400.-.5;
	if (grid.x<0. || grid.x>=399. || grid.y<0. || grid.y>=295.) return vec2(0.);
	ivec2 p = ivec2(grid);
	vec2 f = fract(grid);
	vec2 a = mix(stock_at(p),stock_at(p+ivec2(1,0)),f.x);
	vec2 b = mix(stock_at(p+ivec2(0,1)),stock_at(p+ivec2(1,1)),f.x);
	return mix(a,b,f.y);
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
		float low = 1.-smoothstep(.02,.16,p.y-rim.y);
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
		float span = mix(.106,.046,smoothstep(.0,.069,local.z));
		float touch = (1.-smoothstep(.013,span,edge))*smoothstep(.0007,.0032,length(p.xz-baseline.xz));
		touch *= smoothstep(.045,.099,t)*(1.-smoothstep(.943,.995,t));
		float across = 1.-smoothstep(.053,.092,abs(local.x));
		float top = clamp(.106-.471*local.z,.047,.115)+.015+across*.009;
		p.y += max(.0,top-local.y)*touch;
	}
	if (p.x<.04 && p.y<.86 && p.z>-.04 && t>.025 && t<.99) {
		float paper = fold_at(p.xz).x-(red?0.:.0037);
		// A hanging coil can bridge the miniature at the far left of the map.
		if (p.y<roof.y+.014) {
			vec2 d = p.xz-roof.xz;
			vec2 along = vec2(dot(d,lane),dot(d,vec2(-lane.y,lane.x)));
			vec2 edge = max(abs(along)-vec2(.041,.016),vec2(0.));
			paper = max(paper,roof.y+(red?.0136:.0099)-17.*dot(edge,edge));
		}
		float free_end = smoothstep(.025,.08,t)*(1.-smoothstep(.955,.99,t));
		p.y += max(0.,paper-p.y)*free_end;
	}
	return p;
}
