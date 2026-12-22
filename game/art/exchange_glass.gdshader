shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

uniform sampler2D wax : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 span;

void vertex(){
	VERTEX+=NORMAL*.00014;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

// Thin cover glass, with a little dust caught where the mount holds the
// edges down. It is matt, as frames sold for offices were: neither the lamp
// nor the exit sign behind the chair leaves a picture of itself on it. The
// pencil mark is wax on top of it.
void fragment(){
	vec2 mark=(UV-origin)/span;
	vec4 ink=texture(wax,mark);
	ink.a*=step(0.,min(min(mark.x,mark.y),min(1.-mark.x,1.-mark.y)));
	vec3 dust=texture(rag,UV*vec2(1.37,.92)).rgb-.5;
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)*.667);
	float film=clamp((.030+.16*exp(-170.*edge))*(.93+.41*dust.b),.02,.4);
	film+=(1.-film)*.9*pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),5.);
	// Keep a trace of the red pigment when the one-millimetre stroke
	// resolves to a fraction of a pixel on the far edge of the desk.
	float distance_fade=clamp(max(fwidth(UV).x,fwidth(UV).y)*124.,0.,1.);
	float pigment=min(.98,ink.a*(.97+.46*distance_fade));
	ALPHA=film+(1.-film)*pigment;
	float ratio=pigment/max(.001,ALPHA);
	// What little the glass returns has to survive the blend.
	ROOM_SURFACE(mix(vec3(.10),room_linear(ink.rgb),ratio),mix(.62,.56,ratio),0.,1.,vec3(0.))
}
