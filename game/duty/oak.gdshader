shader_type spatial;
#define DESK_TOP
#define DESK_HAZE .55
// The panes light the room more than they show. A top as wide as this must not
// come out brighter than the window that it mirrors.
#define DESK_PANES .32
#define DESK_VEIL 0.
#include "res://desk/desk_light.gdshaderinc"
uniform sampler2D timber : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slope : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D board : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_adjust : hint_range(-.15,.5) = .0;
uniform float ridge_strength : hint_range(.0,2.) = 1.;

// Where the seven strips meet, as a share of the depth of the top.
const float SEAM[6] = float[6](.15375,.264375,.42375,.55375,.7175,.84125);

// Plain-sawn oak under one film of old varnish. The wood below is pigment and
// nothing else. The film over it is nearly level: planes.png holds how open the
// place is in red, the lean of the film across the grain in green, and in blue
// where sleeves have polished it and where it has gone. The alpha of grain.png
// is dust. board.png is the grain as near as it is seen.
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

	// The film has run into the pores and sunk a little over them.
	float lean = (planes.g-.498)*.052*ridge_strength;
	vec3 tilt = vec3(fibre.x*.16,0.,lean+fibre.y*.22)*top;
	tilt.x -= fibre.x*.5*(1.-top);
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(normalize(room_normal)+tilt));

	// Bare wood shows first where the film was thin or cut.
	float bare = smoothstep(.46,.60,planes.b);
	pigment = mix(pigment,vec3(dot(pigment,vec3(.299,.587,.114))),.12)*mix(.80,.91,top);
	vec3 base = room_linear(pigment)*mix(1.,near.b*2.,.92);

	// Smears and buckle marks are a hand wide here, not a finger.
	vec3 q = vec3(metres.x*.83+metres.y*.19,0.,metres.y*.83-metres.x*.19)*.62;
	DeskTouch marks = desk_handled(q,vec3(0.,1.,0.),mat3(VIEW_MATRIX));
	float rough = clamp(planes.b+roughness_adjust,.22,.88)+(.80-near.a)*.10+marks.grease*.05;
	float open = mix(1.,planes.r,top);
	float dust = plate.a*(.010+.032*marks.dust)*top+.003;
	// It was rubbed down along the grain, so a light runs across it.
	marks.lines = marks.lines*.35+vec3(.16,0.,.16)*top*(1.-bare);
	DESK_SURFACE(base,max(.2,rough),0.,open,vec3(0.),marks,dust,.8,.0)
}
