// Things in the hands, and the hands. The hall lights them, the lit patch of the torch
// does, and two lights that only something so close to the lens can see: the damp air
// that the beam passes just ahead of it, and what comes back from walls and floor.
#include "res://world/torch.gdshaderinc"
uniform vec4 carry_haze = vec4(0.);	// Its middle, and how bright.
uniform vec3 carry_fill = vec3(0.);
uniform vec3 carry_from = vec3(0.,1.,0.);

vec3 carry_near(vec3 p, vec3 n) {
	vec3 to = carry_haze.xyz-p;
	float square = dot(to,to)+.006;
	return TORCH_COLOUR*(carry_haze.w*max(.18+.82*dot(n,to)*inversesqrt(square),0.)/square)+carry_fill*(.42+.58*dot(n,carry_from));
}

vec3 carry_return(vec3 p, vec3 n) {
	return torch_return(p,n)+carry_near(p,n);
}
#define torch_return carry_return
