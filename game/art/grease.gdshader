shader_type spatial;
render_mode cull_disabled,depth_draw_never;

uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://desk/pencil/contact.gdshaderinc"
uniform bool hand_active;
uniform vec3 hand_tip;
varying vec3 world;
varying vec3 stock;

void vertex(){
	stock=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// The blunt core leaves channels of rubbed wax. The broken outside edge
// and the thin patches in the centre reveal the paper through the mark.
void fragment(){
	vec3 pulp=texture(rag,stock.xz*12.65).rgb-.5;
	vec3 fibre=texture(rag,stock.xz*4.64).rgb-.5;
	float t=UV.x;
	float lane=UV.y*2.-1.;
	float edge=abs(lane+pulp.y*.37+fibre.z*.4);
	float thumb=.75+.12*sin(17.*t+.4)+.085*sin(42.*t);
	float score=sin(lane*9.+sin(13.*t))*.052;
	float crease=UV2.x-.505-.187*UV2.y+.004*sin(UV2.y*13.);
	float dry=exp(-abs(crease)*599.);
	float pressure=thumb+fibre.z*.81+pulp.b*1.28+score-.11*dry;
	float fade=1.-smoothstep(.49,1.24,edge);
	float trace=smoothstep(.23,.93,pressure);
	ALPHA=clamp(fade*trace+.15*fade,.01,.94);
	ALBEDO=mix(vec3(.813,.232,.182),vec3(.593,.084,.082),clamp(pressure*.9,.0,1.))*(1.+fibre.z*.42);
	if(hand_active) ALBEDO*=map_hand_contact(world,hand_tip);
	vec3 slope=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(slope,NORMAL)<.0) slope=-slope;
	NORMAL=normalize(slope+mat3(VIEW_MATRIX)*vec3(pulp.r,.0,pulp.g)*.18);
	SPECULAR=.24;
	ROUGHNESS=.47+.16*fibre.b;
}
