shader_type spatial;
// Level loop pile, glued to the slab in 1984 and walked on ever since.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_lay.gdshaderinc"
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 sheet = vec2(.52,.52);

void fragment() {
	vec3 g = vec3(0.,1.,0.);
	vec3 p = room_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec2 at = p.xz;
	vec2 dx = dFdx(at), dy = dFdy(at);
	// Yarn, height, and the two slopes.
	vec4 pile = texture(surface,at/sheet);
	vec4 use = texture(wear,(at-ROOM_LOW.xz)/(ROOM_HIGH.xz-ROOM_LOW.xz));
	float crushed = use.r, soil = use.g;
	vec2 slope = (pile.ba*2.-1.)*mix(1.,.45,crushed);
	// Undyed, grey and brown plies are twisted together, so each loop differs.
	vec3 yarn = mix(vec3(.050,.045,.038),vec3(.190,.168,.134),pile.r);
	// Between the loops it is dark, until feet have closed the gaps.
	float deep = smoothstep(.02,.80,pile.g);
	// A path that is walked every night lies flat and shows paler.
	vec3 colour = yarn*mix(mix(.30,1.12,deep),mix(.88,1.22,deep),crushed);
	colour *= mix(vec3(1.),vec3(.42,.39,.34),soil);
	// The wet comes in with the shoes and has crept some way from the doorway.
	float damp = smoothstep(.74,1.10,soil+.36*smoothstep(3.15,4.,p.z));
	colour *= 1.-.42*damp;
	colour = mix(colour,colour*vec3(.50,.36,.24),use.b);
	// It came off a roll twelve feet wide, and the next length was laid the other way.
	float seam = min(abs(p.x+.040+.0016*sin(p.z*7.1)+.0011*sin(p.z*23.)),abs(p.x-3.618));
	float other = step(-.040,p.x);
	colour *= 1.+.085*(other-.5);
	float px = length(vec2(dx.x,dy.x));
	// The two edges meet along the loops, so the line wanders and closes in places.
	vec4 frays = textureGrad(grit,at*vec2(.9,1.7),dx*vec2(.9,1.7),dy*vec2(.9,1.7))*2.-1.;
	float parted = smoothstep(-.55,.75,frays.z+.55*sin(p.z*3.7+1.)+.35*sin(p.z*11.3));
	float gap = (1.-smoothstep(.0002,.0012+.0016*parted+px,seam+.0011*frays.z))*min(1.,.0022/(.0008+px))*(.18+.82*parted);
	float ridge = exp(-seam*seam/.00014);
	colour *= 1.-.55*gap-.09*ridge;
	colour = mix(colour,vec3(.150,.132,.104),.5*smoothstep(.45,.8,frays.w)*smoothstep(.006,.001,seam));
	float shut = mix(mix(.42,1.,deep),1.,.45*crushed)*(1.-.5*gap);
	// Lint and crumbs. Whoever hoovers here does not move the chairs.
	vec4 bits = textureGrad(grit,at*3.1,dx*3.1,dy*3.1)*2.-1.;
	float lint = smoothstep(.42,.62,bits.w*1.15+.5*use.a-.28)*(1.-smoothstep(.0016,.0060,px))*.8;
	colour = mix(colour,mix(vec3(.24,.21,.17),vec3(.055,.040,.028),step(.1,bits.z)),lint*.7);
	float rough = mix(1.,.78,crushed)-.16*damp;
	vec3 n = normalize(g+vec3(slope.x,0.,-slope.y));
	// Loops hide one another from the side and catch the light on their tops.
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROOM_SURFACE(colour,rough,0.,shut,vec3(0.))
}
