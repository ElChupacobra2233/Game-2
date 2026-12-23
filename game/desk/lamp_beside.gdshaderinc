// What a hand, its sleeve and a receiver take from the brass lamp when they are held
// right beside it. The bulb is behind its shade there. What comes over is the light of
// the wood and the paper under it and of the rim of the shade, a large soft lamp that
// stands behind the fingers and to their left. The traced volume has cells of two
// centimetres and one lean for each, and lets the window drown it.
//
// beside is 1 for the red receiver and all that holds it. Without the desk lamp, and
// with that without the mains, nothing of this is left.
#ifndef LAMP_BESIDE_INCLUDED
#define LAMP_BESIDE_INCLUDED
uniform float beside = 0.;
const vec3 BESIDE_SHADE = vec3(.47,1.045,-.140);	// The rim of the shade that is seen from there.
const vec3 BESIDE_WOOD = vec3(.36,.765,.06);		// The middle of the lit wood.
const vec3 BESIDE_GLOW = vec3(1.,.60,.30);
const vec3 BESIDE_BROWN = vec3(1.,.52,.22);			// The same after the wood.

float beside_on(vec3 p) {
	vec2 away = p.xz-BESIDE_SHADE.xz;
	return beside*clamp(room_power.x/.9,0.,1.)*(1.-smoothstep(.9,1.7,length(away)));
}

// A light as large as that reaches round an edge.
vec3 beside_wrap(vec3 facing, float reach) {
	vec3 k = max((facing+reach)/(1.+reach),vec3(0.));
	return k*sqrt(k);
}

// round_ is the form, lined the skin with its lines: red follows the one, the other two
// colours the other. right is the right side of the picture.
vec3 beside_light(vec3 p, vec3 round_, vec3 lined, vec3 right) {
	vec3 shade = normalize(normalize(BESIDE_SHADE-p)-.55*right);
	vec3 wood = normalize(BESIDE_WOOD-p);
	vec3 share = vec3(.30,.66,.82);
	vec3 a = mix(vec3(dot(round_,shade)),vec3(dot(lined,shade)),share);
	vec3 b = mix(vec3(dot(round_,wood)),vec3(dot(lined,wood)),share);
	return beside_on(p)*(.150*BESIDE_GLOW*beside_wrap(a,.36)+.050*BESIDE_BROWN*beside_wrap(b,.60));
}

// Eyes that look at a lamp see less of the night. The window keeps the side that is
// turned to the right, and the rest of its light has been round a brown room.
vec3 beside_night(vec3 p, vec3 round_, vec3 right, vec3 cold) {
	float turned = beside_on(p)*(1.-smoothstep(.05,.80,dot(round_,right)));
	float grey = dot(cold,vec3(.2126,.7152,.0722));
	return mix(cold,grey*vec3(1.16,.70,.44),.82*turned);
}
#endif
