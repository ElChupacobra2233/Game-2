shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
#include "res://world/hall_runs.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float density = .82021;
uniform float water_time = -1.;
uniform float stood = 0.;	// Boots on the step, see entry_sill.gdshader.
// Whoever stands behind the glass, for the shadow in a stroke. See threshold.gdshader.
uniform sampler2D body : repeat_disable, filter_linear_mipmap;
uniform sampler2D palm : repeat_disable, filter_linear_mipmap;
uniform vec4 contact = vec4(0.);
const vec2 HALL_WINDOW = vec2(.391,.392);
// Most of the light under the door comes through where the lip is torn.
const vec2 HALL_SLIT = vec2(.17,.0105);
const vec2 HALL_BOOTS = vec2(.075,-.155);

// A stroke stands high over the lot, a little to one side: metres across and up for
// every metre out. It throws the pane on the floor, with whoever is in it.
const vec2 HALL_HIGH = vec2(-.10,1.05);
const vec3 HALL_BOLT = vec3(.60,.80,1.)*1.7;

float hall_thrown(vec3 p, float seconds) {
	float far = HALL_PANE.z-p.z;
	vec2 m = HALL_PANE.xy-p.xy-HALL_HIGH*far;	// On the pane, across and down.
	float soft = .008+.012*far;
	vec2 frame = smoothstep(vec2(.378+soft),vec2(.378-soft),abs(m));
	float lets = frame.x*frame.y;
	if (lets<.002) return 0.;
	// The same shapes as on the glass, further apart the higher the light stands.
	float held = 1.-contact.y;
	float there = smoothstep(0.,.42,contact.x)*exp(-.875*(1.-contact.x));
	float raised = smoothstep(.30,.72,contact.x)*(1.-smoothstep(.2,.95,contact.w)*held);
	vec2 q = m+vec2(.055,.012)*contact.w-vec2(0.,.10);
	vec2 g = m+vec2(.012,-.018)*held-vec2(0.,.19*smoothstep(.40,1.,held));
	float past = textureLod(body,vec2(q.x/1.2+.5,(q.y+.42)/1.2),log2(soft*853.)).r;
	float skin = textureLod(palm,vec2((g.x+.405)/.36,(g.y+.115)/.48),log2(soft*1100.)).r;
	lets *= (1.-(1.-past)*there)*(1.-(1.-skin)*raised);
	// Water runs down the glass and gathers the light into threads.
	float thread = texture(ripple,vec2(m.x*1.3+.21,m.y*.13-seconds*.05)).b;
	return lets*(.62+.85*smoothstep(.36,.66,thread));
}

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
	// Seen from above, the pane lies in the water whole and only its edge is wrinkled.
	float above = smoothstep(.46,.74,v.y);
	float seconds = water_time<0. ? TIME : water_time;
	HallWater w = hall_water(p,seconds,above);
	float soaked = max(w.damp,w.film);
	// From further off dust and old wax show in the joints, not the dark between the tiles.
	shape.a = mix(shape.a,1.,.60*smoothstep(.0009,.0030,w.foot));
	// Old wax has gone over the stains and taken their edge off. No two tiles have the same tone.
	vec2 tilt = tilt_of(p);
	vec3 worn = hall_linear(tile.rgb);
	worn *= pow(max(dot(worn,vec3(.3,.6,.1)),.02)/.135,-.36)*(1.+22.*tilt.y);
	vec3 albedo = max(worn*mix(1.,shape.a,.75),vec3(.034,.027,.020))*mix(1.,.68,soaked)*(1.-.34*w.grime);
	vec2 bump = (shape.rg*2.-1.)*vec2(1.,-1.);
	// Old wax is glossy where nobody walks. Water levels the tile.
	vec2 lean = mix(bump+tilt+w.swell*vec2(.10,.18),.12*bump+w.swell*.80,w.film);
	vec3 n = normalize(vec3(lean.x,1.,lean.y));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = vec3(mix(.040,.022,w.film));
	float facing = clamp(dot(n,v),.03,1.);
	float rough = mix(mix(.46,.30,w.damp)+.25*(tile.a-.5)+.15*w.grime,.10,w.film);
	vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-facing,5.);
	// Down at the door the cabinet stands in the lamp's way, and the boards hand on what is left.
	vec3 left = .0030*vec3(1.,.86,.70)*hall_office*smoothstep(5.2,7.2,p.z);
	vec3 seen = albedo*(.15*h.glass+h.lantern+hall_slant(p.z)*vec3(.94,.97,1.20)*h.room+left);

	// The hall, upside down: dull and upright in wax, clear in water, which
	// fills the joints as well.
	float open = mix(mix(shape.a*shape.a,.4+.6*shape.a,w.damp)*(1.-.6*w.grime),.86+.14*shape.a,w.film);
	vec3 returned = open*mix(vec3(mix(.095,.012,smoothstep(.30,.66,facing))),fresnel,w.film);
	bool drawn = hall_looks_down(CAMERA_POSITION_WORLD);
	vec3 light = HALL_SKY*hall_power.x;
	vec3 pane = light*h.sees_glass*(1.-.56*hall_visitor);
	if (drawn) {
		seen += returned*hall_reflection(p,n,v,mix(mix(.10,.055,w.damp),mix(.03+.05*w.slack,.006,above),w.film),mix(11.,4.,w.film),mix(1.,.12,w.film),w.film*mix(1.,4.5,above));
	} else {
		// Without that picture the pane is put where it would lie in it. Waves gather
		// its light and scatter it.
		vec2 beside = abs(p.xy+r.xy*(HALL_PANE.z-p.z)/max(r.z,.06)-HALL_PANE.xy)-HALL_WINDOW;
		seen += returned*(h.around*mix(vec3(.88,.62,.37),vec3(.40,.36,.32),w.film)
				+.42*w.film*sqrt(above)*pane*max(.2,1.+32.*w.swell.y)*smoothstep(.02,-.02,max(beside.x,beside.y)));
	}
	// The storm in the glass. Water shows it in sharp crests, over a wide haze
	// of what is too small to see. From above it is in the picture already, and soaked
	// tile is only dark.
	vec3 shown = open*pane*vec3(.80,.95,1.14)*(1.-above*mix(.85*w.damp,drawn ? 1. : .94,w.film));
	seen += shown*mix(mix(.10,.35,w.damp),mix(6.2,6.8,w.calm)*w.vein,w.film)*hall_path(p,n,v,mix(vec2(.10,.16),vec2(.045,.050+.02*w.slack),w.film),f0,HALL_PANE,HALL_WINDOW*vec2(.35,1.));
	seen += shown*mix(mix(.20,3.4,w.damp),mix(11.,15.,w.calm)*w.vein,w.film)*hall_path(p,normalize(vec3(n.x*.4,n.y,n.z*.4)),v,vec2(.092,.20),f0,HALL_PANE,vec2(.12,.392));
	// The gap under the door, and whoever stands in front of it.
	float far = HALL_GAP.z-p.z;
	vec2 heel = abs(vec2(p.x+r.x*far/max(r.z,.06))-HALL_BOOTS);
	float feet = stood*smoothstep(.076+.10*far,.038-.10*far,min(heel.x,heel.y))*smoothstep(.9,.1,far);
	seen += light*open*(1.-.97*feet)*mix(mix(.20,.80,w.damp),6.6,w.film)
			*hall_sheet(p,n,v,r,mix(mix(.22,.16,w.damp),.055+.05*w.slack,w.film),f0,HALL_GAP,HALL_SLIT);
	// The runs above it go on downwards in the wet tiles.
	float across = abs(dFdx(p.x))+abs(dFdy(p.x));
	if (far<.60) {
		vec3 back = reflect(-v,normalize(vec3(n.x*.12,n.y,n.z*.12)));
		vec2 at = p.xy+back.xy*far/max(back.z,.06);
		float threads = 0.;
		for (int k=0; k<2; k++) {
			HallRun run = hall_run(k,at);
			float wide = .0012+.45*across+.006*far;
			threads += exp(-run.off*run.off/(wide*wide))*run.thin/wide*hall_climb(run,at.y*.7,at.y);
		}
		seen += light*fresnel*open*soaked*20.*hall_glow(at.x)*(1.-.75*feet)*smoothstep(.466,.460,abs(at.x))*threads;
	}
	// A line of light where the edge of the water faces one of them, and beads.
	vec3 gap = vec3(clamp(p.x,-.34,.40),HALL_GAP.yz)-p;
	float strip = .42/(.30+length(gap));
	strip *= min(1.4*strip,1.);
	float glass = h.sees_glass*(1.-.56*hall_visitor);
	float line = 3.*strip*hall_edge(w.out_there,v,gap)+1.1*glass*hall_edge(w.out_there,v,HALL_PANE-p);
	seen += light*fresnel*(w.rim*line+w.glint*(11.*strip+3.2*glass));
	// The lips of the joints on both sides of the trail catch some of it.
	float ridge = length(bump);
	float lip = smoothstep(.05,.50,ridge)*soaked*(.25+.75*w.torn)*w.vein*w.vein*w.vein*exp(-12.*p.x*p.x);
	vec2 looks = bump/max(ridge,1e-3);
	seen += light*fresnel*lip*(1.9*strip*hall_edge(looks,v,gap)+.9*glass*hall_edge(looks,v,HALL_PANE-p));
	// Along the skirting stands a thread of it that no mop has reached.
	float wall = .8455-abs(p.x);
	float thin = .0016+.6*w.foot;
	float thread = .0016/thin*exp(-wall*wall/(thin*thin))*w.torn*w.kept;
	seen += light*fresnel*thread*(2.4*strip+.9*glass);
	if (w.drop>.001) {
		vec3 facet = normalize(vec3(w.bead.x,1.,w.bead.y));
		seen += light*w.drop*(3.*glass*hall_sheet(p,facet,v,reflect(-v,facet),.10,f0,HALL_PANE,HALL_WINDOW)
				+12.*hall_sheet(p,facet,v,reflect(-v,facet),.10,f0,HALL_GAP,HALL_SLIT));
	}
	// The lantern stands in the wet floor as one upright streak: a broad glow, a core
	// that the waves break up, and lone beads beside it.
	if (hall_power.y*h.sees_lantern>.001) {
		vec3 comb = texture(ripple,p.xz*vec2(2.1,3.7)+vec2(.13,.41),.3).rgb-.5;
		float chop = w.damp*(1.-.75*above);
		vec3 facets = normalize(vec3(lean.x+comb.x*.16*chop,1.,lean.y+comb.y*.52*chop));
		vec3 even = normalize(vec3(n.x*.5,n.y,n.z*.5));
		float torn = mix(smoothstep(-.10,.16,comb.z),.5,.7*above);
		seen += HALL_CAGE*hall_power.y*h.sees_lantern*open*(mix(vec3(.8),vec3(2.4,3.6,3.6)*torn,soaked)*hall_streak(p,facets,v,mix(vec2(.050,.10),vec2(.022,.034),soaked*(1.-.6*above)),f0)
				+soaked*(1.6+10.*w.speck)*hall_streak(p,even,v,vec2(.052,.15),f0));
	}

	if (storm.z>.06) {
		vec3 stroke = HALL_BOLT*storm.z*hall_thrown(p,seconds);
		vec3 to = normalize(vec3(HALL_HIGH,1.));
		float gloss = hall_facet(max(dot(n,normalize(to+v)),0.),max(rough*rough,.03));
		seen += stroke*to.y*(albedo*mix(1.,shape.a,.5)+.8*f0*min(gloss,30.));
	}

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
