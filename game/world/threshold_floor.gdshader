shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D pools : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float presence = 0.;
uniform float density = .82021;
uniform vec4 pigment : source_color = vec4(1.);
uniform float relief = .002;

void fragment() {
	vec3 n=normalize(room_normal);
	vec4 floor_tile=finish_sample(n,room_position*density);
	vec3 to_eye=normalize(CAMERA_POSITION_WORLD-room_position);
	float flood=storm.y;
	float ao=room_occlusion(n);
	vec2 st=(room_position.xz-vec2(-.89,4.))/vec2(1.78,4.);
	vec4 map=texture(pools,st,-.39);
	float depth=.205*storm.x+.485*flood;
	float seam=map.b-depth*.073+.15*smoothstep(6.6,7.59,room_position.z);
	float coat=exp(-length((room_position.xz-vec2(-.724,5.66))*vec2(4.9,2.52)));
	float water=smoothstep(.951-depth,.981-depth,seam+coat*.33);
	water=max(water,smoothstep(.087,.577,map.a));
	float coat_sheen=.64*coat;
	float gloss=mix(floor_tile.a,.185,water*.94);
	vec2 slope=map.rg-.5;
	vec3 rippled=normalize(vec3(slope.x*.79,1.,slope.y*.93));
	vec3 reflected=reflect(-to_eye,rippled);
	// Project the actual pane outline into the wet layer. At grazing
	// angles each irregular patch carries a different part of the sky.
	vec3 hit=room_position+reflected*((7.957-room_position.z)/max(.01,reflected.z));
	vec2 extent=abs(hit.xy-vec2(.0,1.604));
	float frame=1.-smoothstep(.319,.567+gloss*.12,max(extent.x,extent.y));
	float shadow=1.-smoothstep(.16,.402,length((hit.xy-vec2(-.047,1.48))*vec2(1.,.673)));
	float glint=frame*(1.-shadow*presence*.74)*smoothstep(.0,.45,reflected.z);
	float under=exp(-abs(hit.y)*2.9)*(1.-smoothstep(.422,.723,abs(hit.x)))*smoothstep(.0,.54,reflected.z);
	vec3 to_lamp=normalize(vec3(.632,1.863,7.075)-room_position);
	float ray=max(0.,dot(reflected,to_lamp));
	float bulb=(pow(ray,32.)*.315+pow(ray,315.)*.72)*storm.w;
	float cut=pow(1.-clamp(to_eye.y,0.,1.),1.19);
	float penumbra=exp(-abs(hit.x)*3.37)*exp(-abs(hit.y)*.61);
	float silver=.467*glint+.414*under+.46*penumbra;
	vec3 blue=vec3(.347,.511,.712)*(1.+storm.z);
	vec3 warm=vec3(1.,.288,.059);
	vec3 sheen=blue*silver+warm*bulb;
	ALBEDO=floor_tile.rgb*pigment.rgb*ao*(.99-.274*water+.25*cut);
	EMISSION=(.094+.93*water)*(.473+cut)*sheen+floor_tile.rgb*vec3(.088,.068,.046)*ao;
	EMISSION+=vec3(.283,.481,.553)*map.a*(.069+glint*.46+bulb*.41+silver*.45);
	EMISSION+=vec3(.13,.063,.009)*coat_sheen*water*storm.w;
	ROUGHNESS=gloss;
	METALLIC=.024;
	SPECULAR=.32;
	vec3 tiled=finish_normal(NORMAL,VERTEX,floor_tile.rgb,relief);
	NORMAL=normalize(mix(tiled,mat3(VIEW_MATRIX)*rippled,.735*water));
}
