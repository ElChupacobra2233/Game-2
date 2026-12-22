// How sheets lie on the shell of the dispatch room. They are cut in metres and
// placed by position, so wear stays where it was caused. The rules are those of
// hall_material.gdshaderinc, for light that comes from room_light.gdshaderinc.
// Include that one first.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.

// Metres along the face and down it.
vec2 shell_lay(vec3 p, vec3 g) {
	vec3 a = abs(g);
	if (a.y>max(a.x,a.z)) return p.xz;
	return vec2(a.x>a.z ? p.z : p.x,-p.y);
}

// Four neighbouring pixels share one choice of where to read a sheet, or a card
// takes the jump between two choices for distance and reads a blur.
vec3 shell_shared(vec3 x, vec2 pixel) {
	vec2 q = (fract(pixel*.5)*2.-1.)*vec2(dFdx(pixel.x),dFdy(pixel.y));
	return x-dFdx(x)*q.x-dFdy(x)*q.y;
}

// Slopes along two directions of the face. A facet that leans away from the eye
// is hidden behind its own edge.
vec3 shell_lean(vec3 g, vec3 along, vec3 up, vec2 slope, vec3 v) {
	vec3 lean = along*slope.x+up*slope.y;
	vec3 n = normalize(g*sqrt(max(1.-dot(slope,slope),.05))+lean-g*dot(g,lean));
	return normalize(n+v*max(0.,.05-dot(n,v)));
}

// The same for a sheet that shell_lay has placed.
vec3 shell_bump(vec3 g, vec2 slope, vec3 v) {
	vec3 a = abs(g);
	if (a.y>max(a.x,a.z)) return shell_lean(g,vec3(1.,0.,0.),vec3(0.,0.,-1.),slope,v);
	return shell_lean(g,a.x>a.z ? vec3(0.,0.,1.) : vec3(1.,0.,0.),vec3(0.,1.,0.),slope,v);
}

// Close up the sheets run out of pixels. Pores and dust carry on from there:
// slopes in xy, soft noise in z and specks in w, all fading with distance.
vec4 shell_grit(vec2 at, vec2 dx, vec2 dy) {
	float size = length(abs(dx)+abs(dy));
	float near = 1.-smoothstep(.0012,.0038,size);
	if (near<=0.) return vec4(0.);
	return (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
}

float shell_tone(vec3 c) {
	return dot(c,vec3(.25,.5,.25));
}
