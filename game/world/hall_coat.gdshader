shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
// Rubbered cotton that never dries out here. All coats are cut from one flat
// pattern, so they share a sheet: cloth holds colour and roughness, relief
// holds the slope along the sheet, cavity and standing water.
// Vertex colour is how much a point sees of the room, the desk lamp, the glass
// and the lantern. UV2 holds the room and the glass for the lining.
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stencil : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform vec4 lettering = vec4(0.);	// Corner and size on the sheet.
uniform bool returned = false;
uniform bool spare = false;

varying vec3 coat_across;
varying vec3 coat_down;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	coat_across = MODEL_NORMAL_MATRIX*TANGENT;
	coat_down = MODEL_NORMAL_MATRIX*BINORMAL;
}

// Mirror images of the glass, the lantern and the lamp on the desk, which
// stands a long way behind whoever looks at the coats.
vec3 coat_shine(vec3 p, vec3 n, vec3 v, float rough, float f0, HallLight h, float desk) {
	const vec3 turn = vec3(1.,1.,-1.);
	vec3 r = reflect(-v,n);
	vec3 lamp = hall_office*hall_power.z*hall_stood(p)*27.
			*hall_sheet(p*turn,n*turn,v*turn,r*turn,max(rough*rough,.0025),vec3(f0),HALL_DESK*turn,vec2(.17,.11));
	h.sees_lantern *= .35;
	return hall_shine(p,n,v,r,rough,vec3(f0),h,1.,0.)+lamp*desk;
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
		// The lining: bare cotton, dull and dark.
		side = 0.;
		g = -g;
		seen = vec4(UV2.x,.25*UV2.x,UV2.y,.5*UV2.y);
	}
	vec3 across = normalize(coat_across);
	vec3 down = normalize(coat_down);
	vec2 slope = (form.rg*2.-1.)*(2.*side-1.);
	vec3 n = normalize(g+across*slope.x+down*slope.y);

	vec3 albedo = hall_linear(fabric.rgb);
	float light = dot(albedo,vec3(.33,.5,.17));
	if (spare) albedo = vec3(.088,.092,.070)*clamp(light*2.9,.25,2.4);
	if (side<.5) albedo = vec3(dot(albedo,vec3(.3,.5,.2)))*(spare ? vec3(.7,.75,.6) : vec3(.46,.38,.25));
	float water = form.a*side;
	albedo *= 1.-.34*water;
	float cavity = form.b;
	float rough = mix(.74,fabric.a,side);

	// The air in front of the coats carries the light. What reaches a fold was
	// traced for the finished garment.
	vec3 q = vec3(max(p.x,-.585),p.yz);
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(q,g,n,r);
	vec3 deep = vec3(seen.r*(.12+.88*seen.r)*cavity)*1.15;
	// Folds that lie close together keep little of the lamplight.
	float open = mix(.45,1.,smoothstep(.15,.75,seen.r));
	h.glass *= mix(.6*deep,vec3(1.),seen.b)*cavity;
	h.lantern *= mix(.5*deep,vec3(1.),seen.a)*cavity;
	h.room *= mix(.75*deep,vec3(1.),seen.g)*cavity*open;
	h.sees_glass = smoothstep(.02,.6,seen.b);
	h.sees_lantern = smoothstep(.02,.6,seen.a);
	float desk = smoothstep(.02,.6,seen.g);
	hall_seen = albedo*(h.glass+h.lantern+h.room);
	float facing = clamp(dot(n,v),.03,1.);
	float rim = .05+(max(1.-rough,.05)-.05)*pow(1.-facing,5.);
	hall_seen += rim*h.around*deep*mix(.32,.16,rough);

	// Rain lies on the rubber as a skin that levels the fine dents, and stands
	// in beads on the shoulders and along the hem.
	float film = smoothstep(.20,.58,water+.10*(drops.a-.2));
	float bead = drops.b*smoothstep(.52,.86,water);
	float fine = clamp(.55/grain,0.,1.);
	vec2 level = (texture(relief,UV,1.4).rg*2.-1.)*(2.*side-1.);
	level += (drops.rg*2.-1.)*bead*fine;
	vec3 wet = normalize(g+across*level.x+down*level.y);
	float skin = clamp(.15+.030*grain+.10*bead*(1.-fine),.15,.40);
	// Where the surface turns faster than the pixels can follow, the glint is
	// spread instead of flickering as somebody walks past.
	vec3 turn_x = dFdx(wet);
	vec3 turn_y = dFdy(wet);
	skin = pow(pow(skin,4.)+min(.22*(dot(turn_x,turn_x)+dot(turn_y,turn_y)),.028),.25);
	vec3 dry = coat_shine(q,n,v,rough,.04,h,desk);
	vec3 gleam = side>.5 ? coat_shine(q,wet,v,skin,spare ? .032 : .04,h,desk) : vec3(0.);
	// Rubber under water hardly shines by itself.
	hall_seen += (dry*(1.-.92*film)+gleam*max(film,bead))*mix(cavity,1.,.3);

	hall_base = albedo*seen.r;
	hall_mirror = vec3(.04);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = mix(rough,skin,film);
	NORMAL = normalize(mat3(VIEW_MATRIX)*mix(n,wet,film));
}
#include "res://world/hall_torch.gdshaderinc"
