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
    vec4 g = texture(relief,UV,-.573);
    if(g.a<.51) discard;
    vec2 p = (UV-vec2(.5,.0))*vec2(11.53,1.946);
    float speed = TIME*.00185;
    float mist = texture(weather,p*vec2(.61,1.43)-vec2(speed,.0)).r;
    float run = texture(weather,p*vec2(1.482,3.86)-vec2(speed*.716,.0)).r;
    float clouds = .3*mist+.7*run;
    float snow = g.g*(1.-smoothstep(.389,.612,UV.y));
    vec3 stone = vec3(.031,.058,.081)+vec3(.083,.113,.144)*g.r;
    vec3 ice = vec3(.249,.386,.497);
    vec3 base = mix(stone,ice,smoothstep(.032,.467,snow));
    float haze = smoothstep(.37,.73,UV.y+.19*clouds);
    float veil = .073+.266*clouds*clouds+.286*haze+.078*g.b;
    vec3 fog = vec3(.224,.271,.311);
    // A side-light picks out wet stone and the snow-filled gullies
    // at different angles as the strike moves along the range.
    float rock = (.41+.68*g.r)*(.63+.37*clouds);
    vec3 scatter = vec3(.061,.091,.132)*rock;
    vec3 burst = base*(.81+.86*g.r)+scatter;
    vec3 night = vec3(.831,.79,.778);
    ALBEDO = mix(base,fog,veil)*night+burst*glow*flash;
    if(COLOR.r<.5){
        vec3 shelf = vec3(.103,.162,.224)+base*.354;
        shelf = mix(shelf,vec3(.241,.318,.384),clouds*.438);
        ALBEDO = shelf*night+glow*flash*(vec3(.164,.233,.307)+burst*.447);
    }
}
