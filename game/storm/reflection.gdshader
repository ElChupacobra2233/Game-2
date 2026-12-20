shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Underwater proxies contribute only silhouettes to the flood's rough reflections.
// Their vertical transforms track the flood height; remove the dry part of a sill
// or tyre when the corresponding part of the original is already under water.
uniform float waterline = -.42;
varying float world_y;
void vertex(){
    world_y = (MODEL_MATRIX * vec4(VERTEX,1.)).y;
}
void fragment(){
    if (world_y > waterline || world_y < waterline - 4.48) discard;
    ALBEDO = COLOR.rgb * .095 + vec3(.018,.023,.028);
}
