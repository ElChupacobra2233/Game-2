shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Hollow block under six or seven coats. The sheet knows the bond, the pores
// and which flake lets go first. The wear sheet knows where in the room it
// hangs: soot, ground water, knocks and the cracks along the joints.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap, repeat_disable;

const vec3 UPPER = vec3(.390,.366,.292);	// Off-white of 1974, gone yellow.
const vec3 LOWER = vec3(.056,.098,.086);	// Gloss, to be washed down.
const vec3 BEFORE = vec3(.150,.172,.128);	// What was on the wall until then.
const vec3 BARE = vec3(.215,.200,.168);
const vec3 SALT = vec3(.360,.345,.305);

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec2 at = wing_lay(p,g);
	vec2 dx = dFdx(at), dy = dFdy(at);
	// The sheet is six courses high. Each time it repeats it starts two blocks
	// further on, and every wall starts elsewhere in it.
	float band = floor(wing_shared(p,FRAGCOORD.xy).y/1.2);
	float wall = abs(g.x)>.7 ? (g.x>0. ? 1. : 4.) : (g.z>0. ? 0. : 3.);
	vec2 uv = vec2(at.x+.8*band+.4*wall,at.y)/vec2(2.4,1.2);
	vec4 coat = textureGrad(surface,uv,dx/vec2(2.4,1.2),dy/vec2(2.4,1.2));
	vec4 shape = textureGrad(relief,uv,dx/vec2(2.4,1.2),dy/vec2(2.4,1.2));
	vec4 pores = wing_grit(at,dx,dy);
	vec2 chart = vec2(0.);
	vec4 mark = room_chart(p,g,chart) ? texture(wear,chart*WING_WEAR) : vec4(.2,0.,.2,1.);
	float pixel = .5*length(abs(dx)+abs(dy));
	float tone = coat.r*2.;

	// The line at ninety centimetres was cut in by hand and has run here and there.
	float line = .9040+.0024*sin(at.x*5.1)+.0011*sin(at.x*23.)+.045*(coat.r-.5);
	float low = smoothstep(line+.0010+pixel,line-.0010-pixel,p.y);
	float seam = wing_hairline(p.y-line-.0022,.0030,pixel);
	vec3 albedo = mix(UPPER*pow(tone,1.7),LOWER*pow(tone,2.6),low);
	albedo = mix(albedo,albedo*vec3(.90,.80,.60),.7*mark.r*(1.-low));
	float rough = coat.a+mix(.045,-.215,low)+.05*pores.w;

	// Lost paint: first down to the coat before, then to the block.
	float split = (mark.a-.5)*.06;
	float loose = .0020+.050*mark.b*mark.b+.05*exp(-abs(split)/.010)+.10*mark.g*mark.g;
	vec2 due = pow(vec2(1.-loose,1.-.42*loose),vec2(6.));
	float gone = smoothstep(due.x,due.x+.05,coat.b);
	float deep = smoothstep(due.y,due.y+.06,coat.b);
	float rim = gone*(1.-gone)*4.;
	albedo = mix(albedo,mix(BEFORE,UPPER*.62,low)*(.8+.4*coat.r),gone);
	albedo = mix(albedo,BARE*(.86+.30*pores.z),deep);
	rough = mix(rough,.74,gone);
	rough = mix(rough,.92,deep);

	// Ground water leaves a brown edge. Where the wall never dried, salt grows
	// out of the joints and the pores as a powder and pushes the paint off.
	vec4 cloud = textureGrad(grit,at*1.7,dx*1.7,dy*1.7)*2.-1.;
	float damp = mark.g;
	albedo *= mix(vec3(1.),vec3(.70,.60,.46),smoothstep(.04,.42,damp));
	float seat = .34*shape.b+.24*(1.-shape.a)+.30*gone;
	float powder = smoothstep(.0,.30,damp*(1.10+seat)+.34*cloud.z+.16*pores.z-.66)*smoothstep(.02,.20,damp);
	albedo = mix(albedo,SALT*(.80+.24*pores.z+.16*cloud.w),.74*powder);
	rough = mix(rough,.95,max(powder,.5*smoothstep(.05,.45,damp)));

	// Soot in the pores, dust on ledges, and hands.
	float dirt = coat.g*(.55+.75*mark.r);
	albedo = mix(albedo,WING_SOOT,clamp(.92*dirt,0.,.95));
	albedo *= mix(vec3(1.),vec3(.44,.39,.32),clamp(mark.r*(1.02+.5*pores.z)-.02,0.,1.));
	albedo *= 1.-.30*rim-.35*seam*(1.-gone);
	rough = clamp(rough+.10*dirt+.10*mark.r,.12,.97);

	// A crack wanders in its joint, opens and closes, and draws in the soot.
	float open = wing_crack(split,.0026*cloud.z+.0007*pores.z,.0014+.0010*cloud.w,pixel);
	albedo *= 1.-.34*exp(-abs(split+.0026*cloud.z)/.0055);
	albedo = mix(albedo,vec3(.012,.011,.009),.88*open);
	vec2 slope = shape.rg*2.-1.;
	slope += pores.xy*mix(.10,.05,low)*(1.+1.5*max(deep,powder));
	// The edge of a flake stands off the wall.
	slope -= vec2(dFdx(gone)*dx.x+dFdy(gone)*dy.x,dFdx(gone)*dx.y+dFdy(gone)*dy.y)/max(dot(dx,dx)+dot(dy,dy),1e-9)*vec2(1.,-1.)*.00022;
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,clamp(slope,vec2(-.8),vec2(.8)));
	ROOM_SURFACE(albedo,rough,0.,shape.a*(1.-.7*open),vec3(0.))
}
