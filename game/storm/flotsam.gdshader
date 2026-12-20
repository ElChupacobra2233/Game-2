shader_type spatial;
render_mode cull_disabled;
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = .0;
uniform float rain = .63;
varying vec3 fixed_point;

void vertex(){
    // The mesh origin follows the waterline. Each rigid item bobs as a whole.
    float phase = COLOR.a * TAU;
    float t = runoff_phase(TIME)*1.14;
    fixed_point = VERTEX;
    VERTEX.y += .012 * sin(phase+t*2.17) + .006 * sin(phase*2.+t*3.1);
    VERTEX.xz += vec2(.064,.082) * sin(phase+vec2(t*.68,t*.83)) * (.74+.26*rain);
}
void fragment(){
    vec2 uv = vec2(fixed_point.x + fixed_point.z*.618, fixed_point.y + fixed_point.z*.19);
    vec3 age = texture(weather,uv * vec2(2.28,1.63)).rgb;
    vec3 n = (INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
    float sky = max(.0,n.y);
    float gloss = pow(1.-abs(dot(NORMAL,VIEW)),3.);
    float patina = (.53+.48*age.g+.22*age.r) * (.73+.27*smoothstep(.0,.16,fixed_point.y));
    vec3 coat = COLOR.rgb*patina;
    EMISSION = (coat*.217 + vec3(.083,.147,.19) * (.29*sky+.35*gloss)) * (1.+flash*1.47);
    ALBEDO = coat;
    ROUGHNESS = .21 + age.r*.16;
}
