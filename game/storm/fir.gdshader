shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D tree : filter_linear_mipmap;
uniform float rain = .7;
uniform float flash = 0.;
varying vec3 world;
void vertex(){
    world = VERTEX;
    float sway = sin(TIME * 1.8 + world.z * .33 + world.x * .12) + sin(TIME * 3.1 + world.z * .73) * .36;
    VERTEX.x += (sway + 1.) * rain * .15 * pow(max(0., 1. - UV.y), 1.87);
}
void fragment(){
    vec4 twig = texture(tree, UV);
    if (twig.a < .413) discard;
    float haze = smoothstep(14., 77., length(world.xz));
    float height = .58 + .42 * clamp(world.y * .27, 0., 1.);
    vec3 pine = vec3(.012, .037, .040) * (.63 + twig.r);
    vec3 mist = vec3(.10, .181, .218) * (.84 + height * .16);
    ALBEDO = mix(pine, mist, haze) + vec3(.23, .35, .38) * flash * (haze + .08) * (.53 + .32 * twig.r);
}
