shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// The flashlight while it hangs in the hall. In her hands it is lit by
// tools/things/scene/things.gdshader, with the same three sheets.
// COLOR.r is how much of the hall a point sees past the board and the clips.
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;	// Alpha is roughness.
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stuff : filter_linear_mipmap_anisotropic, repeat_enable;
const float STEEP = 1.5;
varying vec3 along;
varying vec3 across;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	along = MODEL_NORMAL_MATRIX*TANGENT;
	across = MODEL_NORMAL_MATRIX*BINORMAL;
}

void fragment() {
	vec3 p = hall_position;
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec4 s = texture(surface,UV), r = texture(relief,UV);
	vec3 albedo = hall_linear(s.rgb);
	float metal = texture(stuff,UV).r;
	vec2 slope = (r.rg*2.-1.)*STEEP;
	float lost = max(r.b*STEEP*STEEP-dot(slope,slope),0.);
	vec3 n = normalize(g-normalize(along)*slope.x+normalize(across)*slope.y);
	vec3 dx = dFdx(g), dy = dFdy(g);
	float alpha = s.a*s.a;
	alpha = sqrt(min(1.,alpha*alpha+lost+min(.5*(dot(dx,dx)+dot(dy,dy)),.10)));
	float rough = sqrt(alpha);
	n = normalize(n+v*max(0.,.06-dot(n,v)));
	float open = COLOR.r*mix(1.,r.a,.8);
	hall_base = albedo*(1.-metal)*open;
	hall_mirror = mix(vec3(.04),albedo,metal);
	// Its light is read a little way out, clear of the wall that it hangs on.
	hall_seen = hall_shade_surface(p+vec3(.02,0.,0.),g,n,v,albedo,rough,metal,open);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
