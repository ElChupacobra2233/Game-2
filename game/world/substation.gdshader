shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
// Coordinates, bezels and needle pivots follow equipment.py in 0.52 mm units.
uniform sampler2D channels : filter_linear_mipmap, repeat_disable;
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
	NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,.0003);
	vec3 colour = paint.rgb;
	vec3 glow = vec3(0.);
	float rough = clamp(paint.a,.17,.82);
	float metal = .19;
	// Two dial cards behind glass, lit from the rear while the mains hold.
	vec2 dial = vec2(p.x-(p.x < 500.?275.:718.),p.y-819.);
	if (abs(dial.x)<154. && dial.y > -205. && dial.y < 34.) {
		rough = .17;
		metal = 0.;
		glow = paint.rgb*vec3(1.,.677,.343)*mix(.298,.135,smoothstep(-187.,-122.,dial.y))*(mains?1.6:0.);
	}
	if (p.y<445.) {
		vec2 local = (p-vec2(417.,124.))/vec2(259.,118.);
		if (min(local.x,local.y)>0. && max(local.x,local.y)<1.) {
			rough = .15;
			metal = 0.;
			glow = texture(channels,vec2(local.x,(local.y+float(bank))*.25)).rgb*(mains?1.03:0.);
		}
		if (mains && p.y>308. && p.y<380.) {
			float line = rx ? lamp(p,vec2(449.,346.)) : 0.;
			float log_lamp = (rx||tel) ? lamp(p,vec2(543.,346.)) : 0.;
			float trunk = tel ? lamp(p,vec2(642.,346.)) : 0.;
			glow = vec3(.38,1.,.43)*line+vec3(1.,.51,.14)*log_lamp+vec3(.97,.61,.13)*trunk;
		}
	}
	ROOM_SURFACE(room_linear(colour),rough,metal,1.,room_linear(glow))
}
