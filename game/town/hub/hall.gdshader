shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
// What the new night brings into the south hall: the pipe over the door of the
// line room, the cord, and the gray wool in the gap. It stands in the light that
// was traced for the hall. Vertices as in hub.gdshader.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float printed = 0.;
uniform float breath = 0.;			// Metres that the wool comes forward.
varying vec3 part;
varying vec3 part_face;
varying flat float stuff;

void vertex() {
	stuff = UV.x;
	if (breath!=0.) {
		// Not all of it at once: somebody lower down is a little later.
		float slow = sin(TIME*1.32-VERTEX.y*.85)*.7+sin(TIME*1.09+VERTEX.y*1.6+2.)*.3;
		VERTEX.x -= breath*slow*sin(3.14159*clamp(UV.x,0.,1.))*(.35+.65*smoothstep(0.,.5,VERTEX.y));
		stuff = 2.;
	}
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	part = VERTEX;
	part_face = NORMAL;
}

void fragment() {
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 g = normalize(hall_normal)*(FRONT_FACING ? 1. : -1.);
	if (breath!=0. && dot(g,v)<0.) g = -g;
	vec3 f = normalize(part_face);
	vec2 at = abs(f.x)>.6 ? part.zy : (abs(f.y)>.6 ? part.xz : part.xy);
	if (breath!=0.) at = vec2(UV.x*.30,UV.y);
	float size = length(fwidth(at));
	float near = 1.-smoothstep(.0012,.0040,size);
	vec4 pores = (texture(grit,at*7.8125)*2.-1.)*near;
	float patchy = texture(grit,at.yx*1.31).z;
	vec3 colour = hall_linear(clamp(COLOR.rgb,0.,1.));
	float rough = UV2.x, metal = UV2.y, cavity = 1.;
	vec2 slope = pores.xy*.07;
	if (printed>.5) {
		vec4 page = texture(ink,UV);
		colour = hall_linear(page.rgb);
		rough = .8; metal = 0.;
	} else if (int(stuff+.5)==2) {
		vec2 t = at*340.;
		float w = clamp(1.-length(fwidth(t))*.9,0.,1.);
		float weave = (sin((t.x+t.y)*6.2832)*.5+.5)*(.4+.6*(sin(t.y*6.2832)*.5+.5));
		if (breath!=0.) { cavity = clamp(COLOR.a,0.,1.); rough = .97; metal = 0.; }
		colour *= mix(1.,.83+.34*weave,w)*(.80+.42*patchy+.12*pores.z);
		slope = pores.xy*.34;
		colour *= 1.+.8*pow(1.-clamp(dot(v,g),0.,1.),2.6);
	} else {
		float dull = smoothstep(.38,.70,patchy+.14*pores.z);
		colour *= mix(1.10,.62,dull);
		rough = clamp(rough+.22*dull*metal+.08*pores.w,.12,.95);
		metal *= 1.-.45*dull;
	}
	vec3 n = hall_bump(g,slope,v);
	rough = hall_spread(g,rough);
	hall_base = colour*(1.-metal);
	hall_mirror = mix(vec3(.04),colour,metal);
	hall_seen = hall_shade_stock(p,g,n,v,colour,rough,metal,cavity);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
