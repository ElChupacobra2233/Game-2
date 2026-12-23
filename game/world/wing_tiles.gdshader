shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Nine inch asphalt tile. The wax has yellowed where nobody treads and is long
// gone from the way between door, board and console.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap, repeat_disable;

const float TILE = .2286;
const vec3 BODY = vec3(.074,.062,.047);
const vec3 LATER = vec3(.094,.060,.040);	// A few were replaced from another box.
const vec3 WAX = vec3(.128,.086,.034);

// Middle and half the size of the two mats that lie on it.
const vec4 RUNNER = vec4(3.652,6.046,.4785,1.1950);
const vec4 STAND = vec4(2.180,5.188,.6955,.4200);

float beside(vec2 at, vec4 mat_) {
	vec2 q = abs(at-mat_.xy)-mat_.zw;
	return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.);
}

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec2 at = p.xz;
	vec2 dx = dFdx(at), dy = dFdy(at);
	float pixel = .5*length(abs(dx)+abs(dy));
	vec2 number = floor(at/TILE);
	// The sheet holds sixty-four tiles. Turn whole tiles about so that no two
	// stretches of the floor are alike.
	vec2 span = vec2(8.*TILE);
	vec4 body = textureGrad(surface,at/span,dx/span,dy/span);
	vec4 shape = textureGrad(relief,at/span,dx/span,dy/span);
	vec4 pores = wing_grit(at,dx,dy);
	vec2 chart = vec2(0.);
	vec4 mark = room_chart(p,g,chart) ? texture(wear,chart*WING_WEAR) : vec4(.4,0.,.3,1.);
	float own = wing_hash(number+vec2(3.,11.));

	float path = mark.b;
	vec3 stock = own>.93 ? LATER : BODY*(1.+.30*(fract(own*17.)-.5));
	vec3 albedo = stock*exp((body.r-.5)*3.9);
	// Feet have ground the streaks out of it and left it dull and grey.
	float worn = smoothstep(.12,.85,path+.20*(body.a-.6)*4.+.10*pores.z);
	albedo = mix(albedo,mix(vec3(dot(albedo,vec3(.3,.6,.1))),stock,.45)*vec3(1.16,1.14,1.10),.62*worn);
	float film = clamp(body.g*1.5+.35*mark.r-.10,0.,1.)*(1.-.92*worn);
	albedo = mix(albedo,WAX,.42*film);
	float rough = mix(mix(.52,.34,film),.63+.10*(body.a-.6),worn)+.07*pores.w;

	float gap = body.b;
	albedo = mix(albedo,vec3(.010,.009,.007),.94*gap);
	// Dirt that mops have pushed to the walls and into the joints.
	float dirt = clamp(mark.r*(.88+.45*pores.z)+shape.b*(.25+.6*mark.r),0.,1.);
	albedo = mix(albedo,vec3(.034,.028,.020),.74*dirt);
	rough = mix(rough,.90,.75*dirt);
	// Lime where the slab has dripped.
	float lime = smoothstep(.08,.62,mark.g+.14*pores.z+.10*(body.a-.6));
	albedo = mix(albedo,vec3(.180,.170,.148),.36*lime);
	rough = mix(rough,.80,.7*lime);

	float split = (mark.a-.5)*.06;
	float open = wing_crack(split,.012*(body.r-.5),.0016,pixel);
	albedo = mix(albedo,vec3(.008),.9*open);
	// Wet shoes come in from the hall and cross to the board. The film they leave
	// lies in the low places of every tile and has dried at the joints.
	float damp = smoothstep(.38,.78,.55*smoothstep(.10,.62,path)+.62*body.a+.16*pores.z-.10*mark.r)*(1.-.8*gap)*(1.-dirt*.6);
	albedo *= 1.-.34*damp;
	rough = mix(rough,.24+.05*pores.w,.82*damp);
	// The mats lie close on it. One corner of the runner has curled.
	float near = min(beside(at,RUNNER),beside(at,STAND));
	float curl = max(0.,1.-length(at-RUNNER.xy+RUNNER.zw)/.34);
	float under = exp(-max(near,0.)/(.008+.030*curl))*mix(1.,.8,curl);
	albedo = mix(albedo,vec3(.026,.022,.016),.55*exp(-max(near,0.)/.022)*(.5+.6*body.a));
	vec2 slope = (shape.rg*2.-1.)*(1.-.45*worn)+pores.xy*mix(.035,.09,worn);
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,slope);
	ROOM_SURFACE(albedo,clamp(rough,.16,.97),0.,shape.a*(1.-.6*open)*(1.-.72*under),vec3(0.))
}
