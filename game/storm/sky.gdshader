shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.;
varying vec3 local;
void vertex() {
    local = VERTEX;
}
void fragment() {
    vec3 ray = normalize(local);
    vec2 p = ray.xz / (.23 + max(.0, ray.y));
    float n = texture(weather, p * .216 + vec2(.008 * TIME, .05)).r;
    float m = texture(weather, p * .076 + vec2(.001 * TIME, .42)).r;
    float cloud = (.7 * n + .51 * m) * .90;
    float halo = smoothstep(.87, 1., dot(ray, normalize(vec3(-.21, .205, -1.))));
    float haze = exp(-max(ray.y, .0) * 3.5);
    vec3 sky = mix(vec3(.035,.052,.081), vec3(.164,.226,.259), haze) * (.52 + cloud * .84);
    sky += vec3(.071,.113,.124) * cloud;
    sky += vec3(.57,.79,.88) * (halo*.27 + flash * (.55 + 1.36 * halo)) * cloud;
    ALBEDO = sky;
}
