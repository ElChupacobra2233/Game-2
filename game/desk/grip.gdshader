shader_type spatial;
#include "res://desk/skin.gdshaderinc"
#include "res://desk/skin_joints.gdshaderinc"

// The hand round a handset. roll is how far it has turned round the casting,
// seat the roll that it was modelled at.
uniform float roll = -2.793;
uniform float seat = -2.793;
uniform float casting = 1.;
uniform float looseness = 0.;
uniform float pressure = 0.;
uniform bool knocking = false;
varying float squeezed;

// How far each digit opens on its way to the handset. The first two fingers
// guide it, the ring and little finger close a moment earlier, the thumb last.
const vec3 OPEN[5] = {vec3(.34,.66,.40),vec3(.36,.74,.42),vec3(.42,.80,.44),vec3(.48,.84,.44),vec3(.40,.16,.34)};
const float LATE[5] = {.20,.10,-.18,-.38,.46};

// A direction that skin_build.py has packed into one number.
vec3 unpacked(float a) {
	vec2 q = vec2(floor(a/2048.),mod(a,2048.))/2047.*2.-1.;
	vec3 n = vec3(q,1.-abs(q.x)-abs(q.y));
	float t = max(-n.z,0.);
	n.xy += vec2(n.x>=0. ? -t : t,n.y>=0. ? -t : t);
	return normalize(n);
}

void vertex() {
	int digit = int(CUSTOM0.w+.5);
	squeezed = CUSTOM0.z*pressure;
	if (!knocking) {
		// While the hand turns round the casting its fingers let go a little.
		float slack = smoothstep(.02,.75,abs(roll-seat))*.20;
		float open = max(looseness+LATE[digit]*looseness*(1.-looseness),slack);
		// Before that the pads get back the shape they had without the casting.
		VERTEX += CUSTOM1.xyz*open;
		NORMAL = normalize(mix(NORMAL,unpacked(CUSTOM1.w),open));
		COLOR.r = mix(COLOR.r,COLOR.a,open);
		if (!nail) COLOR.g = mix(COLOR.g,max(COLOR.g,.40),open);
		// Each breath closes the last joints by a trace.
		vec3 angles = -OPEN[digit]*open+vec3(0.,.010,.022)*pressure;
		skin_flex(digit,CUSTOM0.xyz,angles,VERTEX,NORMAL,TANGENT,BINORMAL);
		// The section of the casting is the one in telephone.py. No pad goes
		// through it, however the hand lies on it.
		float angle = roll;
		vec3 held = skin_turn(VERTEX,vec3(1.,0.,0.),angle);
		float from_center = abs(held.x)/casting;
		float taper = smoothstep(.018,.091,from_center);
		float arch = (-.030*pow(from_center/.116,2.)-.012*taper*taper)*casting;
		vec2 radius = vec2(.016+.0041*taper,.022+.009*taper)*casting;
		vec2 off = held.yz-vec2(arch,0.);
		vec2 profile = pow(abs(off/radius),vec2(3.1));
		float depth = pow(max(profile.x+profile.y,.001),1./3.1);
		if (depth<1. && from_center<.075) {
			held.yz += off*(min(1.002/depth,1.6)-1.);
			VERTEX = skin_turn(held,vec3(1.,0.,0.),-angle);
		}
	}
	skin_wrist(VERTEX,NORMAL,TANGENT,BINORMAL);
	SKIN_VERTEX
}

void fragment() {
	SKIN_SURFACE(squeezed)
}
