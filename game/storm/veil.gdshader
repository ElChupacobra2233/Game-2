shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled;
// Low contrast even in the middle of the sweep. Mist erases the hem and
// the outer fold irregularly. No edge halo, facial detail or sudden movement.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float presence = 0.;
varying vec3 local;
void vertex(){
    local = VERTEX;
}
void fragment(){
    float wake = texture(weather,local.xy*.74+vec2(.04,-.03)*TIME).r;
    float cloth = .63+.37*max(.0,dot(NORMAL,normalize(vec3(.52,.86,.13))));
    float upper = smoothstep(.43,1.32,local.y+.25*(wake-.5));
    ALBEDO = vec3(.034,.054,.063)*cloth+vec3(.033,.053,.071)*wake;
    ALPHA = presence*upper*(.68+.29*wake);
}
