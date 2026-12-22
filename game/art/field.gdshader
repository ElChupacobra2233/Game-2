shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://desk/pencil/contact.gdshaderinc"

uniform sampler2D stock : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(.995,.937,.925);
uniform vec3 hand_tip;
uniform bool hand_active;
uniform vec3 bus_feet;
uniform float lift;
uniform float heading;
uniform vec2 fall;
varying vec3 local;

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

void fragment(){
	vec3 pulp=texture(rag,local.xz*12.65).rgb-.5;
	vec3 base=texture(stock,UV).rgb*tint*COLOR.rgb;
	vec3 grain=texture(rag,local.xz*3.82+vec2(.24,.18)).rgb-.5;
	// Except near the fold the paper lies softly against a rough desk.
	// Raised fibres brighten the worn peaks and catch the light at a slant.
	float u=UV.x;
	float v=UV.y;
	float hinge=u-.505-.187*v+.004*sin(v*13.);
	float west=u-.232-.012*v+.004*cos(13.*v);
	float east=u-.759+.004*sin(12.*v);
	float land=v-.508+.013*sin(7.*u);
	float seam=min(min(abs(hinge),abs(west)),min(abs(east),abs(land)*.667));
	float worn=exp(-seam*710.);
	float edge=min(min(u,1.-u),min(v,1.-v)*.667);
	float fray=exp(-edge*1550.);
	base=mix(base,vec3(.86,.795,.657),clamp(worn*(.32+pulp.z)+fray*(.18+.45*pulp.z),.0,.81));
	// The lip catches amber on one face, and shades the other.
	float crease=abs(hinge)<abs(west) ? hinge : west;
	crease=abs(crease)<abs(east) ? crease : east;
	crease=abs(crease)<abs(land)*.667 ? crease : -land*.667;
	float crest=exp(-abs(crease)*128.);
	float slant=sign(crease)*crest;
	float toner=smoothstep(.1,.45,dot(base,vec3(.3,.59,.11)));
	base*=1.+pulp.z*.148+grain.z*.238;
	base*=1.+slant*(.067+.046*grain.z)*toner;
	base+=vec3(.016,.015,.012)*crest*toner;
	vec2 curl=pulp.rg*.095+grain.rg*.082;
	curl.x+=sign(hinge)*exp(-abs(hinge)*285.)*.087;
	curl.x+=sign(west)*exp(-abs(west)*350.)*.126;
	curl.x+=sign(east)*exp(-abs(east)*350.)*.111;
	curl.y+=sign(land)*exp(-abs(land)*235.)*.082;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(curl.x,.0,curl.y));
	vec3 d=local-bus_feet;
	float cavity=1.;
	if(abs(d.x)<.22 && abs(d.z)<.145) cavity*=bus_shade(d);
	if(hand_active) cavity*=map_hand_contact(room_position,hand_tip);
	// Hands have burnished patches along the worn folds. Keep the
	// printed shadows open and the unworked fibres nearly matte.
	float burnish=clamp(.40+grain.b*.82+pulp.z*.48+crest*.28,.0,1.);
	ROOM_SURFACE(room_linear(base)*vec3(.92,.90,.86),.886-.214*burnish,0.,cavity,vec3(0.))
}
