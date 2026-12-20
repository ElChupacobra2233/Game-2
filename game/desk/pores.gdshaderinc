// In the material's coordinate frame. The pore pattern follows the hand
// through the roll of the wrist instead of stepping across screen quads.
uniform sampler2D cutis : filter_linear_mipmap,repeat_enable;
vec4 dermal_relief(vec3 point, vec3 w) {
	vec3 uvw = point/.054;
	vec3 a = texture(cutis,uvw.xy).rgb-.5;
	vec3 b = texture(cutis,uvw.xz).rgb-.5;
	vec3 c = texture(cutis,uvw.zy).rgb-.5;
	return vec4(vec3(a.xy,.0)*w.z + vec3(b.x,.0,b.y)*w.y + vec3(.0,c.yx)*w.x,
				dot(vec3(a.b,b.b,c.b),w.zyx));
}
vec3 dry_normal(vec3 n,vec3 slope) {
	return normalize(n-slope+n*dot(n,slope));
}
