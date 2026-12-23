shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://desk/lead_curve.gdshaderinc"
uniform bool stowed = true;
varying float opacity;

vec3 support(float t) {
	vec3 rest = line_at(t);
	return stowed ? rest : pull(t,rest);
}

void vertex() {
	float t = UV.x;
	vec3 center = support(t);
	vec2 ahead = support(t+.019).xz-center.xz;
	vec2 behind = center.xz-support(t-.019).xz;
	vec2 forward = ahead+behind;
	vec2 transverse = vec2(-forward.y,forward.x)/max(.000002,length(forward));
	float coil = smoothstep(.034,.076,t)*(1.-smoothstep(.857,.905,t));
	float radius = (.008+(red?.014:.012)*coil)*(red?1.:.805);
	// In a tight bend a wide strip would fold over itself and lie there twice.
	float turn = abs(atan(ahead.x*behind.y-ahead.y*behind.x,dot(ahead,behind)));
	radius = min(radius,.44*(length(ahead)+length(behind))/max(turn,.01));
	float sheet = stowed?0.:fold_at(center.xz).y;
	float contact = 1.-smoothstep(.771,.801,center.y-sheet);
	vec2 on_wood = 1.-smoothstep(vec2(1.295,.491),vec2(1.317,.499),abs(center.xz));
	opacity = contact*on_wood.x*on_wood.y;
	center.xz += transverse*UV.y*radius + vec2(-.00091,.00137);
	float stock = stowed?0.:fold_at(center.xz).y;
	VERTEX = vec3(center.x,.76065+stock+.00036*smoothstep(.0,.002,stock),center.z);
}

void fragment() {
	float d = abs(UV.y);
	float center = 1.-smoothstep(.016,.975,d);
	ALBEDO = vec3(.018,.009,.002);
	ALPHA = (.27*center + .293*exp(-6.7*d*d))*opacity;
}
