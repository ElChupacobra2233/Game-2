shader_type spatial;
render_mode cull_disabled;
// Glazed holland: linen filled with oil and clay until it holds the sun off.
// Rolled up and down for thirty-six years it has lost some of that along every
// crease, and in a flash the cracks show before the cloth does. The sheet comes
// from tools/station/room_finishes.py and hangs by its hem.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_lay.gdshaderinc"
uniform vec2 sheet = vec2(1.12,.42);
global uniform vec4 storm_state;

const vec3 CLOTH = vec3(.225,.190,.118);
const vec3 WATER = vec3(.60,.43,.26);
// The windows behind it as they come through the cloth, in the units of the
// room, and what the lamp far out in the lot adds to them.
const float LETS = .006;
const vec3 SODIUM = vec3(.0062,.0031,.0008);

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,0.,1.));
	vec3 v = normalize(CAMERA_POSITION_WORLD-room_position);
	vec2 at = vec2(UV.x,min(UV.y,sheet.y-.002))/sheet;
	vec4 cloth = texture(surface,at);
	vec2 step_ = max(vec2(.0013),fwidth(UV))/sheet;
	vec2 slope = vec2(texture(surface,at+vec2(step_.x,0.)).a-texture(surface,at-vec2(step_.x,0.)).a,
			texture(surface,at-vec2(0.,step_.y)).a-texture(surface,at+vec2(0.,step_.y)).a)*.004/(2.*step_*sheet);
	vec4 fine = shell_grit(UV,dFdx(UV),dFdy(UV));
	float hem = UV2.x;
	vec3 colour = CLOTH*(.50+cloth.r+.10*fine.z);
	colour = mix(colour,colour*WATER,cloth.g);
	// Fingers have pulled at the middle of the hem. Dust lies on its seam and
	// the edges are grey from the frame.
	float pulled = (UV.x-.50)/.12, sewn = (hem-1.)/.13;
	colour *= 1.-.40*smoothstep(.7,1.6,hem)*exp(-pulled*pulled)*(.6+.8*cloth.r);
	colour *= 1.-.34*exp(-sewn*sewn);
	colour *= 1.-.30*exp(-UV2.y/.006);
	// Twice as thick where it goes round the slat.
	float thick = mix(1.,.22,smoothstep(.93,1.08,hem));
	vec3 through = (ROOM_SKY*room_power.z*LETS*mix(.62,1.15,UV.y/sheet.y)+SODIUM*storm_state.y*smoothstep(-2.3,-1.,room_position.x))
			*(colour/CLOTH)*(.75+5.*cloth.b)*thick*clamp(abs(g.z),.3,1.);
	g = dot(g,v)<0. ? -g : g;
	vec3 n = normalize(g-vec3(slope.x,slope.y,0.)*sign(g.z+.0001));
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(n+vec3(fine.xy*.06,0.)),0.)).xyz);
	ROOM_SURFACE(colour,.66+.12*cloth.g,0.,1.,through)
}
