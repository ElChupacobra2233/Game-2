shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = 0.;
varying vec3 world;
varying float glow;
void vertex(){
    world = VERTEX;
    glow = .23+.77*smoothstep(-.63,.84,dot(normalize(VERTEX.xz),lightning_dir.xz));
}
void fragment(){
    float height = world.y;
    float depth = clamp((length(world.xz) - 52.) * .014, 0., 1.);
    float rock = texture(weather, vec2((world.x - world.z) * .017, height * .013)).r;
    float cloud = texture(weather, vec2(world.x * .009 + world.z * .011 - TIME*.004, height * .072)).r;
    vec3 dark = vec3(.051, .088, .106);
    vec3 fog = vec3(.189, .253, .279);
    float mist = .10 + depth * .39 + rock * .16 + cloud * .34 + (1. - smoothstep(.0,14.,height))*.24;
    // Narrow gullies catch the oblique discharge before the cloud bank closes.
    vec2 face = vec2((world.x-world.z)*.044+height*.014, height*.026);
    float gully = texture(weather,face+vec2(.126*rock,.0)).r;
    float slope = (.75+rock*.52) * (.63+.76*gully);
    float haze = smoothstep(.6,1.09,mist);
    vec3 rockface = mix(dark,fog,mist)*mix(slope,1.,haze);
    ALBEDO = rockface*(1.+glow*flash*(1.267+.82*gully));
}
