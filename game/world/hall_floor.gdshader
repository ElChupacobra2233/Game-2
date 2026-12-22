shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float density = .82021;
uniform float water_time = 0.;
// Water returns the storm itself, far brighter than the film can show it.
const vec3 HALL_STORM = vec3(3.2,4.2,5.2);
const vec3 HALL_SPRAY = vec3(12.2,13.2,14.4);
const vec2 HALL_WINDOW = vec2(.391,.392);
const vec2 HALL_SLIT = vec2(.09,.0105);
// What the figure and the frame leave of the pane far down the wet floor, and
// how far water spreads it to the side and towards the viewer.
const vec2 HALL_STRIP = vec2(.10,.392);
const vec2 HALL_SPREAD = vec2(.055,.26);

vec2 tilt_of(vec3 p) {
	vec2 id = floor(p.xz/.3048);
	return (fract(sin(vec2(dot(id,vec2(12.989,78.233)),dot(id,vec2(39.346,11.135))))*43758.5453)-.5)*.014;
}

void fragment() {
	vec3 g = vec3(0.,1.,0.);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec4 tile = texture(surface,p.xz*density);
	vec4 shape = texture(relief,p.xz*density);
	HallWater w = hall_water(p,water_time,.5-shape.b);
	vec3 albedo = hall_linear(tile.rgb)*shape.a*mix(1.,.70,w.damp)*(1.-.35*w.grime);
	// Old wax is glossy where nobody walks. Water fills the wear.
	float rough = mix(mix(.27,.42,w.wear)+.25*(tile.a-.5)+.15*w.grime,.13+.08*w.wear+.10*w.grime,w.damp);
	vec2 bump = (shape.rg*2.-1.)*vec2(1.,-1.)*mix(1.,.4,w.film)+tilt_of(p);
	vec3 n = normalize(vec3(bump.x+w.calm.x,1.,bump.y+w.calm.y));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = vec3(.040);
	vec3 seen = albedo*(.15*h.glass+h.lantern+hall_slant(p.z)*vec3(.95,.98,1.10)*h.room);

	// The room, in the damp wax.
	vec3 room;
	if (hall_looks_down(CAMERA_POSITION_WORLD)) {
		room = 2.6*hall_reflection(p,n,v,rough,f0,VIEW_MATRIX,PROJECTION_MATRIX,FRAGCOORD.xy);
	} else {
		room = hall_gloss(p,n,v,r,rough,f0,h);
	}
	// The storm: a wide sheen, a film that is broken into glitter, and drops.
	vec3 light = HALL_SKY*hall_power.x*h.sees_glass;
	float shown = 1.-.56*hall_visitor;
	float clean = 1.-.6*w.grime;
	// Damp wax is not smooth. Its sheen breaks into a fine grain.
	vec2 lean = bump+w.rough*vec2(1.5,.6);
	vec3 matt = normalize(vec3(lean.x,1.,lean.y));
	vec3 back = reflect(-v,matt);
	vec3 sheen = 3.2*shown*hall_sheet(p,matt,v,back,.19,f0,HALL_PANE,HALL_WINDOW)+.35*hall_sheet(p,matt,v,back,.19,f0,HALL_GAP,HALL_SLIT);
	// Standing water levels the tile. It carries the storm to the viewer in one
	// strip, except where a boot has left mud. From above it is clear, and only
	// down the hall does it glare.
	float along = smoothstep(1.7,3.4,distance(CAMERA_POSITION_WORLD,p));
	vec3 level = normalize(vec3(.05*bump.x+w.swell.x,1.,.05*bump.y+w.swell.y));
	float whole = w.damp*(1.-.9*w.mark)*(1.-.7*w.grit)*mix(.7,1.,w.torn);
	sheen = sheen*mix(.30,1.,w.wet)+mix(4.,11.,along)*whole*vec3(.76,.92,1.12)*(shown*hall_path(p,level,v,HALL_SPREAD,f0,HALL_PANE,HALL_STRIP)
			+.35*hall_path(p,level,v,HALL_SPREAD,f0,HALL_GAP,HALL_SLIT));
	lean = mix(bump+w.chop,w.bead,w.drop);
	vec3 facet = normalize(vec3(lean.x,1.,lean.y));
	vec3 glance = reflect(-v,facet);
	float film = w.film*w.torn*clean;
	// A drop shows the storm in a point, which is smaller than a pixel. Its
	// lobe is widened until every drop finds one.
	float fine = mix(.09,.19,w.drop);
	vec3 glitter = mix(.35*HALL_STORM*film,3.6*HALL_SPRAY*w.luck*mix(.45,1.,w.wet),w.drop)*shown*hall_sheet(p,facet,v,glance,fine,f0,HALL_PANE,HALL_WINDOW)
			+mix(5.*film,50.*w.luck,w.drop)*hall_sheet(p,facet,v,glance,fine,f0,HALL_GAP,HALL_SLIT);
	// Joints lie too deep to show any of it.
	seen += room*clean*shape.a*shape.a*(1.-.25*w.drop)+light*(sheen*clean*(1.-.45*w.drop)+glitter);
	// The lantern, drawn out over the rough of the wet floor.
	lean = mix(bump+w.rough,w.bead,w.drop);
	facet = normalize(vec3(lean.x,1.,lean.y));
	float soaked = mix(.35,1.,w.damp)*(.45+.55*w.torn);
	seen += HALL_CAGE*hall_power.y*h.sees_lantern*mix(4.*soaked,2.8,w.drop)*hall_streak(p,facet,v,mix(.06,.09,w.drop),f0);

	hall_base = albedo;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = mix(mix(rough,.16,film),.12,w.drop);
	lean = mix(bump+mix(w.calm,w.chop,film),w.bead,w.drop);
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(lean.x,1.,lean.y));
}
#include "res://world/hall_torch.gdshaderinc"
