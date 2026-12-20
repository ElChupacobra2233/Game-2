shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// Filament, weatherproof ruby lens, then glow in the damp air.
uniform float strength = 1.;
void fragment() {
    vec2 p = UV * 2.-1.;
    float r = clamp(length(p),.0,1.);
    float lens = 1. - smoothstep(.092,.208,r);
    float bulb = 1. - smoothstep(.0,.086,r);
    float halo = pow(1.-r,3.06)*.78;
    float flare = pow(max(.0,1.-abs(p.y)),17.)*(1.-r)*.21;
    vec3 tint = mix(vec3(.85,.091,.166),vec3(1.,.023,.063),lens);
    ALBEDO = tint+vec3(.0,.31,.345)*bulb;
    ALPHA = min(1.,lens*.95+halo*.72+flare)*clamp(COLOR.r*sqrt(max(.0,strength)),.0,1.);
}
