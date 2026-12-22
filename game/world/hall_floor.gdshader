shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float density = .82021;
uniform float water_time = 0.;
const vec2 HALL_WINDOW = vec2(.391,.392);
const vec2 HALL_SLIT = vec2(.30,.0105);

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
	HallWater w = hall_water(p,water_time);
	float soaked = max(w.damp,w.film);
	vec3 albedo = hall_linear(tile.rgb)*shape.a*mix(1.,.62,soaked)*(1.-.45*w.grime);
	vec2 bump = (shape.rg*2.-1.)*vec2(1.,-1.);
	// Old wax is glossy where nobody walks. Water levels the tile.
	vec2 lean = mix(bump+tilt_of(p)+w.swell*vec2(.10,.18),.12*bump+w.swell*.80,w.film);
	vec3 n = normalize(vec3(lean.x,1.,lean.y));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = vec3(mix(.040,.022,w.film));
	float facing = clamp(dot(n,v),.03,1.);
	float rough = mix(mix(.46,.30,w.damp)+.25*(tile.a-.5)+.15*w.grime,.10,w.film);
	vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-facing,5.);
	vec3 seen = albedo*(.15*h.glass+h.lantern+hall_slant(p.z)*vec3(.95,.98,1.10)*h.room);

	// The hall, upside down: dull in wax, darker and clearer in water.
	float open = shape.a*shape.a*(1.-.6*w.grime);
	if (hall_looks_down(CAMERA_POSITION_WORLD)) {
		seen += open*fresnel*mix(2.6,1.,w.film)*hall_reflection(p,n,v,mix(mix(.30,.20,w.damp),.03+.05*w.slack,w.film),mix(.05,3.,w.film));
	} else {
		seen += open*hall_gloss(p,n,v,r,rough,f0,h);
	}
	// The storm in the glass and under the door.
	vec3 light = HALL_SKY*hall_power.x;
	float shown = h.sees_glass*(1.-.56*hall_visitor);
	float fine = mix(mix(.22,.16,w.damp),.055+.05*w.slack,w.film);
	vec3 pane = hall_sheet(p,n,v,r,fine,f0,HALL_PANE,HALL_WINDOW)*shown;
	vec3 slit = hall_sheet(p,n,v,r,fine,f0,HALL_GAP,HALL_SLIT);
	seen += light*open*(mix(mix(.10,.35,w.damp),1.6,w.film)*pane+mix(mix(.2,.8,w.damp),6.,w.film)*slit);
	seen += light*vec3(.80,.95,1.14)*open*mix(mix(.2,.8,w.damp),15.,w.film)*shown*hall_path(p,n,v,mix(vec2(.060,.20),vec2(.050,.12+.08*w.slack),w.film),f0,HALL_PANE,vec2(.17,.392));
	// A line of light where the edge of the water faces one of them, and beads.
	vec3 gap = vec3(clamp(p.x,-.34,.40),HALL_GAP.yz)-p;
	float strip = .42/(.30+length(gap));
	float line = 3.*strip*hall_edge(w.out_there,v,gap)+1.1*shown*hall_edge(w.out_there,v,HALL_PANE-p);
	seen += light*fresnel*(w.rim*line+w.glint*(5.*strip+1.*shown));
	vec3 facet = normalize(vec3(w.bead.x,1.,w.bead.y));
	seen += light*w.drop*(3.*hall_sheet(p,facet,v,reflect(-v,facet),.10,f0,HALL_PANE,HALL_WINDOW)*shown
			+12.*hall_sheet(p,facet,v,reflect(-v,facet),.10,f0,HALL_GAP,HALL_SLIT));
	// The lantern stands in the wet floor as one upright streak.
	vec3 facets = normalize(vec3(lean.x+w.swell.x*.25*w.damp,1.,lean.y+w.swell.y*.60*w.damp));
	seen += HALL_CAGE*hall_power.y*h.sees_lantern*open*mix(1.4,4.,soaked)*hall_streak(p,facets,v,mix(vec2(.045,.075),vec2(.022,.040),soaked),f0);

	hall_base = albedo;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = mix(rough,.12,w.drop);
	lean = mix(lean,w.bead,w.drop);
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(lean.x,1.,lean.y));
}
#include "res://world/hall_torch.gdshaderinc"
