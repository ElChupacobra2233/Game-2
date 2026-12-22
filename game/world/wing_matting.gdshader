shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Ribbed rubber. UV holds the metres to the nearest edge across the mat and
// along it. Dust lies in the grooves until somebody treads it flat.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;	// The painted block, for its flakes.
uniform sampler2D wear : filter_linear_mipmap, repeat_disable;

const float RIB = .0062;
const vec3 RUBBER = vec3(.0165,.0162,.0152);
const vec3 DUST = vec3(.088,.077,.059);
const vec3 YELLOW = vec3(.360,.215,.036);

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec2 at = p.xz;
	vec2 dx = dFdx(at), dy = dFdy(at);
	bool runner = p.x>3.05;		// The one before the board. Its ribs run along the board.
	float across = runner ? at.x : at.y;
	float step_ = length(vec2(runner ? dx.x : dx.y,runner ? dy.x : dy.y));
	vec4 pores = wing_grit(at,dx,dy);
	vec2 chart = (p.xz-WING_LOW.xz)/(WING_HIGH.xz-WING_LOW.xz);
	vec4 mark = texture(wear,WING_FLOOR.xy+clamp(chart,0.,1.)*WING_FLOOR.zw);
	vec4 torn = textureGrad(surface,at.yx*vec2(.83,1.9),dx.yx*vec2(.83,1.9),dy.yx*vec2(.83,1.9));
	float edge = min(UV.x,UV.y);
	float plain = 1.-smoothstep(.040,.046,edge);		// The border is smooth.
	float phase = across/RIB;
	float seen = (1.-smoothstep(.25,.75,step_/RIB))*(1.-plain);
	float wave = cos(phase*6.2831853);
	float groove = mix(.5,smoothstep(.15,-.65,wave),seen);
	float trod = mark.b;
	float settled = clamp(.36+.55*(torn.r-.5)*4.+.5*pores.z-.30*trod+.30*mark.r,0.,1.);
	float dust = clamp(settled*mix(.45,1.25,groove)*(1.-.55*plain)+.10,0.,1.);
	vec3 albedo = mix(RUBBER*(1.+.25*pores.z),DUST,dust*.62);
	float rough = mix(mix(.62,.46,trod),.93,dust);
	// Yellow was painted along the edge in the eighties. Heels have had most of it.
	float line = smoothstep(.0015,.003,edge)*(1.-smoothstep(.031,.034,edge+.003*(torn.r-.5)));
	// Long stretches are gone where feet turn. Elsewhere it is only thin.
	vec4 stretch = textureGrad(grit,at*.61,dx*.61,dy*.61)*2.-1.;
	float held = .80-.62*trod+.42*stretch.z;
	float kept = 1.-smoothstep(held,held+.16,torn.b*.55+.24+.16*pores.z);
	line *= kept;
	albedo = mix(albedo,YELLOW*(.62+.5*torn.r)*mix(1.,.55,dust),line);
	rough = mix(rough,.60+.25*dust,line);
	float steep = -sin(phase*6.2831853)*seen*.55;
	vec3 lean = runner ? vec3(1.,0.,0.) : vec3(0.,0.,1.);
	vec3 n = normalize(g-lean*steep*sign(g.y)+vec3(pores.x,0.,-pores.y)*.10);
	NORMAL = mat3(VIEW_MATRIX)*n;
	ROOM_SURFACE(albedo,clamp(rough,.2,.97),0.,mix(1.,.45,groove*seen),vec3(0.))
}
