shader_type spatial;
#include "res://desk/desk_light.gdshaderinc"
uniform sampler2D timber : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slope : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D board : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_adjust : hint_range(-.15,.5) = .0;
uniform float ridge_strength : hint_range(.0,2.) = 1.43;

// Where the seven strips meet, as a share of the depth of the top.
const float SEAM[6] = float[6](.15375,.264375,.42375,.55375,.7175,.84125);

// Quartered oak under old varnish. planes.png holds the slope of the strips
// in red and green, and in blue where sleeves have polished the film. The
// alpha of grain.png is dust. board.png is the grain as near as it is seen.
void fragment() {
	float top = step(.7,room_normal.y);
	// The front nosing has continuous grain. It doesn't carry equipment marks.
	vec2 at = vec2(UV.x,mix(.959+(UV.y-.23)*.43,UV.y,top));
	vec4 plate = texture(timber,at);
	vec3 pigment = plate.rgb*vec3(.986,1.083,1.078);
	vec3 planes = texture(slope,at).rgb;

	// Every strip was sawn from another place, and laid as it came.
	float strip = 0.;
	for (int i=0; i<6; i++) strip += step(SEAM[i],at.y);
	float turned = mod(strip,2.)>.5 ? -1. : 1.;
	vec2 metres = at*vec2(2.633,1.034);
	vec2 dx = dFdx(metres)*3.90625;
	vec2 dy = dFdy(metres)*3.90625;
	vec4 near = textureGrad(board,metres*3.90625*vec2(turned,1.)+vec2(strip*.371,strip*.437),dx*vec2(turned,1.),dy*vec2(turned,1.));
	vec2 fibre = (near.rg-.498)*vec2(turned,1.);

	vec2 grain = (planes.rg-.498)*.803*ridge_strength;
	vec3 tilt = (vec3(grain.x,0.,grain.y)-vec3(fibre.x,0.,fibre.y)*.92)*top;
	tilt.x -= fibre.x*.9*(1.-top);
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(normalize(room_normal)+tilt));

	// Bare wood shows first where the film was thin or cut.
	float bare = clamp((planes.b-.60)*3.2,0.,1.);
	float film = near.a;
	pigment = mix(pigment,vec3(dot(pigment,vec3(.299,.587,.114))),.23)*mix(.78,.89,top);
	vec3 base = room_linear(pigment)*mix(1.,near.b*2.,.92);

	// Smears and buckle marks are a hand wide here, not a finger.
	vec3 q = vec3(metres.x*.83+metres.y*.19,0.,metres.y*.83-metres.x*.19)*.62;
	DeskTouch marks = desk_handled(q,vec3(0.,1.,0.),mat3(VIEW_MATRIX));
	float rough = clamp(planes.b+roughness_adjust,.185,.88)+(.80-film)*.20+marks.grease*.13*(1.-bare);
	float pores = 1.-smoothstep(.03,.17,length(grain))*.20-(1.-smoothstep(.35,.75,near.b*2.))*.35;
	float dust = plate.a*(.012+.040*marks.dust)*top+.004;
	marks.lines *= 1.-.7*bare;
	DESK_SURFACE(base,max(.2,rough),0.,pores,vec3(0.),marks,dust,.8,.0)
}
