shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform bool caged = true;
uniform float density = 4.3668;

void fragment() {
	vec3 n=normalize(room_normal);
	vec4 metal=finish_sample(n,room_position*density);
	vec2 local=room_light(n);
	vec3 worn=finish_normal(NORMAL,VERTEX,metal.rgb,.00029);
	vec3 face=normalize(mat3(INV_VIEW_MATRIX)*worn);
	vec3 reflected=reflect(normalize(room_position-CAMERA_POSITION_WORLD),face);
	float polished=1.-smoothstep(.261,.536,metal.a);
	vec3 brass=metal.rgb*vec3(1.,.972,.857);
	float shadow=1.;
	// The bare rail is polished where the collars run across it. The
	// machined bore remains shaded once the tip has withdrawn.
	vec2 shaft=room_position.yz-vec2(1.168,7.884);
	float radius=length(shaft);
	float d=room_position.x;
	float guide=min(min(abs(d-.536),abs(d-.468)),min(abs(d-.275),abs(d-.229)));
	if(radius<.026 && d>.109 && d<.591) {
		float inside=(1.-smoothstep(.015,.018,radius))*step(.004,-dot(n.yz,shaft));
		float shoulder=(1.-smoothstep(.016,.024,guide))*(1.-smoothstep(.0146,.018,radius));
		shadow=(1.-.73*inside)*(1.-.413*shoulder);
		float shine=1.-smoothstep(.0141,.018,radius);
		polished=mix(polished,max(.52,polished),shine*.29);
		brass=mix(brass,brass*vec3(1.121,1.16,1.224),shine);
	}
	// The high point of the round handle is rubbed by palms. Dark
	// verdigris stays in the narrow recess behind the key face.
	float knob=length(room_position.xy-vec2(.381,.994));
	if(knob<.061 && room_position.z<7.907) {
		float rub=smoothstep(.053,.077,7.957-room_position.z);
		float groove=1.-smoothstep(.001,.0048,abs(knob-.022));
		shadow*=1.-.323*groove*rub;
		polished=min(.971,polished+.219*rub-.046*groove);
	}
	// Glints are tied to the actual cage and the diffuse blue light just
	// in front of the pane. Both travel with the viewer around the knob.
	vec3 blue=normalize(vec3(-.07,1.791,7.518)-room_position);
	float sky=pow(max(0.,dot(reflected,blue)),11.);
	vec3 gleam=vec3(.202,.31,.39)*sky;
	if(caged) {
		vec3 lamp=normalize(vec3(.632,1.863,7.075)-room_position);
		float lamp_ray=max(0.,dot(reflected,lamp));
		gleam+=vec3(.823,.494,.237)*(.52*pow(lamp_ray,33.)+.66*pow(lamp_ray,117.));
	}
	ALBEDO=brass*local.x*shadow;
	EMISSION=(gleam*(.144+.731*polished)+brass*(.037+.043*polished))*shadow;
	SPECULAR=.309*shadow;
	METALLIC=.529;
	ROUGHNESS=clamp(metal.a+.034,.231,.778);
	NORMAL=worn;
}
