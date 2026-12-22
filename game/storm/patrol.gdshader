shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;
uniform vec3 rotor;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
void fragment() {
    vec2 v = 2.*UV-1.;
    float d = max(.0,1.-length(v));
    float ray = max(.0,1.-10.*abs(v.y));
    float energy = rotor.z;
    if(COLOR.a<.2) energy = rotor.x;
    else if(COLOR.a<.4) energy = rotor.y;
    float halo = .48*pow(d,3.2)+.68*pow(d,10.)+1.24*pow(d,24.)+.17*ray*ray*d;
    if(COLOR.a>.95){
        vec2 skew = vec2(.63*UV.x+.27*UV.y,UV.y);
        float spray = texture(weather,skew+vec2(MODEL_MATRIX[3].x*.31,.0)).g;
        float distance = (1.-UV.x);
        float crest = smoothstep(-.059,.097,UV.y-.63*UV.x);
        float trail = smoothstep(.0,.83,UV.x)*smoothstep(.0,.18,distance);
        halo = (.18+.26*spray)*crest*trail*smoothstep(.0,.61,UV.y);
    } else if(COLOR.a>.8){
        float spread = 1.-smoothstep(.03,.18+.77*UV.x,abs(v.y));
        halo = .223*spread*pow(max(.0,1.-UV.x),1.21);
    }
    ALBEDO = COLOR.rgb;
    ALPHA = min(1.,halo*energy);
}
