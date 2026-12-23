shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Ribbed rubber. UV holds the metres to the nearest edge across the mat and
// along it. Soles keep the ribs bare and pack the dirt into the grooves. Where
// nobody stands one grey film lies over both.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;	// The painted block, for its flakes.
uniform sampler2D wear : filter_linear_mipmap, repeat_disable;

const float RIB = .0095;
const vec3 RUBBER = vec3(.0170,.0165,.0155);
const vec3 DUST = vec3(.104,.090,.068);
const vec3 YELLOW = vec3(.300,.186,.046);

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec2 at = p.xz;
	vec2 dx = dFdx(at), dy = dFdy(at);
	bool runner = p.x>3.05;		// The one before the board. Its ribs run along the board.
	vec2 lie = runner ? at.yx : at;		// Along a rib and across them.
	vec2 lx = runner ? dx.yx : dx, ly = runner ? dy.yx : dy;
	float step_ = length(vec2(lx.y,ly.y))/RIB;
	vec4 pores = wing_grit(at,dx,dy);
	vec2 chart = (p.xz-WING_LOW.xz)/(WING_HIGH.xz-WING_LOW.xz);
	vec4 mark = texture(wear,(WING_FLOOR.xy+clamp(chart,0.,1.)*WING_FLOOR.zw)*WING_WEAR);
	vec4 torn = textureGrad(surface,at.yx*vec2(.83,1.9),dx.yx*vec2(.83,1.9),dy.yx*vec2(.83,1.9));
	// Brooms and shoes have gone along the ribs, so the dirt lies in long streaks.
	const vec2 LONG = vec2(.34,1.55);
	vec4 broad = textureGrad(grit,lie*LONG,lx*LONG,ly*LONG)*2.-1.;
	float edge = min(UV.x,UV.y);
	float plain = 1.-smoothstep(.040,.046,edge);		// The border is smooth.
	float phase = lie.y/RIB;
	float seen = (1.-smoothstep(.14,.42,step_))*(1.-plain);		// Before they swim.
	float wave = cos(phase*6.2831853);
	float groove = mix(.42,smoothstep(.10,-.62,wave),seen);
	// Every groove has its own dirt, and streaks of it.
	float number = floor(phase);
	vec4 streak = textureGrad(grit,vec2(lie.x*1.3,number*.1731),vec2(lx.x*1.3,0.),vec2(ly.x*1.3,0.))*2.-1.;
	float trod = clamp(mark.b+.22*broad.x,0.,1.);
	float film = clamp(.44+.55*mark.r+.62*broad.z-.66*trod+.18*pores.z,0.,1.);
	float packed_ = clamp(.66+.36*mark.r+.55*streak.z*seen+.50*broad.z-.30*trod,0.,1.);
	float dust = mix(mix(film,packed_,groove),film,plain);
	vec3 albedo = mix(RUBBER*(1.+.25*pores.z),DUST*mix(vec3(1.),vec3(1.04,.95,.84),groove),dust*.78);
	float rough = mix(mix(.60,.40,trod*(1.-groove)),.94,dust);
	// Heels have dragged grey lines over it, all of them from one place.
	float drag = smoothstep(.72,.95,streak.x*.5+.5)*smoothstep(.25,.7,trod)*(1.-groove)*seen;
	albedo = mix(albedo,vec3(.070,.064,.054),.55*drag);
	// Yellow was painted along the edge in the eighties. Heels have had nearly all of it.
	float line = smoothstep(.0015,.003,edge)*(1.-smoothstep(.030,.034,edge+.004*(torn.r-.5)));
	// Long stretches are gone where feet turn. Elsewhere it is only thin.
	float held = .27-.55*trod+.62*broad.z;
	float kept = 1.-smoothstep(held,held+.16,pow(torn.b,.16667)*.55+.24+.16*pores.z);
	line *= kept;
	float black = smoothstep(.35,.85,torn.g+.5*trod+.3*broad.y);
	albedo = mix(albedo,YELLOW*(.42+.4*torn.r)*mix(1.,.45,max(.8*dust,black)),line);
	rough = mix(rough,.60+.25*dust,line);
	// The edge is cut at a slant and rubbed bare. It is the only place with a gloss.
	float slant = 1.-smoothstep(.010,.016,edge);
	albedo = mix(albedo,RUBBER*1.4,.72*slant);
	rough = mix(rough,.46+.10*pores.w,.7*slant);
	float steep = -sin(phase*6.2831853)*seen*.50;
	vec3 lean = runner ? vec3(1.,0.,0.) : vec3(0.,0.,1.);
	vec3 n = normalize(g-lean*steep*sign(g.y)+vec3(pores.x,0.,-pores.y)*.10);
	NORMAL = mat3(VIEW_MATRIX)*n;
	ROOM_SURFACE(albedo,clamp(rough,.2,.97),0.,mix(1.,.55,groove*seen),vec3(0.))
}
