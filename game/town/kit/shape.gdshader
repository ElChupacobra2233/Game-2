shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Somebody between the player and a lamp that is stronger than hers: nothing but
// the wet air in front of him.
#include "res://town/night_air.gdshaderinc"

void vertex() { AIR_VERTEX }

void fragment() { ALBEDO = night_film(air_glare(CAMERA_POSITION_WORLD,air_point)*.6); }
