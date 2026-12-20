shader_type spatial;
render_mode cull_disabled, fog_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = .0;
uniform float electricity = 1.;
uniform float reflector_gain = .0;
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 p = vec2(world.x + world.z*.77 + world.y*.31,world.y - world.z * .87 + world.x*.21);
    vec3 n = texture(weather,p * .48).rgb;
    vec3 grain = texture(weather,p * 3.15).rgb;
    float streaks = texture(weather,p.yx * vec2(.16,.73)).g;
    float mud = (1.-smoothstep(-.21,.64,world.y)) * (.43 + .37*n.r);
    float age = (.71 + .21*n.r + .19*grain.r) * (.82+.24*streaks);
    vec3 color = mix(COLOR.rgb,vec3(.11,.093,.061),mud) * age;
    vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz;
    float facing = smoothstep(.55,.89,normal.y);
    vec3 view = normalize(CAMERA_POSITION_WORLD-world);
    float wet = .15 + .30 * n.r + facing * .39;
    float rim = pow(1.-abs(dot(normal,view)), 2.);
    vec3 slick = vec3(.098,.172,.221) * (.49 + .39*flash);
    ALBEDO = color;
    EMISSION = slick * (rim * .47 + .34*facing) * wet;
    // The county markings and bands return more light to their source.
    EMISSION += COLOR.rgb*reflector_gain*(.18+.42*electricity+.68*flash);
    EMISSION += COLOR.rgb*(1.-COLOR.a)*(.075+.217*electricity+.123*flash);
    // The dark shoulder between the last parking bay and the trees.
    if(world.z< -26.){
        float hazy = smoothstep(27.,53.,-world.z);
        vec3 veil = vec3(.054,.084,.112)*(.71+n.r*.42);
        float lit = exp(-abs(world.x+.105*(-world.z))*.4);
        vec3 gold = vec3(.29,.127,.043)*lit;
        EMISSION = mix(EMISSION,veil+gold*(.66+n.g*.54)*electricity,hazy);
        ALBEDO *= 1.-.64*hazy;
        if(world.z> -66. && world.y>.061){
            // Galvanized crash rails and drain posts return thin wet edges.
            float rim_light = (.37+.38*facing+.25*grain.g)*hazy;
            vec3 glint = vec3(.147,.173,.199)+vec3(.321,.137,.058)*lit*electricity;
            EMISSION += glint*COLOR.rgb*rim_light*(.56+flash*.47);
        }
        if(world.z< -67. && world.y<.52){
            // Rain draining off the raised shoulder catches the same lamp
            // as the water below. The moving fringe breaks up the seam.
            vec2 runoff = vec2(world.x,world.y+world.z*.217);
            vec3 lines = textureLod(weather,runoff*vec2(.143,.328)+vec2(.0,TIME*.037),.85).rgb;
            vec3 beads = textureLod(weather,runoff*vec2(.382,.631)-vec2(.021,TIME*.041),.53).rgb;
            float gleam = smoothstep(.314,.943,lines.g+beads.g*.57-.284);
            float flare = pow(smoothstep(.0,.935,1.-abs(view.x-.102+(lines.r-.5)*.026)*21.),2.);
            vec3 road = vec3(.061,.093,.133)+vec3(.118,.157,.184)*gleam*.94;
            road += vec3(.927,.413,.147)*flare*(.093+gleam*gleam*1.52)*electricity;
            EMISSION = mix(EMISSION,road*(1.+flash*.49),.84);
        }
    }
    ROUGHNESS = clamp(.66 - wet*.5, .16, .76);
    METALLIC = .18;
}
