shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Thin counterlight in the mist behind the coat, stable during reduced flashes.
uniform float strength = 1.;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
global uniform vec4 storm_state;
varying float over_water;
void vertex(){
    over_water = (MODEL_MATRIX*vec4(VERTEX,1.)).y-storm_state.w;
}
void fragment(){
    vec2 p = UV*2.-1.;
    float fog = texture(weather,UV*vec2(.27,.51)+vec2(.017*TIME,.12)).r;
    float envelope = 1.-smoothstep(.21,1.,length(p*vec2(1.14,.94)));
    ALBEDO = vec3(.36,.47,.526)*(.73+.53*fog);
    // It thins out towards the flood, or its sheet would cut a line in it.
    ALPHA = strength*envelope*(.41+.15*fog)*smoothstep(.02,.85,over_water);
}
