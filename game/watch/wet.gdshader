shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// The oilskin that leans in behind the dispatcher on CAM 03.
uniform sampler2D cloth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform bool lining=false;
uniform float pitch = .0;
uniform float listening = .0;
varying vec3 patch;

void vertex(){
	// Flexible spine under the storm flap, with a little slack in the hood.
	patch=VERTEX;
	float weight=smoothstep(.81,1.343,VERTEX.y);
	float bend=pitch*weight;
	vec3 pivot=vec3(0.,.936,-.009);
	float shoulder=smoothstep(1.113,1.41,VERTEX.y);
	mat2 turn=mat2(vec2(cos(bend),sin(bend)),vec2(-sin(bend),cos(bend)));
	VERTEX.yz=pivot.yz+turn*(VERTEX.yz-pivot.yz);
	NORMAL.yz=turn*NORMAL.yz;
	VERTEX.x-=listening*.022*shoulder;
	VERTEX.z-=listening*.036*shoulder;
	VERTEX.y-=listening*.044*shoulder;
	room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 material_uv=patch.xy+patch.zy*vec2(.42,.27);
	vec3 dirt=texture(cloth,material_uv*3.8).rgb;
	vec3 wet=texture(rain,material_uv*vec2(3.01,2.2)).rgb;
	float rolls=smoothstep(.44,.74,wet.r);
	float beads=smoothstep(.557,.695,wet.g);
	float water=clamp(rolls*.37+beads+.74*wet.b,.0,1.);
	float skin=.72+.51*dirt.g+.22*wet.b;
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 normal=NORMAL;
	normal.xy+=vec2(.18*(wet.r-.48),.088*(wet.g-.48))*water+.084*(dirt.rg-.47);
	float rough=clamp(.50-.30*water,.13,.64);
	float open=1.;
	if(lining) {
		rough=.95;
		open=.25;
	} else {
		NORMAL=normalize(normal);
	}
	// Vertex colours in this model are linear.
	ROOM_SURFACE(COLOR.rgb*skin*.826,rough,0.,open,vec3(0.))
}
