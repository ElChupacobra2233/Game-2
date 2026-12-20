shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = 0.;
varying float glow;
void vertex(){
    glow = .23+.77*smoothstep(-.63,.84,dot(normalize(VERTEX.xz),lightning_dir.xz));
}
void fragment(){
    vec4 g = texture(relief,UV);
    if(g.a<.51) discard;
    vec2 p = (UV-vec2(.5,.0))*vec2(11.53,1.946);
    float speed = TIME*.00185;
    float mist = texture(weather,p*vec2(.61,1.43)-vec2(speed,.0)).r;
    float run = texture(weather,p*vec2(1.482,3.86)-vec2(speed*.716,.0)).r;
    float clouds = .3*mist+.7*run;
    float snow = g.g*(1.-smoothstep(.34,.68,UV.y));
    vec3 stone = vec3(.052,.084,.113)+vec3(.058,.087,.123)*g.r;
    vec3 ice = vec3(.403,.511,.639);
    vec3 base = mix(stone,ice,min(1.,snow*1.26));
    float haze = smoothstep(.37,.73,UV.y+.19*clouds);
    float veil = .057+.31*clouds*clouds+.31*haze+.083*g.b;
    vec3 fog = vec3(.224,.271,.311);
    ALBEDO = mix(base,fog,veil)*(1.+glow*flash*(1.43+.54*g.r));
}
