shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Whoever is in the call box or on the way out of it (storm/mari.gd): under the
// tube in its ceiling first, then in the rain like everything else.
#include "res://storm/figure.gdshaderinc"
#include "res://storm/box_light.gdshaderinc"

void vertex() {
	// Cloth keeps its runs of water while it moves, by where they are on the sheet.
	figure_still = UV2.x<2. ? vec3(UV.x*1.62,-UV.y*1.62,0.) : VERTEX;
	FIGURE_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	Figure it = figure_made(UV,UV2,p,night_eye,normalize(night_face),COLOR,TIME);
	// The roof keeps the sky and the lamps of the lot off, and the back is steel.
	vec3 past = max(BOX_LOW-p,p-BOX_HIGH);
	float under = 1.-smoothstep(-.10,.45,max(past.x,past.z));
	float own = clamp(it.open*1.35,0.,1.);
	it.open *= 1.-.74*under;
	it.see = vec2(it.open);
	vec3 seen = figure_lit(p,it.n,v,it.paint,it.rough,it.open,it.see,float(it.kind<3));
	vec3 bounce = BOX_COLD*(.010*under*smoothstep(-.6,1.6,p.y));
	float ndv = max(abs(dot(it.n,v)),.05);
	float f = .04+(max(1.-it.rough,.04)-.04)*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,it.n);
	seen += (it.paint*(box_matt(p,it.n)+bounce)+(box_mirror(p,ray,it.rough)*box_open(p)+bounce*.8)*f)*own;
	// The dispatch room is across from the door.
	seen += (it.paint*box_room(p,it.n)+box_window(p,ray,it.rough)*f)*(own*(.15+.85*storm_state.y));
	ALBEDO = night_film_grain(night_air(night_eye,p,figure_faint(seen,it.kind,.026)),FRAGCOORD.xy);
}
