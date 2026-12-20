shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;

// Scattering under a high pressure sodium or mercury vapour fixture.
uniform vec3 tint : source_color;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform bool sodium = false;
uniform float strength = 1.;
void vertex(){
    vec3 look = normalize(INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz);
    vec3 right = normalize(cross(vec3(0.,1.,0.), look));
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right,0.),vec4(0.,1.,0.,0.),vec4(cross(right,vec3(0.,1.,0.)),0.),MODEL_MATRIX[3]);
}
void fragment(){
    vec2 pos = UV - vec2(.5,0.);
    float fog = texture(weather, UV*.69 + vec2(-TIME*.061, -TIME*.021)).r;
    float gust = texture(weather, UV*vec2(1.52,.61) + vec2(-TIME*.043,-TIME*.18)).g;
    float cone = smoothstep(-.09, .33, pos.y*.49 - abs(pos.x));
    float spread = smoothstep(.0,.135,pos.y) * pow(1.-pos.y, 1.31);
    float beam = smoothstep(.19, 1., 1.-length(pos * vec2(2.0,.83)));
    ALBEDO = tint;
    ALPHA = strength * (cone * spread * .44 + beam * .102) * (fog * .78 + gust * .22);
    if(sodium){
        float hot = exp(-abs(pos.x)*7.5) * exp(-pos.y*1.27);
        float beam_edge = 1.-smoothstep(.016+.07*pos.y,.162+.34*pos.y,abs(pos.x));
        float beam_drop = 1.-smoothstep(.0,1.,pos.y);
        beam_drop *= smoothstep(-.016,.087,pos.y);
        float flare = pow(max(.0,1.-length(vec2(pos.x*8.,pos.y*3.))),1.8);
        ALBEDO = vec3(1.,.373,.124);
        ALPHA = strength*(hot*.083+beam_edge*beam_drop*.251+flare*.149)*(.44+fog*.57+gust*.47);
    }
}
