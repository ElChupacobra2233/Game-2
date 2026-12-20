shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.;
varying vec3 world;
void vertex(){
    world = VERTEX;
}
void fragment(){
    float grass = texture(weather,world.xz*.104).r;
    float n = texture(weather,world.xz*.025-vec2(TIME*.023,0.)).r;
    float wisp = .5 * grass + .5 * n;
    vec3 mud = vec3(.037,.062,.064);
    vec3 mist = vec3(.087,.135,.153) * (.89 + .24*wisp);
    float fog = smoothstep(17.5,27.5,length(world.xz))*.47 + (1. - smoothstep(-.4,1.5,world.y))*.31;
    ALBEDO = mix(mud, mist, clamp(fog + n*.43,.05,1.)) * (1.+flash*1.4);
}
