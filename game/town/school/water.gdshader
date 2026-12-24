shader_type spatial;
render_mode fog_disabled, depth_draw_opaque;
// The river in the school. While the mains are on it stands in a fine shiver:
// ripples two fingers wide that do not travel, strongest where the pipe goes
// into the water, and they beat a little slower than the hum does.
#include "res://town/school/inside.gdshaderinc"
uniform float live : hint_range(0.,1.) = 0.;
uniform vec2 source = vec2(1.,-1.24);	// Where the pipe goes in, x and z of the place.
uniform vec3 origin = vec3(-700.,0.,-100.);
uniform vec4 wader = vec4(0.,0.,0.,0.);	// x and z of who walks in it, how much she stirs it.
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D mirror : filter_linear, repeat_disable;	// mirror.gd: as on a screen, upside down.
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
	for (int i = 0; i<5; i++) there += air_radiance(texture(mirror,clamp(look_up+vec2(.12,1.)*spread*float(i-2),.001,.999)).rgb)*.2;
	float glance = clamp(dot(normalize(eye-at),n),0.,1.);
	// A little more than clean water would: river water carries a skin of oil and dust.
	float share = .05+.95*pow(1.-glance,3.4);
	INSIDE(n,night_linear(deep),.03+.20*shake*(1.-seen),0.,vec3(0.))
	// The mirror has been through the air and the eye already.
	air_seen = air_seen*(1.-share)+there*share;
	IRRADIANCE = vec4(air_seen,1.);
	air_mirror = vec3(.027);
	// Brown water: a hand deep it still shows the floor, at the knee no more.
	vec4 under = INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,texture(depths,SCREEN_UV).r)*2.-1.,1.);
	float through = max(0.,length(under.xyz/under.w)-length(VERTEX));
	ALPHA = clamp(max(share,1.-.93*exp(-through*4.2)),0.,1.);
}
