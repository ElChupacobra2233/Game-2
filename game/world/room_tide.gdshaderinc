// In the winter of 1967 the river stood in this room for two nights, one hand
// above the rail. Water is level, so the silt it left lies at one height on
// everything that was here then. It has been scrubbed ever since. It holds out
// in the corners, beside what was never moved, and below it the coats have
// lifted. Whatever came later does not have it.
#ifndef ROOM_TIDE_INCLUDED
#define ROOM_TIDE_INCLUDED

const float TIDE = .975;
const vec3 SILT = vec3(.086,.062,.037);

float tide_hum(float s) {
	float i = floor(s), f = fract(s);
	f *= f*(3.-2.*f);
	return mix(fract(sin(i*12.9898)*4375.5453),fract(sin((i+1.)*12.9898)*4375.5453),f);
}

// Share of a pixel that lies between two depths below the mark.
float tide_band(float t, float reach, float from, float to) {
	return (clamp(t+.5*reach,from,to)-clamp(t-.5*reach,from,to))/reach;
}

// x silt that is left here, y how far the coat has stood in water, z how much
// of it has lifted. Reach is the height of a pixel in metres.
vec3 room_tide(vec3 p, float reach) {
	float t = TIDE-p.y;
	if (t<-reach-.002 || p.z>4.2 || abs(p.x)>3.95) return vec3(0.);
	reach = max(reach,.0003);
	// Along a wall and round its corner without a jump.
	float s = p.x+p.z;
	vec2 wall = min(p.xz-vec2(-3.7,-1.7),vec2(3.7,4.)-p.xz);
	float nook = max(wall.x,wall.y);
	nook = min(nook,max(abs(abs(p.x-1.956)-.115),p.z+1.7));		// The cable chase,
	nook = min(nook,max(abs(abs(p.x-2.211)-.961),4.-p.z));		// the files,
	nook = min(nook,max(abs(abs(p.x+2.553)-.969),4.-p.z));		// the counter
	nook = min(nook,max(abs(abs(p.x)-.985),4.-p.z));			// and the casing of the doorway.
	float kept = exp(-max(nook-.03,0.)/.15);
	float left = .62*tide_hum(s*2.3+1.7)+.38*tide_hum(s*9.7);
	// Every wipe of the cloth took some of it along. What it left is a crust as
	// thick as a pencil line, and a brown film that ran down from it.
	float line = smoothstep(.30,.60,left+.42*kept)*(.72+.28*kept)*(.60+.40*tide_hum(s*61.));
	float wide = .0028+.0050*tide_hum(s*19.)*tide_hum(s*7.3+2.)+.0022*kept;
	float silt = min(1.15*line,1.)*tide_band(t,reach,0.,wide);
	// It fell in steps and stood a while on each.
	silt += .55*smoothstep(.50,.95,tide_hum(s*3.1+8.3)+.45*kept)*tide_band(t,reach,.0136,.0160);
	silt += .40*smoothstep(.55,.95,tide_hum(s*2.7+4.1)+.45*kept)*tide_band(t,reach,.0305,.0330);
	// Where it was scrubbed hardest the soaked paint has no edge any more.
	float loose = .030*smoothstep(.40,.75,tide_hum(s*1.3+11.))*(1.-kept);
	float under = clamp((t+.5*reach)/(reach+loose),0.,1.);
	float fell = under*smoothstep(.24,.72,left+.30*kept);
	silt += .40*fell*(.45+.55*kept)*exp(-max(t,0.)/.014)*(1.-silt);
	float soaked = (.18*under+.82*fell)*(.30+.70*exp(-max(t,0.)/.055))*(.70+.30*tide_hum(s*1.7+5.));
	return vec3(silt,soaked,under*smoothstep(.40,.85,.6*tide_hum(s*3.7+2.6)+.4*tide_hum(t*19.+s*5.)+.22*kept));
}

// Blisters in a coat that has stood in water: slopes along the face and up it.
// Most are the size of a lentil, a few of a thumbnail, and none of them is round.
vec2 tide_blisters(vec2 at, float lifted, float reach) {
	vec2 cell = floor(at/.024);
	vec4 any = fract(sin(vec4(dot(cell,vec2(127.1,311.7)),dot(cell,vec2(269.5,183.3)),dot(cell,vec2(419.2,371.9)),dot(cell,vec2(97.3,157.9))))*4375.5453);
	float size = .0014+.0056*any.z*any.z*any.z;
	vec2 to = (fract(at/.024)-.5-(any.xy-.5)*(1.-1.34*size/.012))*.024/size;
	to += .34*sin(to.yx*1.9+6.28*any.xy);
	float far = min(dot(to,to),1.);
	return to*(1.-far)*vec2(.42,-.42)*step(any.w,.70*lifted)*(1.-smoothstep(.5,1.3,reach/size));
}
#endif
