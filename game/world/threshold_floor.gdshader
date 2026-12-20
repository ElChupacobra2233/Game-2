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
	float ao=room_occlusion(n);
	vec2 st=(room_position.xz-vec2(-.89,4.))/vec2(1.78,4.);
	vec4 map=texture(pools,st,-.39);
	float depth=.211*storm.x+.484*storm.y;
	float seam=map.b-depth*.073+.057*smoothstep(6.6,7.59,room_position.z);
	// Splash collects against the cool foot of the record case and
	// the raised threshold strip. Leave the absorbent carpet uncoated.
	vec2 foot=(room_position.xz-vec2(.502,4.898))*vec2(6.74,3.161);
	foot+=.27*(map.rg-.5);
	float pool=exp(-dot(foot,foot));
	float channel=exp(-abs(room_position.z-4.156)*8.4-abs(room_position.x-.187)*3.4);
	float apron=1.-smoothstep(4.07,4.48,room_position.z);
	float coat=exp(-length((room_position.xz-vec2(-.724,5.66))*vec2(4.9,2.52)));
	float water=smoothstep(.945-depth,1.026-depth,seam+coat*.31+pool*.267+channel*.173);
	water=max(water,smoothstep(.104,.685,map.a));
	// There is no perfect mirror on this floor. Narrow channels in the
	// grout interrupt the image and draw it into the wax on either side.
	float gloss=mix(floor_tile.a,.193,water*.91);
	// The centre is still. Elongate the specular edge around each
	// shallow pool instead of spreading noise through its reflection.
	float basin=smoothstep(.683,.861,seam+pool*.296+channel*.131);
	float boundary=water*(1.-water);
	float mud=smoothstep(.32,.5,floor_tile.b*1.221+floor_tile.a*.439);
	vec2 slope=(map.rg-vec2(.494))*(1.-.409*basin);
	vec3 film=normalize(vec3(slope.x*.74,1.,slope.y*.88));
	vec3 reflected=reflect(-to_eye,film);
	float side=smoothstep(.04,.48,reflected.z);
	vec3 hit=room_position+reflected*((7.957-room_position.z)/max(.015,reflected.z));
	vec2 extent=abs(hit.xy-vec2(.0,1.604));
	float frame=1.-smoothstep(.27,.574+gloss*.12,max(extent.x,extent.y));
	float visitor=1.-smoothstep(.153,.434,length((hit.xy-vec2(-.047,1.48))*vec2(1.,.673)));
	float glint=frame*(1.-visitor*presence*.74);
	// Cold light under the jamb is wider at the contact than the
	// projected pane. The two overlap along a damp seam, never on carpet.
	float under=exp(-abs(hit.y-.036)*3.53)*(1.-smoothstep(.307,.694,abs(hit.x)));
	float streak=exp(-abs(hit.x)*4.66-abs(hit.y-.446)*.614);
	float haze=exp(-abs(hit.x)*2.38-abs(hit.y-1.165)*.481);
	float silver=side*(.598*glint+.257*under+.561*streak+.185*haze);
	// Warm light tracks the wire cage. An elongated low-frequency smear
	// comes from the same worn grain as the reflections at the door.
	vec3 to_lamp=normalize(vec3(.632,1.863,7.075)-room_position);
	float ray=max(0.,dot(reflected,to_lamp));
	float smear=exp(-abs(reflected.x-to_lamp.x)*19.-abs(reflected.y-to_lamp.y)*2.31);
	float rub=abs(floor_tile.a-.504)+.73*length(slope);
	vec2 joints=abs(fract(room_position.xz/.3048+.5)-.5);
	float joint=1.-smoothstep(.004,.041,min(joints.x,joints.y));
	float scrape=smoothstep(.028,.157,rub)*(1.-.737*joint);
	float left=exp(-abs(room_position.x-.397)*5.1-abs(room_position.z-6.43)*1.31);
	smear*=.653+1.263*scrape+.284*left;
	float bulb=(pow(ray,48.)*.187+pow(ray,338.)*.311+smear*.523*side)*storm.w;
	float cut=pow(1.-clamp(to_eye.y,0.,1.),1.19);
	vec3 blue=vec3(.366,.529,.714)*(1.+storm.z);
	vec3 warm=vec3(1.,.311,.096);
	// Along a drying tile only the lower side of each abrasion is
	// still wet. The scratches break up the highlights as the eye moves.
	silver*=(.711+.766*scrape)*(1.-.246*joint);
	float incandescent=exp(-abs(hit.x-.773)*4.1-abs(hit.y-1.82)*1.978)*storm.w;
	// A dark fringe immediately under the metal support, a soft cold
	// reflection outside it, then scattered points of colour in the
	// water along the raised trim. The light stays on this side of it.
	float shadow=1.-pool*.628*smoothstep(.476,.606,room_position.x);
	float glimmer=1.-smoothstep(.017,.148,length(slope));
	float spill=pool*(.286+scrape*.258)+channel*(.126+scrape*.198);
	float throwback=(.157*side+.117*glimmer+.038*mud)*spill;
	vec3 sheen=blue*silver+warm*bulb;
	sheen+=warm*incandescent*.223*side;
	sheen+=blue*throwback*(.53+.47*side)*(.659+.241*storm.x+.191*storm.y);
	sheen+=blue*boundary*side*(.031+.087*silver);
	ALBEDO=floor_tile.rgb*pigment.rgb*ao*(.994-.414*water+.21*cut)*shadow;
	EMISSION=(.036+.948*water)*(.413+cut)*sheen+floor_tile.rgb*vec3(.078,.062,.045)*ao;
	EMISSION+=warm*bulb*left*(.063+.227*scrape)*(1.-water);
	EMISSION+=map.a*(vec3(.321,.469,.556)*(.082+silver*.77)+warm*bulb*.621);
	EMISSION+=vec3(.088,.043,.009)*coat*water*storm.w;
	// The toe kick is dark. The wet vinyl in front of it catches the
	// cool underside of the case in small, discontinuous fragments.
	EMISSION+=vec3(.091,.196,.284)*pool*water*(.044+.083*scrape+.048*glimmer);
	EMISSION*=shadow*(1.-.237*apron);
	ROUGHNESS=gloss;
	METALLIC=.024;
	SPECULAR=.237;
	vec3 tiled=finish_normal(NORMAL,VERTEX,floor_tile.rgb,relief);
	NORMAL=normalize(mix(tiled,mat3(VIEW_MATRIX)*film,.746*water));
}
