// The light on whatever is being read. It follows the lamps of the room: the
// desk lamp beyond the upper right corner, the tubes behind the reader, and
// with the mains out what little comes in by the windows on the left. Then
// somebody has to hold a flashlight to the page.
#include "res://ui/desk_light.gdshaderinc"

global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
global uniform vec4 storm_state;	// Its first number is the lightning.
uniform vec2 aim = vec2(640.,345.);	// Where the flashlight points.
uniform vec3 beside = vec3(.3,1.,0.);	// Somebody else's shadow. The middle of the head, and how deep.
uniform vec2 breath = vec2(0.);	// Whoever reads never sits quite still.
uniform float steady = 0.;	// 1 for a lamp that burns whatever the mains do.
const float BULB_HIGH = 560.;	// Above the page, in the pixels of the layout.
const float OWN_HIGH = 690.;	// The same lamp from farther up, with more of the desk in view.

// Somebody between the tubes and the page as the tubes see them: a head two
// wide with its middle at the origin, the neck, the slope of the shoulders.
float outline(vec2 q) {
	float side = abs(q.x);
	float head = length(q/vec2(1.-.17*smoothstep(-.3,1.3,q.y),1.27))-1.;
	float neck = max(side-.53-.34*smoothstep(1.05,1.75,q.y),.3-q.y);
	float body = max(.90*(1.60+.27*max(side-.45,0.)+.30*pow(max(side-1.8,0.),2.)-q.y),side-2.9);
	float low = min(neck,body);
	float h = clamp(.5+.5*(low-head)/.26,0.,1.);
	return mix(low,head,h)-.26*h*(1.-h);
}

// There are two of them side by side in every fitting, and each one throws a
// shadow of its own. SIZE is half the width of the head, in heights of the view.
float shadow(vec2 p,vec2 head,float size,float lean,float soft) {
	vec2 q = (p-head)/size;
	q = vec2(q.x+lean*q.y,q.y-lean*q.x);
	vec2 apart = vec2(.17,.03);
	return .5*(2.-smoothstep(-soft,soft,outline(q-apart))-smoothstep(-soft,soft,outline(q+apart)));
}

// The reader's own. The tubes stand behind the chair, so it falls on the lower
// half of the page.
float own(vec2 p) {
	return shadow(p,vec2(.905,.742)+breath,.148,-.04,.36);
}

// Whoever stands behind that chair is taller, and bends over from the left.
float other(vec2 p) {
	return shadow(p,beside.xy,.158,.15,.23);
}

float blackout() {
	return (1.-steady)*(1.-smoothstep(.05,.45,clamp(room_power.x/.9,0.,1.2)+.8*clamp(room_power.y/26.,0.,1.2)));
}

float desk_lamp() {
	return max(clamp(room_power.x/.9,0.,1.2),steady);
}

struct Falling {
	vec3 lamp;	// From beyond the upper right corner.
	vec3 room;	// From above and from behind the reader.
	vec3 pane;	// From the windows on the left.
};

Falling lights_at(vec2 here) {
	vec2 p = here/720.;
	float lamp = desk_lamp();
	float tubes = clamp(room_power.y/26.,0.,1.2);
	float flash = 2.6*storm_state.x;
	vec2 d = here-DESK_LAMP.xy;
	float near = BULB_HIGH*BULB_HIGH/(BULB_HIGH*BULB_HIGH+dot(d,d));
	Falling light;
	light.lamp = vec3(.430,.336,.217)*lamp*near*sqrt(near);
	light.room = vec3(.028,.0200,.0126)*lamp;	// What comes back from the desk.
	light.room += vec3(.168,.186,.163)*tubes*(1.-.68*own(p))*(1.-.96*beside.z*other(p));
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
	float near = OWN_HIGH*OWN_HIGH/(OWN_HIGH*OWN_HIGH+dot(d,d));
	vec2 p = here/720.;
	float tubes = clamp(room_power.y/26.,0.,1.2);
	vec3 light = vec3(.585,.462,.304)*near*sqrt(near)+vec3(.046,.033,.020);
	light += vec3(.128,.143,.126)*tubes*(1.-.80*shadow(p,vec2(1.02,.80),.170,-.04,.40));
	light += vec3(.010,.014,.021)+vec3(.040,.058,.088)*2.6*storm_state.x*(1.15-p.y);
	return light+vec3(.012,.0016,.0010)*clamp(room_power.w/32.,0.,1.);
}
