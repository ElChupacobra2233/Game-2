shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// The frosted globe of the desk lamp. The live light sits inside it, so it
// stays out of the shadow map.
uniform float lamp_on : hint_range(0.,1.) = 0.;

void vertex() {
    if (IN_SHADOW_PASS) VERTEX = vec3(0.);
    room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
    // Dimmer and warmer towards its outline.
    float core = smoothstep(.0,.8,clamp(dot(normalize(NORMAL),VIEW),0.,1.));
    vec3 glow = lamp_on*mix(vec3(9.,4.6,1.7),vec3(34.,23.,12.),core);
    ROOM_SURFACE(vec3(.55,.52,.46),.31,0.,1.,glow)
}
