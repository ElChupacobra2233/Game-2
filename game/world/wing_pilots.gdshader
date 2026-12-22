shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
// The coloured glass caps of the spillway console in one mesh. COLOR.r counts
// them, as tools/station/wing_console.py does. pilot holds the colour of each
// and how hard its lamp burns. With 0 the glass is cold.
uniform vec4 pilot[9];

void fragment() {
	vec4 lamp = pilot[clamp(int(COLOR.r*15.9375+.5),0,8)];
	float facing = clamp(dot(normalize(NORMAL),VIEW),0.,1.);
	vec3 tint = room_linear(lamp.rgb);
	// The coil sits behind the middle of the cap and burns through it there.
	float burn = lamp.a*lamp.a;
	vec3 glow = tint*burn*(.16+1.05*pow(facing,5.))+vec3(1.,.86,.62)*burn*.40*pow(facing,26.);
	ROOM_SURFACE(tint*.22,.13,0.,1.,glow)
}
