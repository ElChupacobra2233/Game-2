shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D condensation : repeat_enable, filter_linear_mipmap;
uniform sampler2D stencils : source_color, filter_linear_mipmap;
uniform float flash = 0.;
uniform float electricity = 1.;
uniform int finish = 0;
varying vec3 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
    vec3 ray = reflect(-eye,normal);
    vec2 p = vec2(world.x + world.z, world.y + world.z * .17);
    vec3 dirt = texture(weather,p * vec2(.65,.95)).rgb;
    float stains = texture(weather,p.yx * vec2(.38,.91)).g;
    float wetness = smoothstep(-.4,.57,world.y);
    float shadow = (.63 + wetness*.37) * (.73 + dirt.r*.38);
    vec3 coat = COLOR.rgb;
    if (OUTPUT_IS_SRGB) coat = pow(max(coat,vec3(.0)),vec3(.4545));
    if (finish == 2) coat = texture(stencils,UV).rgb;
    vec3 beam = normalize(vec3(-4.2,3.75,-10.)-world);
    vec3 back = normalize(vec3(10.6,4.2,-18.)-world);
    vec3 blue = vec3(.13,.26,.35);
    vec3 amber = vec3(.38,.27,.142);
    float fresnel = pow(1. - abs(dot(eye,normal)), 2.4);
    vec3 reflected = smoothstep(.01,.80,ray.y) * vec3(.105,.156,.17);
    reflected += electricity * (amber * pow(max(dot(ray,beam),0.),18.) + blue * pow(max(dot(ray,back),0.),12.));
    vec3 ambient = (amber*max(.0,dot(normal,beam)) + blue*max(.0,dot(normal,back))) * electricity;
    float brightness = .79 + stains*.22;
    coat *= brightness;
    if (finish == 1) {
        // Steamed-up safety glass with capillary runoff and a tinted sun strip.
        vec2 drops = texture(condensation, vec2(p.x,-world.y)).rg - .502;
        vec2 streams = texture(condensation,vec2(p.x,-world.y-TIME*.17)).ba - .502;
        float gloss = max(.0,drops.y + streams.y*.75) + abs(drops.x)*.31;
        coat = vec3(.028,.044,.051);
        reflected *= .48 + .23 * dirt.r + .29 * smoothstep(.0,.18,UV.y);
        reflected += vec3(.10,.157,.18) * (gloss + .093);
        reflected *= (.53 + .74*stains);
        ambient *= .031;
    } else {
        reflected *= .23 + .73*fresnel;
    }
    ALBEDO = coat * shadow * .99;
    EMISSION = (ambient * coat * .56 + vec3(.018,.031,.042) * coat + reflected*(1.+flash)) * shadow;
    ROUGHNESS = .20 + .23 * dirt.r;
    METALLIC = .23;
}
