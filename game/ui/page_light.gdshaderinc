// The light on whatever is being read. It follows the lamps of the room: the
// desk lamp beyond the upper right corner, the tubes behind the reader, and
// with the mains out what little comes in by the windows on the left. Then
// somebody has to hold a flashlight to the page.
#include "res://ui/desk_light.gdshaderinc"

global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
global uniform vec4 storm_state;	// Its first number is the lightning.
uniform vec2 aim = vec2(640.,345.);	// Where the flashlight points.
uniform vec3 beside = vec3(.3,1.,0.);	// Somebody else's shadow. Crown and depth.
uniform vec2 breath = vec2(0.);	// Whoever reads never sits quite still.
uniform float steady = 0.;	// 1 for a lamp that burns whatever the mains do.
const float BULB_HIGH = 700.;	// Above the page, in the pixels of the layout.

// Head and shoulders of somebody between the tubes and the page, far out of
// focus. The place of the crown and the size are in page heights.
float figure(vec2 p,vec2 crown,float size) {
	vec2 q = (p-crown)/size;
	float head = length((q-vec2(0.,.26))/vec2(.185,.26));
	float body = length((q-vec2(0.,1.13))/vec2(.62,.58));
	return max(1.-smoothstep(.76,1.20,head),1.-smoothstep(.88,1.12,body));
}

// The reader's own. The tubes stand behind the chair, so it falls on the lower
// half of the page: the back of a bent head, the neck, the slope of both shoulders.
float own(vec2 p) {
	vec2 q = p-vec2(.862,.765)-breath;
	float head = length(q/vec2(.158,.178));
	float body = length((q-vec2(.012,.442))/vec2(.60,.345));
	float neck = length((q-vec2(.004,.16))/vec2(.105,.15));
	float near = min(min(head,neck+.10),body);
	return 1.-smoothstep(.52,1.42,near);
}

float blackout() {
	return 1.-smoothstep(.05,.45,clamp(room_power.x/.9,0.,1.2)+.8*clamp(room_power.y/26.,0.,1.2));
}

struct Falling {
	vec3 lamp;	// From beyond the upper right corner.
	vec3 room;	// From above and from behind the reader.
	vec3 pane;	// From the windows on the left.
};

Falling lights_at(vec2 here) {
	vec2 p = here/720.;
	float lamp = clamp(room_power.x/.9,0.,1.2);
	float tubes = clamp(room_power.y/26.,0.,1.2);
	float flash = 2.6*storm_state.x;
	vec2 d = here-DESK_LAMP.xy;
	float near = BULB_HIGH*BULB_HIGH/(BULB_HIGH*BULB_HIGH+dot(d,d));
	Falling light;
	light.lamp = vec3(.446,.349,.226)*lamp*near*sqrt(near);
	light.room = vec3(.028,.0200,.0126)*lamp;	// What comes back from the desk.
	light.room += vec3(.086,.097,.086)*tubes*(1.-.86*own(p))*(1.-.97*beside.z*figure(p,beside.xy,1.15));
	light.room += vec3(.0050,.0070,.0105)+vec3(.012,.0016,.0010)*clamp(room_power.w/32.,0.,1.);
	light.pane = vec3(.052,.075,.114)*flash*(1.10-.55*p.x)*(1.15-p.y);
	float dark = blackout();
	if (dark>0.) {
		// It is gone before it has crossed the page.
		float pane = exp(-max(here.x-120.,0.)/330.)*(1.08-.42*p.y);
		light.pane += vec3(.092,.121,.152)*pane*dark;
		float r = length(here-aim);
		float ring = (r-196.)/34.;
		float beam = .50*exp(-r*r/23000.)+.115*exp(-r*r/96000.)+.030*exp(-ring*ring);
		light.room += vec3(1.,.93,.77)*beam*dark;
	}
	return light;
}

vec3 light_at(vec2 here) {
	Falling light = lights_at(here);
	return light.lamp+light.room+light.pane;
}

// The closing report and the personnel file lie under a lamp of their own.
vec3 own_lamp(vec2 here) {
	vec2 d = here-DESK_LAMP.xy;
	float near = DESK_LAMP.z*DESK_LAMP.z/(DESK_LAMP.z*DESK_LAMP.z+dot(d,d));
	vec2 p = here/720.;
	float tubes = clamp(room_power.y/26.,0.,1.2);
	vec3 light = vec3(.64,.515,.345)*1.22*near*sqrt(near)+vec3(.046,.033,.020)*1.22;
	light += vec3(.176,.200,.176)*tubes*(1.-.88*figure(p,vec2(1.06,.775),1.1));
	light += vec3(.010,.014,.021)+vec3(.040,.058,.088)*2.6*storm_state.x*(1.15-p.y);
	return light+vec3(.012,.0016,.0010)*clamp(room_power.w/32.,0.,1.);
}
