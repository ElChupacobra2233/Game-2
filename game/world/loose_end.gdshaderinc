uniform vec3 travel=vec3(0.);
uniform float sway=0.;

// Only the last two controls on the cubic follow the loose plug. UV.y
// stores speed along the original curve so normals stay perpendicular.
void bend(vec2 uv, vec3 tangent, inout vec3 point, out vec3 direction) {
	float t = uv.x;
	float arc = 4.*t*(1.-t);
	vec3 slack = vec3(0.,sway,travel.z*.27);
	point += travel*t*t*(3.-2.*t)+slack*arc;
	vec3 derivative = tangent*uv.y + travel*(1.5*arc)+slack*(4.-8.*t);
	direction = normalize(derivative);
}
