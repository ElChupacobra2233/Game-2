// A county road out of the corners of its mesh. Nothing is painted beforehand, so
// it can be laid along any curve and no metre of it comes twice.
//	UV		metres to the right of the middle, and metres along the road
//	UV2		how much of its lines is there, and centimetres by which water stands
//			higher or lower than usual
//	COLOR	a tint, and in alpha the share of the sky
//	CUSTOM0	cracked asphalt, gravel, mud, grass
//	CUSTOM1	leaves, concrete, how much traffic it has seen, what is seen of the lamps
#include "res://town/air/ground.gdshaderinc"
uniform float lane = 3.05;		// From the middle to the edge line.
uniform int centre = 2;			// 0 no line, 1 one that is broken, 2 two solid ones.
uniform bool edges = true;
uniform float faded = .45;		// 0 as new, 1 gone.
uniform float beads = 2.0;
const vec3 LANE_YELLOW = vec3(.62,.36,.045);
const vec3 LANE_WHITE = vec3(.60,.59,.54);
varying vec4 road_stuff;
varying vec4 road_more;

#define LANE_VERTEX AIR_VERTEX road_stuff = CUSTOM0; road_more = CUSTOM1;

// The border between two stuffs runs ragged over a hand's breadth or two.
vec4 lane_torn(vec4 w, float noise) {
	return smoothstep(vec4(.30),vec4(.70),w+(noise-.5)*.9*step(.01,w)*step(w,vec4(.99)));
}

Ground lane_ground(vec3 p, vec2 at, vec2 more, vec3 flat_) {
	vec4 broad = texture(weather,p.xz*.061);
	vec4 near_ = texture(weather,p.xz*.43);
	vec4 fine = texture(weather,p.xz*1.7);
	float noise = clamp(.5+(near_.r-.5)*1.1+(fine.g-.5)*.8,0.,1.);
	vec4 s = lane_torn(road_stuff,noise);
	vec4 m = lane_torn(vec4(road_more.x,road_more.y,0.,0.),1.-noise);
	float sum = s.x+s.y+s.z+s.w+m.x+m.y;
	if (sum>1.) {
		s /= sum;
		m /= sum;
	}
	// Four tracks of wheels. They have pressed the road down by a finger's breadth.
	float a = abs(at.x);
	float half_ = lane*.5;
	float track = exp(-pow((abs(a-half_)-.76)/.27,2.));
	float along = texture(weather,vec2(at.y*.021,.37+sign(at.x)*.2)).g;
	float worn = track*road_more.z*(.55+.6*along);
	// Where the frost has lifted it, it breaks up along the tracks first.
	float bare = max(0.,1.-s.x-s.y-s.z-s.w-m.x-m.y);
	float broken = smoothstep(.56,.70,broad.g*.55+near_.b*.30+track*.12*along+.06)*bare;
	s.x += broken;
	float dip = (track*(.30+.75*along)-.42)*.55*road_more.z*bare+(broad.r-.52)*1.1+(near_.g-.5)*.30;
	vec4 h = vec4(.5+dip*.16+more.y*.0625-.045,worn,m.x,m.y);
	return ground_at(p.xz,s,h,flat_);
}

vec4 lane_paint(vec2 at, float there, vec3 p) {
	if (there<=0.) return vec4(0.);
	float soft = fwidth(at.x)*.7+.004;
	float a = abs(at.x);
	float yellow = 0.;
	if (centre==2) yellow = 1.-smoothstep(.050-soft,.050+soft,abs(a-.105));
	if (centre==1) yellow = (1.-smoothstep(.052-soft,.052+soft,a))*step(fract(at.y/12.),.25);
	float white = edges ? 1.-smoothstep(.052-soft,.052+soft,abs(a-lane)) : 0.;
	float on = max(yellow,white);
	if (on<=0.) return vec4(0.);
	vec4 far = texture(weather,p.xz*.11);
	vec4 near_ = texture(weather,p.xz*1.3);
	// It chips stone by stone, but no line of the county ever ends in the middle.
	float left_ = clamp(1.12-faded*(.50+.40*far.r+.25*near_.g),.60,1.);
	vec3 c = mix(LANE_WHITE,LANE_YELLOW,step(white,yellow))*mix(.70,1.05,near_.r);
	return vec4(c,on*there*left_);
}
