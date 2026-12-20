shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Light film of water on the clear outer leaf, with the edge of a
// fluorescent canopy reflected in the top. The number is on the fascia.
uniform sampler2D rain : repeat_enable, filter_linear_mipmap;
void fragment() {
    vec2 p = UV*vec2(.82,1.19);
    vec3 drops = texture(rain,p).rgb;
    float stream = texture(rain,p*vec2(2.27,.51)-vec2(.0,TIME*.061)).r;
    float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.);
    float glow = 1.-smoothstep(.0,.29,UV.y);
    float beads = max(.0,(drops.g-.53)*.57+(stream-.6)*.21);
    ALBEDO = vec3(.26,.53,.65)*(.58+glow*.41+beads);
    ALPHA = clamp(.029+.16*rim+.23*glow+beads,.0,.63);
}
