shader_type spatial;
render_mode blend_premul_alpha, cull_back, depth_draw_never, unshaded, shadows_disabled;
#define PLACE_OWN_LIGHT
#include "res://town/place_light.gdshaderinc"
// Glass, water and clear plastic. What stands behind is dimmed, the rest is reflection
// and the dirt on it. The flashlight shows as a spark and on the dirt.
uniform vec3 tint = vec3(.9);
uniform float rough = .06;
uniform float haze = .04;

void vertex() {
	PLACE_VERTEX
}

void fragment() {
	vec3 n = place_into(normalize(mat3(INV_VIEW_MATRIX)*NORMAL)), v = place_into(normalize(mat3(INV_VIEW_MATRIX)*VIEW));
	vec3 r = reflect(-v,n);
	PlaceLight light = place_lit(place_at,n,n,r);
	float facing = clamp(dot(n,v),.02,1.);
	float mirror = .04+.96*pow(1.-facing,5.);
	vec3 seen = place_mix(place_polish(place_at,r,rough,1.,light.toward),light.tone)*mirror+place_shine(place_at,n,v,rough,vec3(.04),light);
	vec3 from = place_world(place_at);
	vec3 beam = torch_falling(from);
	vec3 l = place_into(normalize(torch_at.xyz-from)), h = normalize(l+v);
	float a = rough*rough+.022;
	seen += beam*max(dot(n,l),0.)*min(place_facet(clamp(dot(n,h),0.,1.),a),60.)*mirror*.8;
	float dirt = haze*(1.+2.*pow(1.-facing,2.))*mix(.6,1.4,COLOR.r);
	seen += vec3(.62,.58,.50)*(light.falling+beam*(.25+.75*abs(dot(n,l))))*dirt;
	// Thick at the rim, where one looks along the wall of it.
	float wall = pow(1.-facing,2.5);
	vec3 through = tint*mix(vec3(1.),tint*tint,wall);
	float shut = clamp(1.-dot(through,vec3(.333))*(1.-mirror)*(1.-dirt)+min((1.-min(tint.r,min(tint.g,tint.b)))*4.4,.35)*wall,0.,1.);
	ALBEDO = seen/(1.+max(seen.r,max(seen.g,seen.b))*.2);
	ALPHA = shut;
}
