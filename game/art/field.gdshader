shader_type spatial;
render_mode cull_disabled;
uniform bool lamp_on=true;
#include "res://desk/pencil/contact.gdshaderinc"

uniform sampler2D stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(.995,.937,.925);
uniform vec3 hand_tip;
uniform bool hand_active;
uniform vec3 bus_feet;
uniform float lift;
uniform float heading;
uniform vec2 fall;
varying vec3 world;
varying vec3 local;

void vertex(){
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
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
	if(lamp_on){
		// The lamp projects the high body and the short engine differently.
		// The broad synthetic penumbra fills in under the shadow map bias.
		float penumbra=.008+lift*.47;
		float top=rolled_edge(q-vec2(-.006,0.)-fall*(.018+lift),vec2(.031,.0104),.005);
		float mid=rolled_edge(q-vec2(-.006,0.)-fall*(.009+lift),vec2(.031,.0101),.005);
		float hood=rolled_edge(q-vec2(.029,0.)-fall*(.007+lift),vec2(.008,.0082),.004);
		float cast=1.-smoothstep(-.005,penumbra,min(min(top,mid),hood));
		shade+=cast*(.379-lift*4.)*(1.-under*.55);
	}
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
	if(abs(d.x)<.22 && abs(d.z)<.145) base*=bus_shade(d);
	if(hand_active) base*=map_hand_contact(world,hand_tip);
	ALBEDO=base;
	if(lamp_on){
		// The cloth-bound survey receives a softer reflection from the
		// amber desk underside. Keep it aligned with the oak and the lamp.
		vec2 d_lamp=(world.xz-vec2(-.152,.202))*vec2(2.079,2.38);
		float bounced=exp(-dot(d_lamp,d_lamp));
		EMISSION=base*vec3(.229,.151,.083)*bounced;
	}
	// Hands have burnished patches along the worn folds. Keep the
	// printed shadows open and the unworked fibres nearly matte.
	float burnish=clamp(.40+grain.b*.82+pulp.z*.48+crest*.28,.0,1.);
	SPECULAR=.149+.124*burnish;
	ROUGHNESS=.886-.214*burnish;
}
