shader_type spatial;
#include "res://world/room_light.gdshaderinc"
// What has come through the roof since Tuesday, in the pail under the leak.
// It is as brown as tea, and the pail shows through it: its seam, the silt and
// the crumbs of ceiling that came down with the first of the water.
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec2 middle;		// The axis of the pail on the floor.
uniform float drip = 1.;	// Seconds since a drop fell in.

const float BRIM = .150;	// Radius at the surface, taper and depth, metres.
const float TAPER = .110;
const float DEPTH_OF_IT = .255;
const vec3 TEA = vec3(1.9,3.1,6.4);	// Lost to each metre of it.

float ring(float r, float age) {
	float at = r-.34*age;
	return sin(at*420.)*exp(-at*at*1900.);
}

void fragment() {
	vec2 q = room_position.xz-middle;
	float r = length(q);
	vec2 out_ = q/max(r,.002);
	// One wave out from the drop, the same one back from the side.
	float swell = exp(-5.2*drip)*step(drip,.9);
	float slope = swell*(.30*ring(r,drip)/(1.+18.*r)-.12*ring(2.*BRIM-r,drip));
	slope += .20*smoothstep(BRIM-.005,BRIM,r);	// It climbs the metal.
	vec3 n = normalize(vec3(-out_.x*slope,1.,-out_.y*slope));
	vec3 v = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 d = refract(-v,n,.752);
	float down = max(-d.y,.2);
	float floor_ = DEPTH_OF_IT/down;
	float k = TAPER*down;
	float a = dot(d.xz,d.xz)-k*k, b = dot(q,d.xz)+BRIM*k, c = r*r-BRIM*BRIM;
	float side = -c/max(b+sqrt(max(b*b-a*c,0.)),1e-4);
	float way = clamp(min(side,floor_),0.,.5);
	vec2 hit = q+d.xz*way;
	float deep = way*down/DEPTH_OF_IT;
	vec3 seen;
	if (floor_<side) {
		vec4 silt = texture(grit,hit*5.1);
		float crumb = smoothstep(.74,.80,texture(grit,hit*2.3+.37).w);
		seen = mix(vec3(.085,.066,.044),vec3(.030,.022,.014),silt.z);
		seen = mix(seen,vec3(.34,.32,.27),crumb);
		seen *= mix(1.,.45,smoothstep(.090,.121,length(hit)));
	} else {
		float round_ = atan(hit.y,hit.x);
		vec4 zinc = texture(grit,vec2(round_*1.1,deep*.9));
		seen = mix(vec3(.17,.175,.17),vec3(.10,.085,.062),clamp(.25+.9*zinc.z*deep,0.,1.));
		seen = mix(seen,vec3(.060,.030,.014),smoothstep(.84,.97,deep)*(.4+.6*zinc.x));
	}
	seen *= exp(-TEA*(way+deep*DEPTH_OF_IT))*mix(.95,.40,deep);
	// Dust and flakes of paint float, most of them where the water meets the pail.
	vec4 film = texture(grit,q*9.1+.11);
	float scum = smoothstep(.80,.92,film.w+.10*smoothstep(.09,.149,r))*smoothstep(.35,.62,film.z+.22*smoothstep(.08,.149,r));
	scum = clamp(scum+.10*smoothstep(.1465,.1495,r),0.,1.)*(1.-.8*swell);
	seen = mix(seen,vec3(.150,.140,.115),.55*scum);
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ROOM_SURFACE(seen,mix(.06,.30,scum),0.,1.,vec3(0.))
}
