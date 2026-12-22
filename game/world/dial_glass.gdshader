shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define ROOM_OWN_LIGHT
#include "res://world/room_light.gdshaderinc"
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;

// The domed glass of the office clock. It adds what the room sends back at
// this angle to the lit dial behind it.
void fragment() {
	vec2 p = 2.*(UV-.5);
	vec3 smear = texture(wear,UV*1.7).rgb;
	vec3 g = normalize(room_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-room_position);
	g = dot(g,v)<0. ? -g : g;
	vec3 n = normalize(g+(mat3(MODEL_MATRIX)*vec3(p*vec2(.21,-.21),0.))/.932);
	RoomLight room = room_lit(room_position,g,n,reflect(-v,n));
	float facing = clamp(dot(n,v),.03,1.);
	float edge = smoothstep(.924,1.,length(p));
	vec3 returned = room.around*(.04+.96*pow(1.-facing,5.))+room.falling*(.006*smear.r+.05*edge);
	vec3 dial = room.falling*.42;
	ALBEDO = vec3(0.);
	EMISSION = room_display(dial+returned)-room_display(dial);
	ROUGHNESS = 1.;
	SPECULAR = 0.;
}

void light() {
}
