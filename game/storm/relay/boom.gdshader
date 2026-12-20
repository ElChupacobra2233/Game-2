shader_type spatial;
render_mode cull_disabled;
// A vinyl log boom. The shore ends ride vertical guides. The pull on its
// centre follows the selected intake and the rise through the spill sills.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float gate = -100.;
uniform float surge = .0;
uniform float over = .0;
varying vec3 p;
void vertex() {
    float x = VERTEX.x;
    float line = 1.-smoothstep(.0,8.29,abs(x));
    float draw = 1.-smoothstep(.1,6.1,abs(x-gate));
    float edge = smoothstep(2.8,6.99,abs(x))*over;
    float bend = 1.-smoothstep(6.,8.29,abs(x));
    float t = TIME*1.26+.81*draw;
    float heave = sin(3.21*x+t*2.31)+.68*cos(x*1.28+t*3.77);
    VERTEX.z -= line*.57+bend*(.64*draw+.29*edge);
    VERTEX.z += bend*.059*sin(.91*x-t*1.24);
    VERTEX.y += (.027+.024*draw+.014*surge)*heave;
    p = VERTEX;
}
void fragment(){
    vec3 patina = texture(weather,p.xy*.46+vec2(.13,.0)).rgb;
    float wet = .52+.38*smoothstep(.016,.127,p.y);
    vec3 paint = COLOR.rgb * (wet+.22*patina.g);
    ALBEDO = paint;
    EMISSION = paint*.151;
    ROUGHNESS = .24;
    METALLIC = .12;
}
