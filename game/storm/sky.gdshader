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
    float n = texture(weather, p * .161 + vec2(.008 * TIME, .05)).r;
    float m = texture(weather, p * .046 + vec2(.001 * TIME, .42)).r;
    float cloud = (n + m) * .5;
    float halo = smoothstep(.96, 1., dot(ray, normalize(vec3(-.28, .26, -1.))));
    float haze = exp(-max(ray.y, .0) * 4.5);
    vec3 lo = vec3(.135, .222, .282);
    vec3 hi = vec3(.041, .070, .108);
    vec3 sky = mix(hi, lo, haze) * (.74 + cloud * .75);
    sky += vec3(.10, .205, .24) * cloud;
    sky += vec3(.51, .75, .82) * (halo*.55 + flash * (.49 + 1.8 * halo)) * cloud;
    ALBEDO = sky;
}
