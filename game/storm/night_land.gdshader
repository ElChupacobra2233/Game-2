shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// High ground, timber and banks. At night they are what the sky is not, and the
// cloud decides how much of them there is.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D shape : repeat_enable, filter_linear_mipmap;
// 0 earth and trunks, 1 firs cut out of a sheet, 2 the ridges beyond the valley.
uniform int kind = 0;
// Horizontal road positions of Bus 7 and Medic 3, visibility and beacon level.
uniform vec4 traffic = vec4(0.);

void vertex() {
	if (kind==1) {
		float sway = sin(TIME*1.8+VERTEX.z*.33+VERTEX.x*.12)+sin(TIME*3.1+VERTEX.z*.73)*.36;
		float wind = squall(TIME-.46,VERTEX.xz);
		VERTEX.x += (sway*.68+.52+wind)*storm_state.z*(.103+.085*wind)*pow(max(0.,1.-UV.y),1.87);
	}
	NIGHT_VERTEX
}

// A few minutes of arc through wet glass. Trees and hanging fog interrupt it.
float marker(vec2 d) {
	float radius = dot(d,d);
	return exp(-46.*radius)+.10*exp(-5.*radius)+.02*exp(-.8*radius);
}

vec3 road_light(vec2 at, float cloud) {
	float y = at.y-15.84-.044*at.x-.067*sin(.91*at.x);
	if (abs(y)>2.1 || at.x<-.54 || at.x>22.) return vec3(0.);
	vec3 light = vec3(0.);
	if (traffic.x>0.) {
		vec2 bus = vec2(at.x-traffic.x,y);
		// Three high clearance lamps, one low red marker and the wash
		// across the road ahead. The carriage stays dark between them.
		light += vec3(1.7,.62,.06)*(marker(bus-vec2(-1.27,.72))+marker(bus-vec2(-.27,.72))+marker(bus-vec2(.73,.72)));
		light += vec3(1.5,.03,.006)*marker(bus-vec2(-1.27,.24));
		light += vec3(2.4,1.9,1.1)*marker(bus-vec2(1.226,.31));
		vec2 beam = (bus-vec2(2.16,.18))*vec2(.71,4.3);
		light += vec3(.12,.10,.05)*cloud*exp(-dot(beam,beam));
	}
	if (traffic.y>0.) {
		vec2 medic = vec2(at.x-traffic.y,y);
		// A mechanical rotor behind a ruby dome. Reduced flashes keep the
		// light constant while the truck follows the same road.
		light += vec3(2.6,.05,.02)*marker(medic-vec2(.037,.67))*traffic.w;
		light += vec3(2.,2.2,2.2)*marker(medic-vec2(.952,.27));
		vec2 haze = (medic-vec2(0.,.716))*vec2(.73,1.32);
		light += vec3(.18,.006,.002)*traffic.w*cloud*exp(-dot(haze,haze));
	}
	return light*traffic.z;
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	float grain = .5;
	if (kind==1) {
		vec4 twig = texture(shape,UV);
		if (twig.a<.40) discard;
		grain = twig.r;
	}
	if (kind==2) {
		vec4 slope = texture(shape,UV,-.57);
		if (slope.a<.51) discard;
		grain = slope.r*.6;
	}
	vec3 way = p-night_eye;
	float far = length(way);
	float bearing = atan(p.x,-p.z);
	// Leaves turn to every side, so a stand of trees has no one normal.
	vec3 n = normalize(vec3(-way.x/far,.55,-way.z/far));
	vec3 colour = mix(vec3(.008,.011,.008),vec3(.026,.030,.022),grain);
	vec3 seen = colour*(night_dome(n)+night_lamps(p,n));
	float drift = texture(weather,vec2(bearing*1.9+TIME*.0021,p.y*.021)).r;
	if (kind==0 && traffic.z>0. && COLOR.b>.91 && COLOR.g<.05) seen += road_light(p.xy,drift);
	seen = night_air(night_eye,p,seen);
	// The deck comes down over the high ground and takes the tops.
	float torn = texture(weather,vec2(bearing*5.3-TIME*.0034,p.y*.057)).g;
	float foot = kind==2 ? 14. : 20.;
	float veil = smoothstep(foot-7.,foot+14.,p.y+20.*(drift-.5)+10.*(torn-.5))*smoothstep(58.,95.,far);
	if (kind==2) veil = max(veil,.42+.30*drift);
	seen = mix(seen,night_deck(way/far)*(.72+.42*drift)+night_glare(night_eye,p),veil);
	ALBEDO = night_film_grain(seen,FRAGCOORD.xy);
}
