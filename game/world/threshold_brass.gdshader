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
	ALBEDO=brass*local.x;
	EMISSION=gleam*(.139+.684*polished)+brass*(.039+.049*polished);
	SPECULAR=.289;
	METALLIC=.529;
	ROUGHNESS=clamp(metal.a+.034,.231,.778);
	NORMAL=worn;
}
