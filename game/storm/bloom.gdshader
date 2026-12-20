shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;
uniform vec3 tint : source_color;
uniform float strength = 1.;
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
}
