shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://desk/pencil/contact.gdshaderinc"

uniform sampler2D stock : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crumple : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(.995,.937,.925);
uniform vec3 hand_tip;
uniform bool hand_active;
uniform vec3 bus_feet;
uniform float lift;
uniform float heading;
uniform vec2 fall;
varying vec3 local;

// PLEATS and WAIST of desk_map.gd, as a share of the sheet.
const float PLEATS[7] = float[7](.125,.25,.381944,.506944,.625,.743056,.868056);
const float WAIST = .489583;
const vec2 SHEET = vec2(.760,.506667);

void vertex(){
	local=VERTEX;
	room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float rolled_edge(vec2 p,vec2 half_size,float radius){
	vec2 q=abs(p)-half_size+vec2(radius);
	return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
}

float bus_shade(vec3 d){
	vec2 q=mat2(vec2(cos(heading),sin(heading)),vec2(-sin(heading),cos(heading)))*d.xz;
	float feather=.005+lift*.54;
	float apron=rolled_edge(q-vec2(-.001,0.),vec2(.036,.011),.006);
	float under=1.-smoothstep(-.003,feather,apron);
	vec2 axle=vec2(abs(q.x-.00365)-.02565,abs(q.y)-.009);
	vec2 sole=axle/(vec2(.0039,.0035)+lift*.56);
	float rubber=exp(-dot(sole,sole));
	float shade=(.695*under+.64*rubber)*exp(-lift*75.);
	return max(.08,1.-shade);
}

// The light that was traced for the wood stops at the front edge of the desk,
// where the sheet runs on. Cross over to the light in the air before it does.
vec3 over_the_lip(vec3 n,vec3 v){
	vec3 p=room_position;
	float lip=smoothstep(.455,.530,p.z);
	float down=smoothstep(.540,.600,p.z);
	if(lip<=0. || down>=1.) return vec3(0.);
	vec3 g=room_unit(room_normal,n);
	g=dot(g,n)<0. ? -g : g;
	vec3 r=reflect(-v,n);
	RoomLight air=room_lit(vec3(p.x,max(p.y,mix(.7942,p.y,down)),p.z),g,n,r);
	return (air.falling-room_lit(p,g,n,r).falling)*lip;
}

void fragment(){
	// The nearest crease, in metres to the right of it, and which it is.
	float off=1.;
	float which=0.;
	for(int i=0;i<7;i++){
		float d=(UV.x-PLEATS[i])*SHEET.x;
		if(abs(d)<abs(off)){off=d;which=float(i);}
	}
	float across=(UV.y-WAIST)*SHEET.y;
	bool far=across<0.;
	// Odd creases rise on the far half and even ones on the near half.
	float rises=(mod(which,2.)>.5)==far ? 1. : 0.;
	float panel=which+step(0.,off);

	vec3 pulp=texture(rag,local.xz*12.65).rgb-.5;
	vec3 grain=texture(rag,local.xz*3.82+vec2(.24,.18)).rgb-.5;
	vec3 base=texture(stock,UV).rgb*tint*COLOR.rgb;
	// Each panel was handled on its own, so none repeats its neighbour.
	vec2 shift=vec2(fract(panel*.618),fract(panel*.382+(far?.0:.47)));
	vec2 turn=far ? local.xz : local.zx*vec2(1.,-1.);
	vec3 wrinkle=texture(crumple,turn*4.1667+shift).rgb;
	vec2 bend=wrinkle.rg-.498;
	bend=far ? bend : vec2(-bend.y,bend.x);

	float edge=min(min(UV.x,1.-UV.x)*SHEET.x,min(UV.y,1.-UV.y)*SHEET.y);
	float fray=exp(-edge*2050.);
	float crack=wrinkle.b*smoothstep(.0,.35,pulp.z+.22);
	base=mix(base,vec3(.86,.795,.657),clamp(.42*crack+fray*(.18+.45*pulp.z),0.,.8));
	// Grime collects in the gutters and hands polish the crests.
	float gutter=exp(-abs(off)*300.)*(1.-rises);
	float crest=exp(-abs(off)*190.)*rises;
	base*=1.+pulp.z*.148+grain.z*.20;
	base*=1.-vec3(.20,.24,.30)*gutter*(.6+.8*grain.z);

	// Within a few millimetres of a crease the sheet is two flat planes.
	// The mesh rounds that off between its vertices, so take the plane.
	vec3 plane=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	plane=dot(plane,NORMAL)<0. ? -plane : plane;
	float broken=max(1.-smoothstep(.0030,.0056,abs(off)),1.-smoothstep(.0028,.0054,abs(across)));
	vec3 n=normalize(mix(NORMAL,plane,broken));
	vec2 curl=pulp.rg*.095+grain.rg*.070+bend*1.15;
	NORMAL=normalize(n-mat3(VIEW_MATRIX)*vec3(curl.x,.0,curl.y));

	vec3 d=local-bus_feet;
	float cavity=1.-.22*gutter;
	if(abs(d.x)<.22 && abs(d.z)<.145) cavity*=bus_shade(d);
	if(hand_active) cavity*=map_hand_contact(room_position,hand_tip);
	// Hands have burnished patches along the worn folds. Keep the
	// printed shadows open and the unworked fibres nearly matte.
	float burnish=clamp(.40+grain.b*.82+pulp.z*.48+crest*.36,.0,1.);
	ROOM_SURFACE(room_linear(base)*vec3(.92,.90,.86),.886-.234*burnish,0.,cavity,vec3(0.))
	room_seen=max(vec3(0.),room_seen+room_base*over_the_lip(mat3(INV_VIEW_MATRIX)*NORMAL,normalize(mat3(INV_VIEW_MATRIX)*VIEW)));
	IRRADIANCE=vec4(room_seen,1.);
}
