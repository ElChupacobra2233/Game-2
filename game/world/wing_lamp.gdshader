shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
// Glass that gives light. COLOR says what it is: red a fluorescent tube, green
// one of the lamps in the hood, blue the emergency lens. UV.x runs along the
// glass, UV.y tells the lamps apart. How far their light reaches was traced, so
// the glass only has to look as bright as it does to an eye in the room.
const vec3 NEW = vec3(.80,1.,.90);
const vec3 OLD = vec3(1.,.90,.70);
const vec3 PINK = vec3(1.,.60,.47);
const vec3 WARM = vec3(1.,.56,.21);
const vec3 LENS = vec3(1.,.060,.018);

void fragment() {
	float facing = clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.);
	vec3 glow = vec3(0.), albedo = vec3(.52,.52,.48);
	float rough = .16;
	if (COLOR.r>.5) {
		// Tungsten from the cathodes blackens the ends of a tube, the older the more.
		float end = min(UV.x,1.-UV.x)*1.32;
		bool old = UV.y>.5;
		float spent = old ? .90*exp(-pow(end/.052,2.))+.35*exp(-end/.13) : .72*exp(-pow(end/.022,2.));
		albedo = mix(albedo,vec3(.045,.036,.030),clamp(spent,0.,.95));
		vec3 tone = old ? mix(OLD,PINK,clamp(1.6*exp(-end/.10),0.,1.)) : NEW;
		glow = tone*(old ? .74 : 1.)*(1.-clamp(spent,0.,.97))*wing_power.x*.105*(.72+.28*facing);
		// The cathode itself glows a dull orange inside the dark end.
		glow += vec3(.9,.24,.06)*exp(-pow((end-.020)/.008,2.))*wing_power.x*.018;
	} else if (COLOR.g>.5) {
		// Showcase lamps: a stretched filament behind clear glass gone brown.
		bool black = abs(UV.y-.6667)<.1;
		float wire = exp(-pow((1.-facing)/.16,2.))*smoothstep(.06,.12,UV.x)*smoothstep(.93,.86,UV.x);
		glow = WARM*wing_power.y*(black ? .006 : .019)*(.35+1.8*wire);
		albedo = black ? vec3(.030,.024,.018) : vec3(.16,.12,.08);
	} else {
		// A small lamp behind ribbed red glass.
		float rib = .5+.5*cos(UV.x*6.2831853);
		albedo = vec3(.150,.012,.008)*(.7+.4*rib);
		glow = LENS*wing_power.z*(.10+1.05*pow(facing,3.))*(.55+.75*rib);
		rough = .22;
	}
	ROOM_SURFACE(albedo*.6,rough,0.,1.,glow)
}
