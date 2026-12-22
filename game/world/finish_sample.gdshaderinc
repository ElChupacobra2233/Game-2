// Projection follows the fabricated faces, including tilted fixtures.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

vec4 finish_sample(vec3 n, vec3 projected) {
	vec3 weights = pow(abs(n),vec3(4.));
	weights /= max(.0001,weights.x+weights.y+weights.z);
	return weights.x*texture(surface,projected.zy*vec2(1.,-1.))
			+weights.y*texture(surface,projected.xz)
			+weights.z*texture(surface,projected.xy*vec2(1.,-1.));
}

// Height derivatives follow the printed grain. Limit the slope to keep
// worn paint and ceiling fibres quiet at grazing angles.
vec3 finish_normal(vec3 normal, vec3 vertex, vec3 pigment, float relief) {
	float height = dot(pigment,vec3(.25,.5,.25));
	vec3 sx = dFdx(vertex), sy = dFdy(vertex);
	vec3 rx = cross(sy,normal), ry = cross(normal,sx);
	float det = dot(sx,rx);
	vec3 grad = (dFdx(height)*rx + dFdy(height)*ry)*sign(det);
	grad *= relief/max(abs(det),1e-9);
	return normalize(normal-grad/(1.+length(grad)*3.8));
}
