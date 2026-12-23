shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// A thing in the hand. Its three sheets come from tools/desk/things_model.py.
// COLOR.r is how much of the room a point sees past the hand that holds it.
#define HALL_OWN_VERTEX
#include "carry.gdshaderinc"
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lip = 0.;	// Only the torch has one.
const float STEEP = 1.5;
varying vec3 along;
varying vec3 across;
varying float grit;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	along = MODEL_NORMAL_MATRIX*TANGENT;
	across = MODEL_NORMAL_MATRIX*BINORMAL;
}

// A round light of some size in a glossy face. falling is what it gives to white paper.
vec3 lamp_in(vec3 n, vec3 v, vec3 to, float size, vec3 falling, float rough, vec3 f0) {
	float d = max(length(to),.001);
	vec3 l = to/d;
	float facing = dot(n,l);
	if (facing<=0.) return vec3(0.);
	vec3 h = normalize(l+v);
	float a = max(rough*rough,.0025);
	float wide = min(1.,a+.5*size/d);
	float nv = clamp(dot(n,v),.04,1.);
	float shade = .5/(facing*mix(nv,1.,wide)+nv*mix(facing,1.,wide));
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(l,h),0.,1.),5.);
	return 3.14159265*fresnel*min(hall_facet(clamp(dot(n,h),0.,1.),wide),60.)*shade*facing*falling;
}

void fragment() {
	vec3 p = hall_position;
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec4 s = texture(surface,UV), r = texture(relief,UV);
	vec2 m = texture(stuff,UV).rg;
	vec3 albedo = hall_linear(s.rgb);
	float metal = m.r;
	vec2 slope = (r.rg*2.-1.)*STEEP;
	float lost = max(r.b*STEEP*STEEP-dot(slope,slope),0.);
	float kind = floor(COLOR.g*4.+.5);
	float rough = s.a;
	if (kind==1.) {	// Rubber over the switch.
		albedo = vec3(.018); metal = 0.; rough = .62; slope = vec2(0.); lost = 0.;
	}
	vec3 n = normalize(g-normalize(along)*slope.x+normalize(across)*slope.y);
	vec3 dx = dFdx(g), dy = dFdy(g);
	float alpha = rough*rough;
	alpha = sqrt(min(1.,alpha*alpha+lost+min(.5*(dot(dx,dx)+dot(dy,dy)),.10)));
	rough = sqrt(alpha);
	n = normalize(n+v*max(0.,.06-dot(n,v)));
	float open = COLOR.r*mix(1.,r.a,.8);
	vec3 f0 = mix(vec3(.04),albedo,metal);
	hall_base = albedo*(1.-metal)*open;
	hall_mirror = f0;
	hall_seen = hall_shade_surface(p,g,n,v,albedo,rough,metal,open);
	// The bright patch ahead and the lit air in front of the lens, on the gloss.
	float clear = clamp(open*1.5-.15,0.,1.);
	vec3 to = torch_patch.xyz-p;
	float square = dot(to,to)+torch_face.w;
	if (torch_patch.w>0.) hall_seen += clear*lamp_in(n,v,to,2.*sqrt(torch_face.w),TORCH_COLOUR*vec3(1.,.93,.84)*torch_patch.w*max(dot(torch_face.xyz,-normalize(to)),0.)/square,rough,f0);
	to = carry_haze.xyz-p;
	hall_seen += clear*lamp_in(n,v,to,.16,TORCH_COLOUR*carry_haze.w/(dot(to,to)+.006),rough,f0);
	// What stands behind whoever holds it: grey, soft, from above.
	hall_seen += clear*lamp_in(n,v,carry_from*2.,2.2,carry_fill,rough,f0);
	// The edge of the glass and the lip round it carry some of the light outwards.
	if (torch_at.w>0.) {
		float behind = dot(torch_at.xyz-p,torch_along.xyz);
		hall_seen += TORCH_COLOUR*(torch_at.w*lip*exp(-max(behind-.004,0.)/.0016)*step(behind,.03))*(albedo+.05);
	}
	if (kind==2.) hall_seen = TORCH_COLOUR*torch_at.w*.35;	// The mirror round the bulb.
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
