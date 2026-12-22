shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// The oilskin that leans in behind the dispatcher on CAM 03 (tools/look/raincape.py).
//	relief		slope to the right and up, cavity, wear: the sheet of the coat in the lot
//	UV2			the place on it
//	CUSTOM0.r	how much of the room the place sees
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cloth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform bool lining=false;
uniform float pitch = .0;
uniform float listening = .0;
varying vec3 patch;
varying float open_;

void vertex(){
	// Flexible spine under the storm flap, with a little slack in the hood.
	patch=VERTEX;
	open_=CUSTOM0.r;
	float weight=smoothstep(.81,1.343,VERTEX.y);
	float bend=pitch*weight;
	vec3 pivot=vec3(0.,.936,-.009);
	float shoulder=smoothstep(1.113,1.41,VERTEX.y);
	mat2 turn=mat2(vec2(cos(bend),sin(bend)),vec2(-sin(bend),cos(bend)));
	VERTEX.yz=pivot.yz+turn*(VERTEX.yz-pivot.yz);
	NORMAL.yz=turn*NORMAL.yz;
	TANGENT.yz=turn*TANGENT.yz;
	BINORMAL.yz=turn*BINORMAL.yz;
	VERTEX.x-=listening*.022*shoulder;
	VERTEX.z-=listening*.036*shoulder;
	VERTEX.y-=listening*.044*shoulder;
	room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 colour=room_linear(COLOR.rgb);
	float rough=.95;
	float open=open_;
	if(lining || !FRONT_FACING) {
		// Felt that gives nothing back.
		colour*=.3;
		open*=.25;
	} else {
		vec4 form=texture(relief,UV2);
		// Water runs down what stands up in strings and lies on what is level.
		vec2 q=vec2(patch.x+patch.z*.77,patch.y+patch.x*.21);
		vec3 broad=texture(cloth,q*.9).rgb;
		float beside=patch.x*1.57+patch.z*2.07;
		float level=smoothstep(.45,.9,normalize(room_normal).y);
		float run=texture(rain,vec2(beside*1.3,patch.y*.19)).g;
		float bead=texture(rain,vec2(beside*3.1,patch.y*.47)).r;
		float string_=smoothstep(.50,.70,run)*(1.-level);
		// Old oilcloth is pale where it has been folded and rubbed.
		colour*=.72+.56*broad.g;
		colour=mix(colour,colour*1.7+vec3(.006),form.a*.6);
		rough=mix(.42,.52,form.a);
		rough=mix(rough,.16,clamp(.35*broad.b+.75*string_*smoothstep(.40,.62,bead)+.55*level,0.,1.));
		vec2 slope=(form.xy*2.-1.)*1.25+(vec2(broad.g,bead)-.5)*(.10+.20*string_);
		open*=mix(.35,1.,form.b);
		NORMAL=normalize(NORMAL+TANGENT*slope.x+BINORMAL*slope.y);
	}
	ROOM_SURFACE(colour,rough,0.,open,vec3(0.))
}
