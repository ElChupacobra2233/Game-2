// The flashlight with its shadows, on a finish of the shed. As in
// world/torch.gdshaderinc and town/night_air.gdshaderinc, but on top of
// storm/night.gdshaderinc, which declares torch_at and torch_along by itself.
// A finish ends with SHED_HAND(normal, radiance, matt colour, mirror, rough).
global uniform vec4 torch_patch;	// Middle of the lit patch, and what it sends back.
global uniform vec4 torch_face;		// Which way that wall looks, and the patch's size.
global uniform sampler2D torch_beam : filter_linear, repeat_disable;

const vec3 TORCH_COLOUR = vec3(1.,.71,.41);
const float TORCH_WIDE = .72;		// As in torch_beam.py.
const float TORCH_SPREAD = 1.5;
const float TORCH_SKIRT = .018;
// A mirror this wide does not gather its beam in the first hand's breadth.
const float TORCH_NEAR = .28;
// light_specular of this lamp, twice, with live shadows and without.
const float TORCH_CASTS = 1.21875;
const float TORCH_PLAIN = 1.28125;

bool torch_is(float tag) {
	return abs(tag-.5*(TORCH_CASTS+TORCH_PLAIN))<.04;
}

// What falls on a surface that faces the lens, as the radiance of white paper.
vec3 torch_falling(vec3 p) {
	vec3 to = p-torch_at.xyz;
	float along = dot(to,torch_along.xyz);
	if (along<=.001) return vec3(0.);
	vec3 side = normalize(cross(torch_along.xyz,vec3(0.,1.,.0001)));
	vec3 over = cross(side,torch_along.xyz);
	float s = sin(torch_along.w), c = cos(torch_along.w);
	vec2 off = vec2(dot(to,side),dot(to,over))/along;
	off = vec2(off.x*c-off.y*s,off.x*s+off.y*c);
	float r = length(off);
	float q = r/(TORCH_SPREAD*TORCH_WIDE);
	float beam = texture(torch_beam,.5+.5*off*sqrt(min(q,1.))/max(r,1e-5)).r;
	beam = beam*beam+TORCH_SKIRT*smoothstep(1.,.55,q);
	float d = length(to)+TORCH_NEAR;
	return TORCH_COLOUR*(torch_at.w*beam/(d*d));
}

// The renderer's own fall-off goes with the square of the distance and has a
// flat cone. What is left of it after that is the shadow.
float torch_shade(vec3 p, float attenuation) {
	vec3 to = p-torch_at.xyz;
	return min(1.,attenuation*dot(to,to));
}

// The patch is a lamp of its own, and in a dark hall it shows the rest.
vec3 torch_return(vec3 p, vec3 n) {
	if (torch_patch.w<=0.) return vec3(0.);
	vec3 to = torch_patch.xyz-p;
	float square = dot(to,to)+torch_face.w;
	vec3 l = to*inversesqrt(square);
	float leaves = max(dot(torch_face.xyz,-l),0.);
	float lands = max(.25+.75*dot(n,l),0.);
	// What has gone round the room once more has no direction left.
	return TORCH_COLOUR*vec3(1.,.93,.84)*torch_patch.w*(leaves*lands/square+.035/(1.+square));
}

const float SHED_REACH = 14.;	// spot_range of world/torch.gd.
const float SHED_EYES = 1.9;	// Whoever walks about out here has got used to the dark.
varying vec3 shed_seen;
varying vec3 shed_base;
varying vec3 shed_mirror;
varying float shed_rough;

vec3 shed_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}
vec3 shed_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}
vec3 shed_gain(vec3 light) {
	return light*(1.+SHED_EYES*exp(-max(light.r,max(light.g,light.b))*9.));
}
vec3 shed_grain(vec3 light, vec2 pixel, float time) {
	float n = fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(time*60.),64.),vec2(.06711056,.00583715))))-.5;
	return max(vec3(0.),light*(1.+.02*n)+.00035*n);
}
float shed_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(NIGHT_PI*d*d);
}

#define SHED_HAND(N, SEEN, MATT, MIRROR, ROUGH) shed_seen = shed_grain(shed_gain(SEEN),FRAGCOORD.xy,TIME); \
	shed_base = MATT; \
	shed_mirror = MIRROR; \
	shed_rough = ROUGH; \
	NORMAL = normalize((VIEW_MATRIX*vec4(N,0.)).xyz); \
	ALBEDO = vec3(1.); \
	IRRADIANCE = vec4(shed_seen,1.); \
	ROUGHNESS = 1.; \
	METALLIC = 0.; \
	SPECULAR = 0.;

void light() {
	float facing = dot(NORMAL,LIGHT);
	if (torch_is(SPECULAR_AMOUNT) && ATTENUATION>0. && facing>0.) {
		vec3 to = night_point-torch_at.xyz;
		float d2 = dot(to,to);
		// The renderer lets its lamp fade towards the end of its reach. Take that
		// back, only the shadow is wanted.
		float fade = 1.-d2*d2/(SHED_REACH*SHED_REACH*SHED_REACH*SHED_REACH);
		float shade = min(1.,ATTENUATION*d2/max(fade*fade,.02));
		vec3 h = normalize(LIGHT+VIEW);
		float nh = min(max(dot(NORMAL,h),0.),.99999);
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float a = shed_rough*shed_rough;
		float shape = min(mix(shed_facet(nh,min(1.,a+.022)),shed_facet(nh,min(1.,a+.06)),.42),42.);
		float k = max(a,.01)*.5;
		vec3 f = shed_mirror+(1.-shed_mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
		vec3 sum = shed_base*(facing/NIGHT_PI)+f*(shape*.25*facing/((facing*(1.-k)+k)*(nv*(1.-k)+k)));
		sum *= torch_falling(night_point)*(NIGHT_PI*shade);
		// The eye that gained in the dark gains here as well.
		sum *= 1.+SHED_EYES*exp(-9.*max(sum.g,max(sum.r,sum.b))-3.1*max(shed_seen.g,max(shed_seen.r,shed_seen.b)));
		// This renderer adds a lamp with shadows after it has turned the light into
		// display values. Return the step that it makes there, not the light.
		if (abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) sum = shed_radiance(shed_display(shed_seen+sum)-shed_display(shed_seen));
		SPECULAR_LIGHT += sum;
	}
}
