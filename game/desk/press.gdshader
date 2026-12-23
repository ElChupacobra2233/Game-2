shader_type spatial;
#include "res://desk/skin.gdshaderinc"
#include "res://desk/skin_joints.gdshaderinc"

// One fingertip on a key. flex bends its middle joint, force flattens the pad.
uniform float force = 0.;
uniform float flex = 0.;
uniform float held = 1.;	// What it holds keeps the light from the fingers.
varying float squeezed;

void vertex() {
	int digit = int(CUSTOM0.w+.5);
	COLOR.r = mix(COLOR.a,COLOR.r,held);
	float tip = digit==0 ? CUSTOM0.z : 0.;
	squeezed = tip*force;
	vec3 rest = VERTEX;
	if (digit==0) skin_flex(0,CUSTOM0.xyz,vec3(0.,.173*flex,0.),VERTEX,NORMAL,TANGENT,BINORMAL);
	float compression = force*tip*(1.-smoothstep(0.,.009,rest.y));
	VERTEX.xz *= 1.+.075*compression;
	VERTEX.y -= min(VERTEX.y,.00055)*compression;
	skin_wrist(VERTEX,NORMAL,TANGENT,BINORMAL);
	SKIN_VERTEX
}

void fragment() {
	SKIN_SURFACE(squeezed)
}
