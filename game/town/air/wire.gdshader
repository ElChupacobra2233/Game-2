shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
// Wires. A strip along the line, turned to the eye and never thinner than a
// pixel: what it lacks in width it loses in strength.
//	NORMAL	the way the wire runs	UV.y	0 or 1, its two sides
#include "res://town/night_air.gdshaderinc"
uniform float width = .012;
uniform vec3 colour = vec3(.030,.032,.034);
varying float thin;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 along = normalize(mat3(MODEL_MATRIX)*NORMAL);
	vec3 way = CAMERA_POSITION_WORLD-p;
	float far = length(way);
	float pixel = far/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
	float wide = max(width,pixel*1.25);
	thin = width/wide;
	p.xz += vec2(.8689,.4949)*(sin(TIME*1.3+p.x*.2+p.z*.31)*.03*storm_state.z*UV.x*(1.-UV.x)*4.);
	p += normalize(cross(along,way/far))*((UV.y-.5)*wide);
	air_point = p;
	air_face = normalize(way/far-along*dot(way/far,along));
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	vec3 n = normalize(air_face+vec3(0.,.4,0.));
	AirLit lit = air_lamps(air_point,n,v,.35,vec3(.05),vec4(1.));
	vec3 torch = torch_at.w>0. ? torch_falling(air_point) : vec3(0.);
	vec3 seen = colour*(night_dome(n)+lit.matt+torch)+lit.gloss*.5+night_dome(vec3(0.,1.,0.))*.05;
	ALBEDO = night_film(air_through(CAMERA_POSITION_WORLD,air_point,seen));
	ALPHA = thin;
}
