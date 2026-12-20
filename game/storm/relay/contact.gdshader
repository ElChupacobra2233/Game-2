shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
    vec2 p = abs(UV*2.-1.);
    vec2 feather = smoothstep(vec2(.75,.432),vec2(1.,1.),p);
    ALBEDO = vec3(.009,.014,.017);
    ALPHA = (1.-feather.x)*(1.-feather.y)*.91;
}
