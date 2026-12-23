shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Whatever is bolted down in the flooded lot: drums, the staff, lamp posts,
// bollards, barriers, poles. UV2.y tells how much of a surface is bare metal.
#include "res://storm/lot.gdshaderinc"
// The staff (storm.gd LOT_GAUGE) is porcelain enamel. The flood leaves its film on
// it like on anything else, but it drinks nothing, and its figures stay.
const vec2 STAFF = vec2(.828,-5.834);

void vertex() {
	lot_still = VERTEX;
	LOT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	float mud = distance(night_point.xz,STAFF)<.26 ? .04 : 1.;
	vec3 seen = lot_seen(UV,night_point,night_eye,NIGHT_NORMAL,COLOR,UV2.y,mud,TIME);
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
}
