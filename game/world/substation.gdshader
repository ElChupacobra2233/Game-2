shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
// Coordinates, bezels and needle pivots follow equipment.py in 0.52 mm units.
uniform sampler2D channels : source_color, filter_linear_mipmap, repeat_disable;
uniform int bank = 0;
uniform bool mains = true;
uniform bool rx = false;
uniform bool tel = false;

float lamp(vec2 p, vec2 center) {
	float radius = length(p-center);
	return (1.-smoothstep(8.,14.,radius)) + .154 * (1.-smoothstep(9.,32.,radius));
}

void fragment() {
	vec4 paint = texture(surface,UV);
	vec2 p = UV*vec2(1024.,2048.);
	vec3 n = normalize(room_normal);
	NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,.0003);
	ALBEDO = paint.rgb * room_occlusion(n);
	ROUGHNESS = clamp(paint.a,.17,.82);
	METALLIC = .19;
	// The steel brackets stand the dial card away from the glass. A
	// shallow reflection travels along the upper edge as the eye lowers.
	vec2 dial = vec2(p.x-(p.x < 500.?275.:718.),p.y-819.);
	if (abs(dial.x)<154. && dial.y > -205. && dial.y < 34.) {
		float edge = smoothstep(-187.,-122.,dial.y);
		float shine = .036*smoothstep(.41,.91,abs(dot(VIEW,NORMAL)));
		shine *= 1.-smoothstep(-126.,-67.,dial.y+.46*dial.x);
		ROUGHNESS = .271;
		METALLIC = .036;
		ALBEDO += vec3(shine*.91,shine,shine);
		EMISSION = paint.rgb*vec3(1.,.677,.343)*mix(.298,.135,edge)*(mains?1.:.203);
	}
	if (p.y<445.) {
		vec2 local = (p-vec2(417.,124.))/vec2(259.,118.);
		if (min(local.x,local.y)>0. && max(local.x,local.y)<1.) {
			vec4 ink = texture(channels,vec2(local.x,(local.y+float(bank))*.25));
			ROUGHNESS = .232;
			METALLIC = .058;
			EMISSION = ink.rgb*(mains?1.03:0.);
			ALBEDO += ink.rgb*.025;
		}
		if (mains && p.y>308. && p.y<380.) {
			float line = rx ? lamp(p,vec2(449.,346.)) : 0.;
			float log_lamp = (rx||tel) ? lamp(p,vec2(543.,346.)) : 0.;
			float trunk = tel ? lamp(p,vec2(642.,346.)) : 0.;
			EMISSION = vec3(.38,1.,.43)*line + vec3(1.,.51,.14)*log_lamp + vec3(.97,.61,.13)*trunk;
		}
	}
}
