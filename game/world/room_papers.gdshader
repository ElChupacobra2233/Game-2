shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"

// Board, paper and cloth along the walls, all from one printed sheet that
// tools/station/room_papers.py ages. Its alpha is roughness. COLOR.rgb is the
// shelter and dirt of the point, COLOR.a is 0 on a cut or crushed edge, and
// UV2.y the dust that lies on faces turned up.
const vec3 DUST = vec3(.098,.090,.074);

void fragment() {
	vec4 stock = texture(surface,UV);
	vec4 shade = clamp(COLOR,0.,1.);
	vec3 tone = room_linear(shade.rgb);
	float open = max(max(tone.r,max(tone.g,tone.b)),.004);
	float cut = 1.-shade.a;
	vec3 colour = mix(room_linear(stock.rgb),vec3(.27,.19,.095),.42*cut*cut)*tone/open;
	float dust = clamp(UV2.y,0.,1.)*smoothstep(.55,.95,room_normal.y)*.62;
	colour = mix(colour,DUST,dust);
	NORMAL = finish_normal(NORMAL,VERTEX,stock.rgb,.0007);
	ROOM_SURFACE(colour,mix(stock.a,.95,dust),0.,open,vec3(0.))
}
