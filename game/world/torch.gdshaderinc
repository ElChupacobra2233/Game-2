// The operator's flashlight. The renderer supplies the shadows of its beam.
// Everything else about it is told here: a pressed mirror with a coil bulb,
// traced by tools/station/torch_beam.py, and the light that the bright patch
// on a wall sends back into the room. torch.gd sets the parameters.
#ifndef TORCH_INCLUDED
#define TORCH_INCLUDED

#include "res://world/torch_at.gdshaderinc"
global uniform vec4 torch_patch;	// Middle of the lit patch, and what it sends back.
global uniform vec4 torch_face;		// Which way that wall looks, and the patch's size.
global uniform sampler2D torch_beam : filter_linear, repeat_disable;

const vec3 TORCH_COLOUR = vec3(1.,.71,.41);
const float TORCH_WIDE = .72;		// As in torch_beam.py.
const float TORCH_SPREAD = 1.5;
const float TORCH_SKIRT = .018;
// A mirror this wide does not gather its beam in the first hand's breadth.
const float TORCH_NEAR = .28;
// light_specular of this lamp, twice, with live shadows and without.
const float TORCH_CASTS = 1.21875;
const float TORCH_PLAIN = 1.28125;

bool torch_is(float tag) {
	return abs(tag-.5*(TORCH_CASTS+TORCH_PLAIN))<.04;
}

// What falls on a surface that faces the lens, as the radiance of white paper.
vec3 torch_falling(vec3 p) {
	vec3 to = p-torch_at.xyz;
	float along = dot(to,torch_along.xyz);
	if (along<=.001) return vec3(0.);
	vec3 side = normalize(cross(torch_along.xyz,vec3(0.,1.,.0001)));
	vec3 over = cross(side,torch_along.xyz);
	float s = sin(torch_along.w), c = cos(torch_along.w);
	vec2 off = vec2(dot(to,side),dot(to,over))/along;
	off = vec2(off.x*c-off.y*s,off.x*s+off.y*c);
	float r = length(off);
	float q = r/(TORCH_SPREAD*TORCH_WIDE);
	float beam = texture(torch_beam,.5+.5*off*sqrt(min(q,1.))/max(r,1e-5)).r;
	beam = beam*beam+TORCH_SKIRT*smoothstep(1.,.55,q);
	float d = length(to)+TORCH_NEAR;
	return TORCH_COLOUR*(torch_at.w*beam/(d*d));
}

// Eyes that have waited in the dark close for what it shows an arm's length away, or
// pale wood would be a white hole and a note on a door a lamp. Multiply what falls on it
// with this. From TORCH_LIDS metres on they are as open as they get tonight.
const float TORCH_LIDS = 1.6;
float torch_lids(vec3 p) {
	float near = min((distance(p,torch_at.xyz)+TORCH_NEAR)/(TORCH_LIDS+TORCH_NEAR),1.);
	return near*sqrt(near);
}

// The renderer's own fall-off goes with the square of the distance and has a
// flat cone. What is left of it after that is the shadow.
float torch_shade(vec3 p, float attenuation) {
	vec3 to = p-torch_at.xyz;
	return min(1.,attenuation*dot(to,to));
}

// The patch is a lamp of its own, and in a dark hall it shows the rest.
vec3 torch_return(vec3 p, vec3 n) {
	if (torch_patch.w<=0.) return vec3(0.);
	vec3 to = torch_patch.xyz-p;
	float square = dot(to,to)+torch_face.w;
	vec3 l = to*inversesqrt(square);
	float leaves = max(dot(torch_face.xyz,-l),0.);
	float lands = max(.25+.75*dot(n,l),0.);
	// What has gone round the room once more has no direction left.
	return TORCH_COLOUR*vec3(1.,.93,.84)*torch_patch.w*(leaves*lands/square+.035/(1.+square));
}
#endif
