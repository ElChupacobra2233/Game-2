#ifndef KIT_STUFF
#define KIT_STUFF
// The light in and round Kit's house. The flame on the stove is
// the only lamp of the house, and what the walls send back is worked out here.
#include "res://storm/night.gdshaderinc"
#include "res://world/torch.gdshaderinc"
uniform vec3 flame_at;			// In the world.
uniform float flame = 0.;		// How far it is up, 0 to 1.
uniform float pilot = 0.;
uniform vec3 room_mid;			// Middle of the kitchen,
uniform vec3 room_half;			// half its size. Outside of it there is rain.
uniform bool outside = false;
uniform vec3 beam_at;			// The one good head lamp of the truck,
uniform vec3 beam_way;
uniform float beam = 0.;
varying vec3 at;
varying vec3 facing;
varying vec3 base;
varying vec3 mirror;
varying float rough;
varying vec3 seen;

const vec3 GAS = vec3(.46,.68,1.);
const vec3 WALLS = vec3(.95,1.,.92);
const vec3 HEAD = vec3(1.,.84,.58);

void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = MODEL_NORMAL_MATRIX*NORMAL;
}

vec3 returned(vec3 n) {
	// What has gone round the room once: strongest near the stove and from the
	// lit ceiling over it.
	vec3 to = flame_at+vec3(0.,.75,.15)-at;
	float d2 = dot(to,to);
	float even = .012+.075*(.45+.55*max(0.,dot(n,to/sqrt(d2+1e-4))))/(d2+.55);
	return vec3(.30,.52,1.)*WALLS*(even*(flame+pilot*.012)*5.2);
}

// Light for a face whose base, mirror and rough are set. w is its normal in the
// world, open how much of the room it sees.
vec3 arrive(vec3 w, vec3 v, float open) {
	vec3 seen_;
	vec3 falls = torch_return(at,w)*open;
	vec3 round_;
	if (outside) {
		falls += night_dome(w)*open;
		vec3 to = beam_at-at;
		float d2 = dot(to,to);
		vec3 l = to/sqrt(d2);
		float c = dot(-l,beam_way);
		float shaft = beam*(smoothstep(.93,.995,c)+.05*smoothstep(.5,.95,c))/(d2+1.);
		falls += HEAD*(shaft*max(0.,dot(w,l))/NIGHT_PI);
		vec3 h = normalize(l+v);
		float a = max(rough*rough,.02);
		float nh = max(0.,dot(w,h));
		float d = nh*nh*(a*a-1.)+1.;
		seen_ = HEAD*mirror*(shaft*max(0.,dot(w,l))*min(a*a/(NIGHT_PI*d*d)*.6,14.));
		round_ = night_deck(reflect(-v,w))*open;
	} else {
		falls += returned(w)*open;
		seen_ = vec3(0.);
		round_ = returned(reflect(-v,w))*open*1.2;
	}
	float edge = pow(1.-clamp(dot(w,v),0.,1.),5.);
	vec3 f = mirror+(max(vec3(1.-rough),mirror)-mirror)*edge;
	seen_ += base*falls+round_*f;
	return seen_;
}

#define KIT_FACE(normal, open) NORMAL = normal; seen = arrive(normalize((INV_VIEW_MATRIX*vec4(normal,0.)).xyz),normalize(CAMERA_POSITION_WORLD-at),open); \
	ALBEDO = vec3(1.); IRRADIANCE = vec4(seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;

// The burner is a ring as wide as a hand, not a point. What lies right beside it
// gets less than a point would give.
float near_ring(vec3 p) {
	float d2 = dot(p-flame_at,p-flame_at);
	return d2/(d2+.030);
}

void light() {
	float turned = dot(NORMAL,LIGHT);
	if (turned>0. && ATTENUATION>0.) {
		bool torch = torch_is(SPECULAR_AMOUNT);
		vec3 falling = torch ? torch_falling(at)*torch_shade(at,ATTENUATION)*3.14159265 : LIGHT_COLOR*ATTENUATION*near_ring(at);
		vec3 h = normalize(LIGHT+VIEW);
		float nh = clamp(dot(NORMAL,h),0.,1.);
		float a = min(1.,rough*rough+(torch ? .04 : .06));
		float d = nh*nh*(a*a-1.)+1.;
		float k = a*.5;
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float shape = min(a*a/(3.14159265*d*d)*.25/((turned*(1.-k)+k)*(nv*(1.-k)+k)),42.);
		vec3 f = mirror+(1.-mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
		vec3 sum = (base*.318309886+f*shape)*turned*falling;
		// This renderer adds shadowed lamps after the encoding. What it gets is the
		// step they make there.
		SPECULAR_LIGHT += night_linear(max(vec3(0.),night_film(seen+sum)-night_film(seen)));
	}
}
#endif
