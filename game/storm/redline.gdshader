shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// Filament, weatherproof ruby lens, then glow in the damp air.
uniform float strength = 1.;
void fragment() {
    vec2 p = UV * 2.-1.;
    float r = clamp(length(p),.0,1.);
    float lens = 1. - smoothstep(.081,.192,r);
    float bulb = 1. - smoothstep(.0,.086,r);
    float halo = pow(1.-r,2.51)*1.06;
    float flare = pow(max(.0,1.-abs(p.y)),17.)*(1.-r)*.21;
    vec3 tint = vec3(.811,.004,.041);
    ALBEDO = (lens + .313*bulb + halo + flare)*tint+vec3(.0,.252,.397)*bulb;
    ALPHA = clamp(COLOR.r*sqrt(max(.0,strength)),.0,1.);
}
