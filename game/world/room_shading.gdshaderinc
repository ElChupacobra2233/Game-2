// 96 horizontal slices in a 12 by 8 atlas. Each texel stores ambient
// contact plus two soft directional fields, on duty and on standby.
uniform sampler2D occlusion : filter_linear, repeat_disable;
uniform bool work_lights = true;
varying vec3 room_position;
varying vec3 room_normal;
void vertex() {
	room_position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec3 slice(vec2 xz, float y) {
	vec2 tile = vec2(mod(y,12.),floor(y/12.));
	return texture(occlusion,(tile+xz)/vec2(12.,8.)).rgb;
}
float room_occlusion(vec3 n) {
	vec3 probe = (room_position + n*.047 + vec3(4.,.0625,1.875))*32.;
	vec2 xz = clamp(probe.xz/vec2(288.,320.),vec2(.002),vec2(.998));
	float level = clamp(probe.y-.5,0.,94.999);
	vec3 field = mix(slice(xz,floor(level)),slice(xz,floor(level)+1.),fract(level));
	float shaded = work_lights ? field.g : field.b;
	return max(.34,field.r*mix(1.007,shaded,.487));
}
