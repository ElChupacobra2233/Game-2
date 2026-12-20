shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.;
varying vec3 world;
void vertex(){
    world = VERTEX;
}
void fragment(){
    float height = world.y;
    float depth = clamp((length(world.xz) - 50.) * .013, 0., 1.);
    float rock = texture(weather, vec2((world.x - world.z) * .013, height * .008)).r;
    float cloud = texture(weather, vec2(world.x * .009 + world.z * .011 + TIME*.005, height * .046)).r;
    vec3 dark = vec3(.040, .091, .116);
    vec3 fog = vec3(.174, .27, .351);
    float mist = .22 + depth * .48 + rock * .14 + cloud * .22;
    ALBEDO = mix(dark, fog, mist) * (1. + 1.7 * flash);
}
