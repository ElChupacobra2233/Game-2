shader_type spatial;
render_mode fog_disabled, depth_draw_opaque;
// The river in the school. While the mains are on it stands in a fine shiver:
// ripples two fingers wide that do not travel, strongest where the pipe goes
// into the water, and they beat a little slower than the hum does.
#include "res://town/school/inside.gdshaderinc"
#include "res://town/school/age.gdshaderinc"
uniform float live : hint_range(0.,1.) = 0.;
uniform vec2 source = vec2(1.,-1.24);	// Where the pipe goes in, x and z of the place.
uniform vec3 origin = vec3(-700.,0.,-100.);
uniform vec4 wader = vec4(0.,0.,0.,0.);	// x and z of who walks in it, how much she stirs it.
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D mirror : filter_linear, repeat_disable;	// mirror.gd: as on a screen, upside down.
uniform float mirrored : hint_range(0.,1.) = 1.;	// 0: nobody draws the mirror.
uniform vec3 deep = vec3(.17,.15,.112);

void vertex() { INSIDE_VERTEX }

// Slope of a sine wave: direction and count per metre, height in metres.
vec2 wave(vec2 p, vec2 k, float speed, float high) { return k*high*cos(dot(p,k)+TIME*speed); }

// Water shaken from below makes squares that jump between two pictures.
vec2 shiver(vec2 p, float turn, float fine) {
	float c = cos(turn), s = sin(turn);
	mat2 m = mat2(vec2(c,s),vec2(-s,c));
	vec2 q = m*p*fine;
	return transpose(m)*vec2(-sin(q.x)*cos(q.y),-cos(q.x)*sin(q.y));
}

void fragment() {
	vec3 at = air_point-origin;
	vec2 p = at.xz;
	vec2 slope = wave(p,vec2(2.1,.7),.8,.0016)+wave(p,vec2(-1.3,3.4),1.1,.0011)
		+wave(p,vec2(5.2,-4.1),1.7,.0005)+wave(p,vec2(-8.3,-6.6),2.3,.00025);
	float near = distance(p,source);
	float reach = exp(-near*.10)*.75+exp(-near*near*.8)*.8;
	float swell = .72+.28*sin(TIME*2.9-near*1.2);
	// Two pictures, never quite in step, so that it crawls and does not blink.
	float beat = sin(TIME*47.);
	// The walls throw it back crooked: no square stays a square for long.
	vec2 q = p+.021*vec2(sin(p.y*17.+p.x*5.),sin(p.x*13.-p.y*7.))+.006*vec2(sin(p.y*61.),sin(p.x*53.));
	vec2 fine = shiver(q,.35,250.)*beat+shiver(q+.013,1.25,177.)*sin(TIME*43.+1.)*.7;
	// A pixel that covers several ripples sees them as dullness, not as lines.
	float blur = max(length(dFdx(p)),length(dFdy(p)));
	float seen = 1.-smoothstep(.004,.014,blur);
	float shake = live*reach*swell;
	slope += fine*shake*.075*seen;
	vec2 off = p-wader.xy;
	float far = length(off)+.001;
	slope += off/far*cos(far*42.-TIME*11.)*.11*wader.z*exp(-far*2.1)*smoothstep(.12,.3,far);
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	// The mirror shows a flat surface. A slope looks into it a little to the side,
	// the more so the further away the thing is that stands there.
	vec3 eye = (INV_VIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz-origin;
	float far_off = length(eye-at);
	vec2 tilt = slope-fine*shake*.075*seen*.55;
	vec3 side = (VIEW_MATRIX*vec4(tilt.x,0.,tilt.y,0.)).xyz;
	vec2 bend = vec2(-side.x,side.y+side.z*.6)*vec2(.55,1.1)*min(1.,2.5/far_off+.28);
	vec2 look_up = vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+bend;
	// Nothing in here is still: a hand of blur upwards and downwards.
	vec3 there = vec3(0.);
	float spread = (.0016+.010*shake*(1.-seen))*(1.+far_off*.12);
	if (mirrored>0.) for (int i = 0; i<5; i++) there += air_radiance(texture(mirror,clamp(look_up+vec2(.12,1.)*spread*float(i-2),.001,.999)).rgb)*.2;
	// Dust, silt and what has come off the walls, in rafts that hardly move. Whoever wades
	// tears them open.
	vec2 raft = p+vec2(sin(TIME*.021+p.y*.7),cos(TIME*.017+p.x*.6))*.10;
	float skin = .62*cloud(raft*1.15+3.)+.25*cloud(raft*4.3)+.13*cloud(raft*17.);
	skin = smoothstep(.43,.66,skin)*smoothstep(.20,.75+.35*wader.z,far+.12*cloud(p*9.));
	float dust = skin*(.35+.65*smoothstep(.35,.75,cloud(raft*95.)))*mix(1.,.55,smoothstep(.002,.012,blur));
	// Crumbs of plaster and pencil shavings, a few in a square foot.
	vec2 cell = floor(raft*8.), in_ = fract(raft*8.)-.5;
	vec4 luck = fract(sin(vec4(dot(cell,vec2(12.7,78.2)),dot(cell,vec2(39.3,11.1)),dot(cell,vec2(73.2,52.2)),dot(cell,vec2(27.1,94.7))))*4375.5);
	in_ -= (luck.xy-.5)*.7;
	float turn = luck.z*6.28;
	in_ = mat2(vec2(cos(turn),-sin(turn)),vec2(sin(turn),cos(turn)))*in_;
	float crumb = step(.72-.25*skin,luck.w)*smoothstep(1.,.7,length(in_/vec2(.05+.05*luck.x,.022+.02*luck.y)))*(1.-smoothstep(.006,.02,blur));
	float lies = clamp(max(dust*.62,crumb*.9),0.,1.);
	float glance = clamp(dot(normalize(eye-at),n),0.,1.);
	// A little more than clean water would: river water carries a skin of oil and dust.
	float share = .05+.95*pow(1.-glance,3.4);
	share *= 1.-lies*.85;
	INSIDE(n,mix(night_linear(deep),mix(vec3(.175,.148,.104),vec3(.21,.18,.125),crumb),lies),mix(.03+.20*shake*(1.-seen),.8,lies),0.,vec3(0.))
	// The mirror has been through the air and the eye already.
	air_seen = mix(air_seen,there,share*mirrored);
	IRRADIANCE = vec4(air_seen,1.);
	air_mirror = vec3(.027);
	// Brown water: a hand deep it still shows the floor, at the knee no more.
	vec4 under = INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,texture(depths,SCREEN_UV).r)*2.-1.,1.);
	float through = max(0.,length(under.xyz/under.w)-length(VERTEX));
	ALPHA = clamp(max(max(share,lies),1.-.93*exp(-through*4.2)),0.,1.);
}
