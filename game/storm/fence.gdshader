shader_type spatial;
render_mode cull_disabled;
// Thin chain-link with real openings. World-space pitch keeps the mesh continuous across bays.
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 p = vec2(world.x + world.y*.8,world.x - world.y*.8) * 10.;
    vec2 d = abs(fract(p)-.5);
    float wire = min(d.x,d.y);
    if(wire > .034) discard;
    float shine = smoothstep(.014,.025,wire);
    ALBEDO = vec3(.21,.245,.25) * (.78 + .61*shine);
    ROUGHNESS = .31;
    METALLIC = .42;
}
