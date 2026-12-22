shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// What the flood has carried in: a crate, windfalls, leaves, branches and a
// drum that came off its foot. The origin follows the waterline. Each thing
// rides as a whole about its own place on the water (CUSTOM0), the heavy ones
// slowly and deep, a leaf hardly at all. UV2 is its phase and its weight.
#include "res://storm/lot.gdshaderinc"

void vertex() {
	float phase = UV2.x*TAU;
	float weight = UV2.y;
	float t = runoff_phase(TIME)*1.14;
	float rough_ = .74+.26*storm_state.z;
	vec3 home = vec3(CUSTOM0.x,0.,CUSTOM0.y);
	lot_still = VERTEX;
	vec3 lean = mix(vec3(.030,.10,.030),vec3(.026,.045,.021),weight)
		*sin(phase*vec3(3.,1.,5.)+t*vec3(1.31,.37,1.13)*mix(1.6,1.,weight))*rough_;
	vec3 arm = VERTEX-home;
	arm += cross(lean,arm);
	NORMAL = normalize(NORMAL+cross(lean,NORMAL));
	VERTEX = home+arm;
	VERTEX.y += weight*(.0095*sin(phase+t*2.17)+.0045*sin(phase*2.+t*3.1));
	VERTEX.xz += vec2(.064,.082)*sin(phase+vec2(t*.68,t*.83))*rough_*mix(1.,.6,weight);
	LOT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 seen = lot_seen(UV,night_point,night_eye,NIGHT_NORMAL,COLOR,0.,.12,TIME);
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
}
