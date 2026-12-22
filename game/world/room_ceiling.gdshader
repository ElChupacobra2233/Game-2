shader_type spatial;
// Mineral fibre boards: a skin of white size, pinholes and fissures, thirty-six
// years of smoke, and brown rings where the roof has let water in.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_lay.gdshaderinc"
uniform vec2 sheet = vec2(.6167,.57);	// The sheet is one board.
uniform sampler2D soaked : filter_linear_mipmap_anisotropic, repeat_disable;	// room_tiles_wear.png

// Water carries the size and the smoke to the edge of the wet and leaves them there.
float tide(float water, float level, float px) {
	return smoothstep(level-px,level+px+.006,water)*(.78*exp(-34.*max(water-level,0.))+.22*exp(-7.*max(water-level,0.)));
}

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,-1.,0.));
	vec3 p = room_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec4 pores = shell_grit(UV,dx,dy);
	// Tone, depth of the holes, and the two slopes.
	vec4 board = texture(surface,UV/sheet);
	float turned = COLOR.b>.5 ? -1. : 1.;
	vec2 slope = (board.ba*2.-1.)*turned;
	float own = UV2.x, raw = UV2.y;
	vec3 colour = vec3(.565,.500,.370)*(.80+.40*board.r)*(.88+.22*own);
	float shut = mix(1.,.16,board.g);
	// The holes are lined with soot.
	colour *= mix(1.,.45,board.g);
	vec4 use = texture(soaked,(p.xz-ROOM_LOW.xz)/(ROOM_HIGH.xz-ROOM_LOW.xz));
	float water = use.r+.030*(board.r-.5)+.020*pores.z, px = .7*fwidth(use.r);
	float in_wet = smoothstep(.30-px,.306+px,water);
	float ring = max(tide(water,.30,px),max(.72*tide(water,.47,px),max(.85*tide(water,.62,px),.6*tide(water,.80,px))));
	// It is the brown of tea: red comes back from it almost as from the board.
	colour *= mix(vec3(1.),vec3(.87,.765,.60),in_wet)*exp(-ring*(.62+.38*board.r+.35*pores.z)*vec3(.50,.95,1.55));
	// Grey dust sits on the skin and stays out of the holes.
	colour *= exp(-use.a*vec3(1.02,1.07,1.12)*(1.-.6*board.g));
	colour = mix(colour,vec3(.205,.175,.120)*(.8+.4*board.r),raw);
	shut = mix(shut,.8,raw);
	colour *= 1.+.10*pores.z;
	vec3 n = g;
	if (raw<.5) {
		vec3 lean = vec3(slope.x,0.,-slope.y)+vec3(pores.x,0.,pores.y)*.06;
		n = normalize(g+lean-g*dot(g,lean));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROOM_SURFACE(colour,.95,0.,shut*COLOR.r,vec3(0.))
}
