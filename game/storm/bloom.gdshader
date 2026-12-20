shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;
uniform vec3 tint : source_color;
uniform float strength = 1.;
uniform int lens_type = 0;
void vertex() {
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
    vec2 v = UV-.5;
    float d = length(v)*2.;
    float l = max(.0,1.-d);
    float ray = pow(max(.0,1. - abs(v.y) * 12.), 4.) * l;
    ALBEDO = tint;
    ALPHA = strength * (pow(l, 3.5) * .59 + pow(l, 13.) * .39 + ray * .13);
    if (lens_type==1) {
        // Wet, fluted lenses scatter most of their light horizontally.
        float lens = 1.-smoothstep(.253,1.,length(v*vec2(4.14,7.91)));
        ALPHA = strength*(pow(l,2.31)*.413+.697*lens+.174*ray);
    } else if (lens_type==2) {
        // The hot strip of the sodium tube shows beneath the shade.
        float core = 1.-smoothstep(.056,.17,length(v*vec2(1.,2.74)));
        ALBEDO = mix(tint,vec3(1.,.749,.396),core);
        ALPHA = max(ALPHA,core*strength);
    }
}
