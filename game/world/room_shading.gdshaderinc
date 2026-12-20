// Contact shading baked from the footprint of Bellwether's permanent fixtures.
// The voxel stack stores 96 slices in a 12x8 atlas. Sampling two layers keeps
// the result continuous on slopes and works on GL without 3D texture support.
uniform sampler2D occlusion : filter_linear, repeat_disable;
varying vec3 room_position;
varying vec3 room_normal;
void vertex() {
	room_position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float slice(vec2 xz, float y) {
	vec2 tile = vec2(mod(y,12.),floor(y/12.));
	return texture(occlusion, (tile+xz)/vec2(12.,8.)).r;
}
float room_occlusion(vec3 n) {
	vec3 probe = (room_position + n*.047 + vec3(4.,.0625,1.875))*32.;
	vec2 xz = clamp(probe.xz/vec2(256.,320.), vec2(.002),vec2(.998));
	float level = clamp(probe.y-.5,0.,94.999);
	float ao = mix(slice(xz,floor(level)),slice(xz,floor(level)+1.), fract(level));
	return ao;
}
