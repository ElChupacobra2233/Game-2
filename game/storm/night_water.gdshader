shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_always;
// The flood. It has almost no colour of its own: it is a dark mirror that the
// wind and the rain keep breaking. Everything above it was drawn once more
// below it (storm.gd _mirror), and that picture is what it breaks.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;
uniform float payphone = 0.;
uniform vec4 cruiser = vec4(0.);
uniform float cruiser_scale;
uniform float road_height;
uniform vec3 stop_left;
uniform vec3 stop_right;
uniform vec4 reserve = vec4(0.);
uniform vec4 wake = vec4(0.);
uniform vec4 caller = vec4(0.);
uniform vec4 west_posts;
uniform vec4 east_posts;
uniform vec2 post_line;

void vertex() {
	NIGHT_VERTEX
}

float height(vec2 q) {
	return texture(weather,q).g;
}

// Slope of the surface in four sizes of ripple. What a pixel cannot hold is
// counted in lost, and widens the reflections instead.
vec2 ripples(vec2 p, float t, float pixel, float wind, out float lost) {
	vec2 sum = vec2(0.);
	float scale = .23;
	float amp = .0245*(.45+.75*wind);
	vec2 drift = vec2(.05,.03);
	lost = .00035;
	for (int i=0; i<4; i++) {
		float held = 1.-smoothstep(.10,.45,pixel*scale);
		vec2 q = p*scale+drift*t*(1.+float(i)*.6);
		float h = height(q);
		sum += vec2(h-height(q+vec2(.004,0.)),h-height(q+vec2(0.,.004)))*(amp*30.*held);
		lost += amp*amp*.9*(1.-held);
		p = mat2(vec2(.80,.60),vec2(-.60,.80))*p;
		scale *= 2.7;
		amp *= .92;
		drift = -drift.yx;
	}
	return sum;
}

// Rings of single drops, near enough to see them.
vec2 rings(vec2 at, float t, out float crown) {
	vec2 sum = vec2(0.);
	crown = 0.;
	for (int layer=0; layer<2; layer++) {
		vec2 place = at*(2.3+1.7*float(layer))+vec2(37.1,11.7)*float(layer);
		vec2 cell = floor(place);
		float cycle = fract(dot(cell,vec2(.78193,.45731))*dot(cell,vec2(.0564,.1137)));
		float when = t*(.9+.7*cycle)+cycle*5.731;
		vec3 h = fract(vec3(cell,floor(when))*vec3(.1031,.1030,.0973));
		h += dot(h,h.yxz+33.33);
		vec3 seed = fract((h.xxy+h.yxx)*h.zyx);
		if (seed.z>storm_state.z*1.25) continue;
		float age = fract(when);
		vec2 delta = fract(place)-(.30+.40*seed.xy);
		float radius = length(delta);
		float phase = (radius-age*.30)*34.;
		float wave = exp(-phase*phase*.16)*sin(phase*1.6)*(1.-age)*(1.-age);
		sum += delta/max(radius,.01)*wave;
		crown += (1.-smoothstep(0.,.05,radius))*(1.-smoothstep(0.,.12,age));
	}
	return sum;
}

// What the mirror shows in a direction. The twins say how far away it is.
vec3 mirrored(mat4 lens, mat4 back, vec2 here, vec3 p, vec3 r, float away, float lod) {
	vec4 clip = lens*vec4(p+vec3(r.x,-r.y,r.z)*away,1.);
	vec2 uv = clamp(clip.xy/clip.w*.5+.5,vec2(.003),vec2(.997));
	// Something that stands in front of the water is not in the mirror.
	vec4 hit = back*vec4(uv*2.-1.,textureLod(deep,uv,0.).r*2.-1.,1.);
	if (hit.y/hit.w>storm_state.w+.03) uv = here;
	return min(night_linear(textureLod(below,uv,lod).rgb),vec3(3.));
}

// A lamp that comes and goes, without a shade, in the broken surface.
vec3 trail(vec3 at, vec3 p, vec3 n, vec3 v, float a2) {
	vec3 way = at-p;
	float d2 = max(dot(way,way),.04);
	vec3 l = way/sqrt(d2);
	float ndl = max(dot(n,l),0.);
	vec3 h = normalize(l+v);
	float ndh = max(dot(n,h),0.);
	float d = ndh*ndh*(a2-1.)+1.;
	float f = .02+.98*pow(1.-max(dot(h,v),0.),5.);
	return vec3(min(a2/(NIGHT_PI*d*d)*.25/max(ndl*max(dot(n,v),.04),.02)*f*ndl/d2,6.));
}

void fragment() {
	vec3 p = night_point;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 v = normalize(eye-p);
	float far = distance(eye,p);
	float t = runoff_phase(TIME)*1.093;
	float wind = squall(TIME,p.xz)*(.5+.7*storm_state.z);
	float pixel = max(length(dFdx(p.xz)),length(dFdy(p.xz)));
	float lost;
	vec2 slope = ripples(p.xz,t,pixel,wind,lost);
	float crown = 0.;
	float close = 1.-smoothstep(6.,14.,far);
	if (close>.001) slope += rings(p.xz,t,crown)*(.34*close);
	if (wake.w>0.) {
		// Short bow waves where the line worker wades through the car park.
		vec2 offset = p.xz-wake.xy;
		float d = length(offset*vec2(1.6,1.-.63*clamp(offset.y,0.,1.)));
		slope += wake.w*.16*sin(d*24.-wake.z*10.)*(1.-smoothstep(.04,.94,d))*normalize(offset+vec2(.001));
	}
	if (caller.z>0.) {
		// Something stands in the water and does not shift its weight.
		vec2 offset = p.xz-caller.xy;
		float d = length(offset);
		if (d<.9) slope += .10*sin(67.*d-7.13*t)*(1.-smoothstep(.10,.60,d))*offset/max(d,.01);
	}
	// Eddies where the apron chains pass below the surface.
	float cross_row = p.z-post_line.x-p.x*post_line.y;
	if (abs(cross_row)<.94) {
		vec4 posts = min(abs(p.x-west_posts),abs(p.x-east_posts));
		float d = length(vec2(min(min(posts.x,posts.y),min(posts.z,posts.w)),cross_row*.436));
		slope += .07*sin(d*62.-t*6.)*(1.-smoothstep(.06,.42,d))*vec2(0.,1.);
	}
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	float ndv = max(dot(n,v),.03);
	float spread = sqrt(lost);
	// Ripples too fine to see turn part of the surface to the eye.
	float fresnel = .02+.98*pow(1.-ndv,5.)/(1.+22.*spread);
	// How far off the mirrored picture is at this pixel.
	float depth = textureLod(deep,SCREEN_UV,0.).r;
	vec4 behind = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth*2.-1.,1.);
	float away = clamp(length(behind.xyz/behind.w)-far,.05,180.);
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	mat4 lens = PROJECTION_MATRIX*VIEW_MATRIX;
	mat4 back = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX;
	vec3 seen = vec3(0.);
	for (int i=0; i<6; i++) {
		float s = ((float(i)+noise)/6.-.5)*3.2*spread;
		vec3 r = reflect(-v,normalize(n+vec3(-v.x,0.,-v.z)*s));
		r.y = max(abs(r.y),.004);
		seen += mirrored(lens,back,SCREEN_UV,p,r,away,clamp(log2(1.+spread*60.),0.,3.));
	}
	seen *= fresnel/6.;
	// Silt gives a little of the light back.
	seen += vec3(.030,.025,.017)*(night_dome(vec3(0.,1.,0.))+night_lamps(p,vec3(0.,1.,0.)))*(1.-fresnel);
	float a2 = max(.0016,lost*2.+.0012);
	seen += night_gloss(p,n,v,sqrt(sqrt(a2)),vec3(.02))*1.0;
	if (reserve.w>0.) seen += vec3(26.,29.,31.)*reserve.w*trail(reserve.xyz,p,n,v,a2);
	seen += vec3(2.6,.045,.012)*(trail(stop_left,p,n,v,a2)+trail(stop_right,p,n,v,a2));
	if (cruiser.z+cruiser.w>0. && p.z<-1.) {
		vec3 bar = vec3(cruiser.x-.296*cruiser_scale,road_height+1.586*cruiser_scale,cruiser.y);
		vec3 lamp = vec3(cruiser.x+2.497*cruiser_scale,road_height+.666*cruiser_scale,cruiser.y);
		seen += (vec3(16.,.5,.1)*cruiser.z+vec3(.4,2.2,20.)*cruiser.w)*trail(bar,p,n,v,a2);
		seen += vec3(22.,19.,14.)*(cruiser.z+cruiser.w)*trail(lamp,p,n,v,a2);
	}
	if (p.x<-3. && abs(p.z)<6.) {
		seen += vec3(1.1,2.1,2.5)*trail(vec3(-7.23,1.53,1.22),p,n,v,a2);
		seen += vec3(7.,3.,.4)*payphone*trail(vec3(-7.34,2.02,1.22),p,n,v,a2);
	}
	// A drop that has just struck throws a little water up.
	seen += crown*close*.5*(night_dome(vec3(0.,1.,0.))+night_lamps(p,vec3(0.,1.,0.)));
	ALBEDO = night_film_grain(night_air(eye,p,seen),FRAGCOORD.xy);
	ALPHA = 1.;
}
