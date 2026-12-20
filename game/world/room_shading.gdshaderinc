// 96 horizontal slices in a 12 by 8 atlas. Each texel stores ambient
// contact, duty and standby visibility, and inverted wet-window bounce.
uniform sampler2D occlusion : filter_linear, repeat_disable;
uniform bool work_lights = true;
varying vec3 room_position;
varying vec3 room_normal;
void vertex() {
	room_position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec4 slice(vec2 xz, float y) {
	vec2 tile = vec2(mod(y,12.),floor(y/12.));
	return texture(occlusion,(tile+xz)/vec2(12.,8.));
}
vec2 room_light(vec3 n) {
	vec3 probe = (room_position + n*.047 + vec3(4.,.0625,1.875))*32.;
	vec2 xz = clamp(probe.xz/vec2(288.,320.),vec2(.002),vec2(.998));
	float level = clamp(probe.y-.5,0.,94.999);
	vec4 field = mix(slice(xz,floor(level)),slice(xz,floor(level)+1.),fract(level));
	float shaded = work_lights ? field.g : field.b;
	float sky = (1.-field.a)*clamp(.58+.56*n.y,.054,1.);
	return vec2(max(.34,field.r*mix(1.007,shaded,.487)),sky);
}
float room_occlusion(vec3 n) {
	return room_light(n).x;
}
vec3 wet_bounce(vec3 diffuse, float sky) {
	return diffuse*sky*vec3(.083,.194,.278);
}
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// Projection follows the fabricated faces, including tilted fixtures.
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
