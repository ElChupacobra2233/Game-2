shader_type spatial;
render_mode cull_disabled;

// Wax skips in the valleys of worn survey stock. The brighter exposed
// fibres and the specular core run with the pressure of the stroke.
float grit(vec2 v) {
    vec3 p = fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}

void fragment() {
    float grain=grit(floor(UV*vec2(423.,7.)));
    float tooth=grit(floor(UV*vec2(161.,25.)));
    float edge=abs(UV.y*2.-1.);
    if(edge>.68+grain*.44 || grain<.028) discard;
    ALBEDO=vec3(.68,.086,.069)*(.69+.57*tooth)+vec3(.088,.062,.03)*smoothstep(.88,.99,grain);
    SPECULAR=.39;
    ROUGHNESS=.31+grain*.24;
}
