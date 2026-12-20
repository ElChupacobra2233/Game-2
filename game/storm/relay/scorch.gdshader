shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Smoke stains spread above the burned lintel and thin into windblown ash.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform bool smoke = false;
void fragment(){
    float t = smoke ? TIME*.089 : .0;
    float h = 1.-UV.y;
    vec2 p = vec2(UV.x-.5,UV.y);
    p.x -= h*h*.27;
    float body = texture(weather,p*.53+vec2(.0,t*.84)).r;
    float dust = texture(weather,p*.99+vec2(.0,t)).r;
    float factor = (.53*body+.47*dust);
    float mask = smoothstep(.0,.26,h)*(1.-smoothstep(.36,1.,h));
    mask *= 1.-smoothstep(.07,.43,abs(p.x + .21*factor-.082));
    ALPHA = min(.97,mask*factor*(smoke ? .87 : 3.1));
    ALBEDO = (smoke ? vec3(.36,.416,.432) : vec3(.018,.019,.02)) * (.56+factor);
}
