shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// The two cones share one draw. They disappear behind the flooded apron,
// with a brighter, narrow waist along the horizontal cut-off of each lens.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float light = 0.;
varying vec3 place;
void vertex(){
    place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    float cloud = texture(weather,place.xy*.123+vec2(.016,-.031)*TIME).r;
    float run = 1.-smoothstep(.0,.97,UV.x);
    float v = abs(UV.y-.5)*2.;
    float haze = 1.-smoothstep(.02,1.,v);
    float core = exp(-v*5.16)*(.368+exp(-14.*UV.x)*1.051)*(1.-smoothstep(.68,1.,v));
    ALBEDO = vec3(.692,.799,.884)*(.717+.61*cloud);
    ALPHA = light*run*(haze*haze*.463+core);
    if(COLOR.g>.5 && COLOR.r<.5){
        float spot = length(UV*2.-1.);
        float spill = 1.-smoothstep(.056,.97,spot);
        float filament = 1.-smoothstep(.0,.37,spot);
        ALBEDO = vec3(.81,.896,.948);
        ALPHA = light*(.391*spill*spill+.993*filament);
    } else if(COLOR.r<.5){
        vec2 p = UV*2.-1.;
        float fog = texture(weather,place.xy*.063+vec2(.084,-.006)*TIME).g;
        float radial = dot(p,p);
        ALPHA = light*(.59+fog*.63)*.54*exp(-4.97*radial)*(1.-smoothstep(.61,1.,radial));
    }
}
