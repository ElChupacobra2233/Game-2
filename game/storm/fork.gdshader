shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float strength = .0;
varying float emergence;
void vertex() {
    emergence = 1.-smoothstep(18.86,26.,VERTEX.y);
}
void fragment(){
    float radius = min(1.,abs(2.*UV.x-1.));
    float core = 1.-smoothstep(.015,.116,radius);
    float glow = pow(1.-radius,2.);
    ALBEDO = vec3(.74,.833,.933) + vec3(.39,.33,.24)*core;
    ALPHA = (core*.98+glow*.36)*strength*COLOR.r*emergence;
}
