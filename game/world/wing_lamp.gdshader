shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
// Glass that gives light. COLOR says what it is: red a fluorescent tube, green
// one of the lamps in the hood, blue the emergency lens. UV.x runs along the
// glass, UV.y tells the lamps apart. How far their light reaches was traced, so
// the glass only has to look as bright as it does to an eye in the room.
const vec3 NEW = vec3(.76,1.,.94);
const vec3 OLD = vec3(1.,.90,.70);
const vec3 PINK = vec3(1.,.60,.47);
const vec3 WARM = vec3(1.,.56,.21);
const vec3 LENS = vec3(1.,.090,.042);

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
		// The third has burnt longest. Its wire has blackened the end over the holder.
		bool black = abs(UV.y-.6667)<.1;
		float wire = exp(-pow((1.-facing)/.30,2.))*smoothstep(.05,.13,UV.x)*smoothstep(.94,.85,UV.x);
		float spent = black ? .93*smoothstep(.34,.06,UV.x)+.30 : .75*smoothstep(.10,.02,UV.x);
		glow = mix(WARM,vec3(1.,.74,.44),wire)*wing_power.y*(.0042+.0125*wire)*(1.-.97*min(spent,1.));
		albedo = mix(vec3(.16,.12,.08),vec3(.030,.024,.018),min(spent,1.));
	} else {
		// A small lamp behind ribbed red glass.
		float rib = .5+.5*cos(UV.x*6.2831853);
		albedo = vec3(.150,.012,.008)*(.7+.4*rib);
		// On mains it burns at a trickle, on the battery at its full nine watts.
		glow = LENS*3.6*wing_power.z/(wing_power.z+1.6)*(.12+1.05*pow(facing,2.4))*(.55+.75*rib);
		rough = .22;
	}
	ROOM_SURFACE(albedo*.6,rough,0.,1.,glow)
}
