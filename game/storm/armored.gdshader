shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Map a straight cable of unit length into the hanging loop between the coin box
// and the handset. Its anchors are in local booth space. The jacket is a wound
// steel ribbon, so it glitters turn by turn.
#include "res://storm/night.gdshaderinc"
#include "res://storm/box_light.gdshaderinc"
uniform vec3 end = vec3(-.129,.77,.219);
uniform float sag = .2;
varying float along;

void vertex() {
	vec3 foot = vec3(-.150,.572,.134);	// FOOT in booth.gd
	float t = VERTEX.y;
	along = t;
	float bend = t*(1.-t)*4.;
	vec3 offset = vec3(-.046,-sag,.119);
	vec3 tangent = normalize(end-foot+offset*(4.-8.*t));
	vec3 x = normalize(cross(tangent,vec3(0.,0.,1.)));
	vec3 y = cross(tangent,x);
	vec3 round = x*NORMAL.x+y*NORMAL.z;
	VERTEX = mix(foot,end,t)+offset*bend+x*VERTEX.x+y*VERTEX.z;
	NORMAL = round;
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = NIGHT_NORMAL;
	float turns = along*150.;
	float fine = 1.-smoothstep(.25,.6,fwidth(turns));
	n = normalize(n+vec3(0.,.55*sin(turns*6.2831853)*fine,0.));
	vec3 steel = vec3(.34,.35,.35)*mix(.72,.55+.45*cos(turns*6.2831853),fine);
	vec3 seen = steel*(box_matt(p,n)*.55+BOX_COLD*.012+night_dome(n)*.4);
	seen += steel*box_mirror(p,reflect(-v,n),.42)*1.4;
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
