shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_add;
// A steady white lens over a broad haze. A matched pair is a single mesh
// at each location, disabled entirely while no lamp test is in progress.
void fragment() {
    vec2 p = UV - .5;
    float d = length(p);
    float lens = 1.-smoothstep(.047,.092,d);
    float glow = pow(max(0.,1.-2.*d),3.);
    float ray = pow(max(0.,1.-abs(p.y)*14.),5.) * max(.0,1.-abs(p.x)*2.);
    ALBEDO = vec3(.89,.96,1.);
    ALPHA = lens+glow*.774+.212*ray;
}
