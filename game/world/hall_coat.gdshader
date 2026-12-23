shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_rail.gdshaderinc"
// Rubbered cotton that never dries out here. All coats are cut from one flat
// pattern, so they share a sheet: cloth holds colour and roughness, relief
// holds the slope along the sheet, cavity and standing water.
// Vertex colour is how much a point sees of the room, the desk lamp, the glass
// and the lantern. UV2 holds the room and the glass for the lining, and the
// timing of the drops along the hem.
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stencil : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform vec4 lettering = vec4(0.);	// Corner and size on the sheet.
uniform bool returned = false;
uniform bool spare = false;
const float GLINT = 1.1;	// Millimetres to a pixel up to which single beads show.
const float STEEP = .6;	// Slope that fills the channel, as in tools/station/coat/paint.py.

varying vec3 coat_across;
varying vec3 coat_down;

void vertex() {
	if (UV2.x>1.5) {
		// A drop at the hem: it lets go, falls to the tiles and gathers again.
		// UV2 holds its number, counted from 2, and the way down.
		float every = 7.3+4.1*(UV2.x-2.)+3.*fract(MODEL_MATRIX[3].z*7.);
		float t = mod(TIME,every);
		if (4.905*t*t<UV2.y) VERTEX.y -= 4.905*t*t+.08*t*max(-NORMAL.y,0.);
		else VERTEX -= NORMAL*vec3(.0024,.0031,.0024)*(1.-smoothstep(1.,every,t));
	}
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	coat_across = MODEL_NORMAL_MATRIX*TANGENT;
	coat_down = MODEL_NORMAL_MATRIX*BINORMAL;
}

vec2 dents(vec2 uv, float lod) {
	// The slope at one size of dent. The corners of a linear filter would show
	// in a glint, so the coarser of the two levels is read through a spline.
	float level = floor(lod)+1.;
	vec2 size = vec2(textureSize(relief,0))*exp2(-level);
	vec2 at = uv*size-.5;
	vec2 f = fract(at);
	at -= f;
	vec2 e = 1.-f;
	vec2 near = (e*e*e+4.+3.*f*f*f-6.*f*f)/6.;
	vec2 lo = (at-.5+(4.+3.*f*f*f-6.*f*f)/(6.*near))/size;
	vec2 hi = (at+1.5+f*f*f/(6.*(1.-near)))/size;
	vec2 coarse = mix(
		mix(textureLod(relief,hi,level).rg,textureLod(relief,vec2(lo.x,hi.y),level).rg,near.x),
		mix(textureLod(relief,vec2(hi.x,lo.y),level).rg,textureLod(relief,lo,level).rg,near.x),near.y);
	return (mix(textureLod(relief,uv,level-1.).rg,coarse,lod-level+1.)*2.-1.)*STEEP;
}

void fragment() {
	vec4 fabric = texture(cloth,UV);
	vec4 form = texture(relief,UV);
	vec4 drops = texture(rain,UV*10.8125);
	// Millimetres of cloth under one pixel.
	float grain = length(fwidth(UV))*1730.*.7;
	if (lettering.z!=0. && !spare) {
		vec2 at = (UV-lettering.xy)/lettering.zw;
		vec3 ink = texture(stencil,at).rgb;
		vec2 edge = abs(at-.5);
		float print = max(ink.b,returned ? ink.g : ink.r)*step(max(edge.x,edge.y),.5);
		fabric.rgb = mix(fabric.rgb,vec3(.13,.115,.095),print*.86);
		fabric.a = mix(fabric.a,.40,print*.6);
	}
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 g = normalize(hall_normal);
	vec4 seen = clamp(COLOR,0.,1.);
	float side = 1.;
	if (!FRONT_FACING) {
		// The lining: bare cotton, dull and brown. What gets in at the front
		// goes to and fro between two walls of cloth.
		side = 0.;
		g = -g;
		seen = vec4(.24+.76*UV2.x,.06+.25*UV2.x,.05+.95*UV2.y,.5*UV2.y);
	}
	vec3 across = normalize(coat_across);
	vec3 down = normalize(coat_down);
	vec2 slope = (form.rg*2.-1.)*STEEP*(2.*side-1.);
	vec3 n = normalize(g+across*slope.x+down*slope.y);

	vec3 albedo = hall_linear(fabric.rgb);
	float light = dot(albedo,vec3(.33,.5,.17));
	if (spare) {
		// Dirt that is darker than amber is lighter than black rubber.
		float dirt = clamp(1.-3.*light,0.,1.);
		albedo = mix(vec3(.037,.039,.030)*clamp(.45+1.6*light,.70,1.5),vec3(.052,.043,.030),.75*dirt);
	}
	// Amber that has soaked for a night is deeper than the dye on the sheet,
	// under a bloom that rubber gets with age.
	else albedo = albedo*vec3(1.,.98,.83)+vec3(.008,.007,.006);
	if (side<.5) albedo = vec3(dot(albedo,vec3(.3,.5,.2)))*(spare ? vec3(.7,.75,.6) : vec3(.80,.60,.36));
	float water = form.a*side;
	albedo *= 1.-.34*water;
	float cavity = form.b;
	// Grime that is matt on amber is as greasy as the rest on black rubber.
	float rough = mix(.74,spare ? mix(.50,fabric.a,.25) : fabric.a,side);

	// The air in front of the coats carries the light. What reaches a fold was
	// traced for the finished garment.
	vec3 q = vec3(max(p.x,-.585),p.yz);
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(q,g,n,r);
	// The dark coats hang by a pale wall and an amber one, which light their
	// folds from behind.
	vec3 deep = vec3(seen.r*mix(spare ? .55 : .26,1.,seen.r)*cavity)*1.15;
	// Amber folds light one another, and what comes out is deeper in colour.
	deep /= 1.-.85*albedo*(1.-min(deep,vec3(1.)));
	// Folds that lie close together keep little of the lamplight.
	float open = mix(spare ? .90 : .60,1.,smoothstep(.15,.75,seen.r));
	h.glass *= mix(.6*deep,vec3(1.),seen.b)*cavity;
	h.lantern *= mix(.5*deep,vec3(1.),seen.a)*cavity;
	// A cell of the field smears the lamp over faces that only graze it. On
	// folds this small the edge of its light is sharp.
	float turned = smoothstep(-.10,.62,dot(n,normalize(HALL_DESK-p)));
	h.room *= mix((spare ? 1.5 : .8)*deep,vec3(1.),seen.g*turned)*mix(spare ? .75 : .38,spare ? 1.30 : 1.02,turned)*cavity*open;
	// The two dark coats hang between the amber one and the door.
	// Edge on, dents and creases hide most of the pane from one another.
	float along = smoothstep(.06,.42,dot(g,v));
	h.sees_glass = smoothstep(.02,.6,seen.b)*(spare ? mix(.32,.54,along) : mix(.14,.40,along));
	h.sees_lantern = 0.;
	float desk = smoothstep(.02,.6,seen.g)*(spare ? .22 : .9);
	hall_seen = albedo*(h.glass+h.lantern+h.room);
	float facing = clamp(dot(n,v),.03,1.);
	float rim = .05+(max(1.-rough,.05)-.05)*pow(1.-facing,5.);
	hall_seen += rim*h.around*deep*mix(.32,.16,rough);

	// Rain lies on the rubber as a skin that levels the fine dents, and stands
	// in beads on the shoulders and along the hem.
	// Seen edge on, only the skin itself is left to see. The worn edges have none.
	float film = mix(.8*side,smoothstep(.20,.58,water+.10*(drops.b-.3)),along)*smoothstep(.08,.24,water);
	// It has run where the cloth hangs down, not where a shoulder lies sideways.
	drops.b *= 1.-drops.a*smoothstep(-.80,-.45,down.y);
	float bead = drops.b*smoothstep(.52,.86,water)*mix(.25,1.,along);
	float fine = clamp(.55/grain,0.,1.);
	// From afar a pixel holds many beads, and never the same number: there a
	// ridge carries a broken string of glints, not a line. The beads are taken
	// larger with every doubling of the distance.
	float wide = sqrt(abs(determinant(mat2(dFdx(UV),dFdy(UV)))))*1730.;
	float octave = max(log2(max(wide,.01)/GLINT),0.);
	vec2 at = UV*10.8125*exp2(-floor(octave));
	float blur = log2(max(wide,.3125)/.3125)-floor(octave);
	float held = mix(textureLod(rain,at,blur).b,textureLod(rain,at*.5,blur-1.).b,fract(octave));
	float broken = mix(1.,.05+4.6*smoothstep(.10,.56,held),smoothstep(.10,.62,1.-fine));
	// Seen along the cloth the dents would run together into hairs: take the
	// film as blurred across as it is along.
	vec2 sheet = vec2(textureSize(relief,0));
	float reach = max(length(dFdx(UV)*sheet),length(dFdy(UV)*sheet));
	vec2 level = dents(UV,max(log2(max(reach,1.))+.7,.999))*(2.*side-1.);
	level *= mix(.4,1.,along);
	vec3 wet = g+across*level.x+down*level.y;
	// Where the cloth turns faster than the pixels can follow, the glint is
	// spread instead of flickering as somebody walks past. Four pixels share
	// one slope: taken from the dents, it would cut the glints into squares.
	vec3 turn_x = dFdx(g);
	vec3 turn_y = dFdy(g);
	float skin = clamp(.095+.022*grain+.10*bead*(1.-fine),.095,.40);
	skin = pow(pow(skin,4.)+min(.16*(dot(turn_x,turn_x)+dot(turn_y,turn_y)),.020),.25);
	// A bead is a dome of about a millimetre. It mirrors the lamp in one speck,
	// which is much brighter than the skin around it and smaller than a pixel.
	float dome = bead*fine;
	skin = mix(skin,sqrt(clamp(.45*grain,.02,.30)),dome);
	level = (drops.rg*2.-1.)*bead*fine;
	wet = normalize(wet+across*level.x+down*level.y);
	// The bloom has taken the shine off old amber. All that glints there is water.
	vec3 dry = rail_shine(q,n,v,rough,vec3(.04),h,desk)*(spare ? 1. : .2);
	// The lantern across the hall is small. Only the drops show it, and from
	// afar the glint is lost among the other drops in a pixel.
	h.sees_lantern = (spare ? .10 : .22)*dome*smoothstep(.02,.6,seen.a);	// On black rubber it looked like embers.
	vec3 gleam = side>.5 ? rail_shine(q,wet,v,skin,vec3(spare ? .032 : .04),h,desk*mix(1.,12.,dome)) : vec3(0.);
	// Many small creases that all find the lamp are still only a wet sleeve.
	gleam /= 1.+(spare ? .4 : 1.8)*max(gleam.r,max(gleam.g,gleam.b));
	// Rubber under water hardly shines by itself.
	hall_seen += (dry*(1.-.92*film)+gleam*broken*max(film,bead))*mix(cavity,1.,.3);

	// A flashlight on amber finds the same: dull cloth, and a glint in as many
	// pieces as there are drops.
	hall_base = albedo*seen.r*(spare ? 1. : .86);
	hall_mirror = vec3(.04*(spare ? 1. : mix(.15,min(broken,1.4),film)));
	// What is left of the night with the lamps out, as on the walls behind.
	hall_seen += .8*side*HALL_DUSK*hall_struck(0.)*mix(.4,1.,cavity);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = mix(rough,skin,spare ? film : smoothstep(0.,.3,film));
	NORMAL = normalize(mat3(VIEW_MATRIX)*mix(n,wet,film));
}
#include "res://world/hall_torch.gdshaderinc"
