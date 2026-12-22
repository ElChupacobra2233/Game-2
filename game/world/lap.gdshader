shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#define ROOM_OWN_LIGHT
#include "res://world/room_light.gdshaderinc"
#include "res://world/figure_uniform.gdshaderinc"

// The operator's own cardigan, trousers and shoes (tools/station/lap.py), so
// near the eye that single stitches show.
//	UV			finish plus .125 and half its metal, and its roughness
//	UV2			the place on the sheet of the uniform
//	CUSTOM0		how open it lies, and 1 on woven cloth
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
varying vec2 cloth_;

const float SHEET = 2.04;	// Metres on the sheet.
const vec2 WALE = vec2(.0023,.0018);
const vec2 DESK = vec2(.777,.537);	// Height and front of its edge.
const vec3 PHONE = vec3(.314,.815,.349);

void vertex() {
	cloth_ = CUSTOM0.rg;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

// Two legs of yarn that meet in a V, one column wide and one row high.
float stitch(vec2 q) {
	float side = abs(fract(q.x)-.5)*2.;
	float leg = 2.*side-1.;
	return (1.-leg*leg)*(.62+.38*cos(6.2832*(q.y+.62*side)));
}

// How much of the bulb looks over the edge of the desk and past the red phone.
// The live shadow has steps as wide as a finger down here.
float bulb_seen(vec3 p) {
	vec3 to = ROOM_BULB-p;
	float share = clamp((p.z-DESK.y)/max(p.z-ROOM_BULB.z,.01),0.,1.);
	float wide = .003+.036*share;
	float seen = smoothstep(-wide,wide,p.y+to.y*share-DESK.x);
	vec3 size = vec3(.115,.065,.105);
	vec3 a = (p-PHONE)/size;
	vec3 b = to/size;
	float past = length(a+b*clamp(-dot(a,b)/dot(b,b),0.,1.));
	return seen*smoothstep(.62,1.34,past);
}

vec3 bulb(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float metal) {
	vec3 l = normalize(ROOM_BULB-p);
	float facing = dot(n,l);
	if (facing<=0.) return vec3(0.);
	vec3 h = normalize(l+v);
	float nv = clamp(dot(n,v),.04,1.);
	float a = rough*rough;
	float shape = mix(room_facet(dot(n,h),min(1.,a+.035)),room_facet(dot(n,h),min(1.,a+.16)),.42);
	vec3 mirror = mix(vec3(.04),colour,metal);
	mirror += (1.-mirror)*pow(1.-clamp(dot(l,h),0.,1.),5.);
	float shade = .5/(facing*mix(nv,1.,a)+nv*mix(facing,1.,a));
	return (colour*(1.-metal)+mirror*min(shape,42.)*shade*3.14159265)*facing*room_bulb(p)*bulb_seen(p);
}

void fragment() {
	int finish = int(floor(UV.x));
	float metal = clamp((fract(UV.x)-.125)*2.,0.,1.);
	float rough = UV.y;
	vec3 colour = room_linear(COLOR.rgb);
	float open = clamp(cloth_.x,0.,1.);
	if (finish==0) {
		vec2 at = UV2*SHEET;
		Worn cloth = worn(UV2,colour,rough,texture(grain,at*3.8).rgb);
		vec3 yarn = texture(fibers,at*37.).rgb-.49;
		vec2 q = at/WALE;
		vec2 wide = fwidth(q);
		float twill = max(texture(wool,UV2).a,cloth_.y);
		float near = (1.-smoothstep(.22,.62,max(wide.x,wide.y)))*(1.-twill);
		vec2 slope = cloth.slope+yarn.rg*mix(.16,.26,twill);
		colour = cloth.colour*(1.+.55*yarn.b);
		if (near>.0) {
			float h = stitch(q);
			slope += vec2(stitch(q-vec2(.08,0.))-stitch(q+vec2(.08,0.)),stitch(q+vec2(0.,.08))-stitch(q-vec2(0.,.08)))*near*1.1;
			colour *= mix(1.,.52+.70*h,near);
		}
		rough = cloth.rough;
		open *= cloth.cavity;
		NORMAL = normalize(NORMAL+TANGENT*slope.x+BINORMAL*slope.y);
	} else {
		vec2 at = vec2(room_position.x+room_position.y,room_position.z)*9.;
		float touched = texture(grain,at).r;
		colour *= mix(.76+.5*touched,.95+.1*touched,metal);
		rough = clamp(rough+.30*(touched-.49),.12,1.);
	}
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*room_facing(NORMAL,VERTEX,VIEW));
	vec3 v = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	ROOM_SURFACE(colour,rough,metal,open,mix(.5,1.,open)*bulb(room_position,n,v,colour,rough,metal))
}

// The bulb is in the light above. What is left is the operator's own torch.
void light() {
	if (torch_is(SPECULAR_AMOUNT)) {
		vec3 sum = room_base*torch_falling(room_position)*torch_shade(room_position,ATTENUATION)*max(dot(NORMAL,LIGHT),0.);
		if (abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) sum = room_radiance(room_display(room_seen+sum)-room_display(room_seen));
		SPECULAR_LIGHT += sum;
	}
}
