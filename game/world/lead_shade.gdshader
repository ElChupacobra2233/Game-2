shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://world/loose_end.gdshaderinc"
// What a cord and its plug take away from the four lamps over the board. The
// lamps burn close to the board, so a cord that stands off it throws its shadow
// far down and wide. COLOR says which lamp a ribbon belongs to, which side of it
// a point is on, and how thick the thing is that stands in the way.
varying float side;
varying float dark;

const float FACE = .0060;		// Just above the cards.
const float HOLDER = .075;		// Half as long as a lamp.

vec3 burner(int k) {
	return vec3(-.680+.4535*float(k),.754,.348);
}

vec2 cast(vec3 p, vec3 lamp, out float k) {
	k = clamp((p.z-FACE)/max(lamp.z-p.z,.02),0.,4.);
	return p.xy+(p.xy-lamp.xy)*k;
}

// A lamp lying along x, on a board that faces z.
float falls(vec2 at, vec3 lamp) {
	vec3 way = lamp-vec3(at,FACE);
	float d = length(way);
	return way.z*length(way.yz)/(d*d*d*d);
}

void vertex() {
	int lamp = int(COLOR.r*3.+.5);
	side = COLOR.g*2.-1.;
	float thick = COLOR.b*.02;
	vec3 axis;
	bend(UV,TANGENT,VERTEX,axis);
	vec3 l = burner(lamp);
	float k, unused;
	vec2 at = cast(VERTEX,l,k), next = cast(VERTEX+axis*.004,l,unused);
	vec2 along = next-at;
	along = length(along)>1e-5 ? normalize(along) : vec2(0.,-1.);
	vec2 off = vec2(-along.y,along.x);
	float solid = thick*(1.+k);
	float soft = k*(abs(off.x)*HOLDER+abs(off.y)*.0145)+.0015;
	float width = sqrt(solid*solid+soft*soft)*1.35;
	float all = 0.;
	for (int i = 0; i<4; i++) all += falls(at,burner(i));
	dark = min(1.,.94*solid/width*1.35)*falls(at,l)/all*(1.-smoothstep(1.6,3.4,k));
	VERTEX = vec3(at+off*side*width,FACE);
}

void fragment() {
	float shape = 1.-side*side;
	// What is taken from the light, turned into what is taken from the picture.
	ALBEDO = vec3(0.);
	ALPHA = 1.-pow(1.-clamp(.86*dark*shape*shape,0.,.95),.4545);
}
