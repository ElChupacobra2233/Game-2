shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Thin counterlight in the mist behind the coat, stable during reduced flashes.
uniform float strength = 1.;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
void fragment(){
    vec2 p = UV*2.-1.;
    float fog = texture(weather,UV*vec2(.27,.51)+vec2(.017*TIME,.12)).r;
    float envelope = 1.-smoothstep(.21,1.,length(p*vec2(1.14,.94)));
    ALBEDO = vec3(.36,.47,.526)*(.73+.53*fog);
    ALPHA = strength*envelope*(.41+.15*fog);
}
