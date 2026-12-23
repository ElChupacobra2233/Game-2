shader_type spatial;
render_mode fog_disabled, depth_draw_always, blend_mix;
// A river, a ditch, or a road that has gone under. The mesh is its level face.
// TANGENT is the way it runs there, COLOR.r how fast against speed, green how
// broken it is. What stands in it shows through as far as murk lets it, and a
// lamp of kind 3 (open_air.gd, sunk_lamp) glows in it. Keep render_priority -9.
#include "res://town/night_air.gdshaderinc"
#include "res://storm/strike.gdshaderinc"
#include "res://town/air/meet.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D ring : repeat_disable, filter_linear_mipmap;
uniform float speed = 1.6;		// Metres a second where COLOR.r is 1.
uniform float rough_ = 1.;		// Height of its waves.
uniform vec3 silt = vec3(.055,.040,.024);	// Colour of deep water in white light.
uniform float murk = 5.;		// Metres of water that hide the ground, as 1/metres.
uniform float open = 1.;		// Share of the sky.
uniform float rain = 1.;
varying vec3 down;

void vertex() {
	AIR_VERTEX
	down = mat3(MODEL_MATRIX)*TANGENT;
}

vec2 chop(vec2 q, float scale, float now) {
	vec4 a = texture(weather,q*scale+vec2(.03,-.11)*now);
	vec4 b = texture(weather,q.yx*scale*1.7+vec2(.17,.05)*now);
	return a.rg+b.gr-1.;
}

// What the lamps down there leave in the silt along a line of sight: way is the
// bent ray, far how long it is before it strikes something.
vec3 glimmer(vec3 p, vec3 way, float far) {
	vec3 sum = vec3(0.);
	for (int i=0; i<AIR_LAMPS; i++) {
		vec4 power = air_power(i);
		if (power.w<=0.) continue;
		if (texelFetch(town_lamps,ivec2(i,3),0).w<2.5) continue;
		vec3 at = texelFetch(town_lamps,ivec2(i,0),0).xyz;
		vec3 aim = texelFetch(town_lamps,ivec2(i,2),0).xyz;
		vec3 from = p-at;
		float b = dot(from,way);
		float h = sqrt(max(dot(from,from)-b*b,.010));
		float reach = (atan((far+b)/h)-atan(b/h))/h;
		float t = clamp(-b,0.,far);
		vec3 q = from+way*t;
		// Its beam is a cone in the silt, and round it everything is lit by what
		// has been turned about.
		float beam = air_low_beam(normalize(q+aim*.10),aim)*.8+.030;
		vec3 eats = AIR_SILT_EATS*(murk/1.1);
		sum += power.rgb*beam*reach*exp(-eats*(t+length(q)));
	}
	return sum*(murk*.55/(4.*NIGHT_PI));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = air_point;
	vec3 v = normalize(eye-p);
	float far = distance(eye,p);
	float runs = COLOR.r*speed;
	float broken = COLOR.g;
	// Two pictures of the waves, half a period apart, are carried down and take
	// turns. One alone would be torn where the current is not the same.
	float turn = 1.9;
	float a = fract(TIME/turn);
	float b = fract(TIME/turn+.5);
	float w = abs(2.*a-1.);
	vec2 q = p.xz;
	vec2 way = normalize(down.xz+vec2(.0001));
	vec2 one = q-way*(runs*(a-.5)*turn);
	vec2 two = q-way*(runs*(b-.5)*turn)+vec2(5.7,3.1);
	// Waves of a current stand across it.
	vec2 wide = mix(chop(one,.42,TIME*.3),chop(two,.42,TIME*.3),w);
	vec2 close = mix(chop(one,1.7,TIME*.6),chop(two,1.7,TIME*.6),w);
	vec2 fine = mix(chop(one,6.1,TIME),chop(two,6.1,TIME),w)*(1.-smoothstep(4.,16.,far));
	float force = rough_*(.25+.55*COLOR.r+1.1*broken);
	vec2 slope = (wide*.20+close*.16+fine*.10)*force;
	float white = 0.;
	for (int i=0; i<4; i++) {
		vec4 strike = flood_strike(i,flood_cell(i,p.xz),TIME,storm_state.z*rain);
		if (strike.w<.5 || far>13.) continue;
		float scale = FLOOD_DROP[i].y;
		// The ring goes with the water.
		vec2 offset = p.xz-strike.xy-way*(runs*strike.z);
		float r = length(offset);
		vec2 look = vec2(r/(.16*scale),strike.z/(.72*pow(scale,1.5)));
		if (look.x>1. || look.y>1.) continue;
		vec2 row = textureLod(ring,look,log2(max(1.,far*.0013/max(.06,v.y)/(.0014*scale)))).rg;
		float s = (row.r*255.-128.)/127.;
		slope += offset/max(r,.001)*(s*(.16+.84*abs(s))*(1.-smoothstep(6.,13.,far))*.8);
		white += row.g*(1.-smoothstep(6.,13.,far));
	}
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	float dull = sqrt(max(.0009,.0016*storm_state.z+.5*dot(slope,slope)*smoothstep(5.,40.,far)));
	float r_ = sqrt(max(.030,dull));
	float c = clamp(dot(n,v),.02,1.);
	float fresnel = .02+.98*pow(1.-c,5.);
	vec3 ray = reflect(-v,n);
	ray.y = max(abs(ray.y),.004);
	mat4 lens = PROJECTION_MATRIX*VIEW_MATRIX;
	mat4 back = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX;
	vec4 found = air_meet(p,normalize(ray),eye,lens,back,air_noise(FRAGCOORD.xy)+.5);
	vec3 sky = mix(air_deck(p,ray)*open,found.rgb,found.a);
	AirLit lit = air_lamps(p,n,v,r_,vec3(.02),vec4(1.));
	// The bed, bent a little by the waves, and how much water lies over it.
	vec2 at = SCREEN_UV+vec2(n.x,-n.z)*.03/max(1.,far*.5);
	vec4 hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
	vec3 bed = hit.xyz/hit.w;
	if (bed.y>p.y) {
		at = SCREEN_UV;
		hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
		bed = hit.xyz/hit.w;
	}
	float under = max(0.,p.y-bed.y);
	float thick = min(distance(bed,p),under*3.+.2);
	vec3 pass = exp(-thick*murk*vec3(.8,1.,1.5));
	vec3 fill = night_dome(vec3(0.,1.,0.))*open+lit.matt;
	vec3 body = silt*fill*(1.-pass)+night_linear(textureLod(below,at,0.).rgb)*pass*.9;
	vec3 bent = refract(-v,n,.75);
	body += glimmer(p,bent,max(.02,under/max(.15,-bent.y)));
	vec3 seen = body*(1.-fresnel)+sky*fresnel+lit.gloss;
	// Foam in rags where it breaks, and a line of it along the bank.
	vec2 rag = mix(texture(weather,one*.9).rg,texture(weather,two*.9).rg,w);
	float torn = mix(texture(weather,one*4.3).b,texture(weather,two*4.3).b,w);
	float foam = smoothstep(.62,.85,rag.r*.65+torn*.45+broken*.42-.12)*smoothstep(.05,.5,broken+.25*COLOR.r);
	foam = max(foam,(1.-smoothstep(.0,.035,under))*smoothstep(.45,.6,torn)*.6);
	seen = mix(seen,vec3(.33,.31,.26)*fill,clamp(foam,0.,1.)*.75);
	seen += fill*(.10*min(1.,white));
	AIR_HAND(n,seen,mix(silt*(1.-pass),vec3(.33,.31,.26),foam*.7),vec3(.02),r_,0.)
	// Where it hardly covers the stones it only makes them wet.
	ALPHA = smoothstep(0.,.006,under);
}
