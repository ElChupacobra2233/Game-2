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
    float depth = clamp((length(world.xz) - 52.) * .014, 0., 1.);
    float rock = texture(weather, vec2((world.x - world.z) * .017, height * .013)).r;
    float cloud = texture(weather, vec2(world.x * .009 + world.z * .011 - TIME*.004, height * .072)).r;
    vec3 dark = vec3(.051, .088, .106);
    vec3 fog = vec3(.189, .253, .279);
    float mist = .10 + depth * .39 + rock * .16 + cloud * .34 + (1. - smoothstep(.0,14.,height))*.24;
    ALBEDO = mix(dark, fog, mist) * (1. + 1.65 * flash);
}
