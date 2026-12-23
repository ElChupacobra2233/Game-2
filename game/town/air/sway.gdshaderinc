// How the squalls of the storm take hold of what grows (storm/gust.gdshaderinc).
#include "res://storm/gust.gdshaderinc"

// p is where the root stands, up how far over it, give the metres a top moves.
vec3 sway(vec3 p, float up, float give, float rain) {
	float now = TIME-.46;
	float wind = squall(now,p.xz);
	float slow = sin(now*1.7+p.z*.33+p.x*.21)+sin(now*2.9+p.z*.73-p.x*.4)*.36;
	float push = (slow*.55+.55+wind*1.3)*rain*give*(.45+.55*wind)*up*up;
	return vec3(.8689*push,-.10*push*up,.4949*push);
}
