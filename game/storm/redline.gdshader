shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// Filament, weatherproof ruby lens, then glow in the damp air.
uniform float strength = 1.;
void fragment() {
    vec2 p = UV * 2.-1.;
    float r = clamp(length(p),.0,1.);
    float lens = 1. - smoothstep(.043,.166,r);
    float bulb = 1. - smoothstep(.0,.086,r);
    float halo = pow(1.-r,2.36)*.44;
    float flare = pow(max(.0,1.-abs(p.y)),17.)*(1.-r)*.21;
    vec3 tint = vec3(1.,.031,.093);
    ALBEDO = (lens + .57*bulb + halo + flare)*tint+vec3(.0,.82,.97)*bulb;
    ALPHA = clamp(COLOR.r*strength,.0,1.);
}
