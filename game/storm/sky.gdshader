shader_type spatial;
render_mode unshaded, fog_disabled, cull_front;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
varying vec3 local;
void vertex(){
    local = VERTEX;
}
void fragment(){
    vec3 ray = normalize(local);
    vec2 p = ray.xz / (.23 + max(.0,ray.y));
    float n = texture(weather,p*.216+vec2(.008*TIME,.05)).r;
    float m = texture(weather,p*.076+vec2(.001*TIME,.42)).r;
    float cloud = (.7*n+.51*m)*.90;
    float halo = smoothstep(.87,1.,dot(ray,normalize(vec3(-.086,.241,-1.))));
    float haze = exp(-max(ray.y,.0)*3.5);
    vec3 sky = mix(vec3(.035,.052,.081),vec3(.164,.226,.259),haze) * (.52+cloud*.84);
    sky += vec3(.069,.116,.141)*cloud;
    float ridge = smoothstep(-.23,.234,ray.x)*smoothstep(.11,.278,ray.y);
    sky += vec3(.021,.034,.037)*ridge*(.36+cloud);
    sky += vec3(.021,.024,.014)*(.33+cloud);
    float west = (1.-smoothstep(-.58,-.32,ray.x))*smoothstep(.45,.76,-ray.z);
    sky += vec3(.027,.031,.029)*west*(.46+cloud);
    sky += vec3(.57,.79,.88)*halo*.117*cloud;
    if (flash>.0) {
        vec3 bearing = normalize(lightning_dir+vec3(.0,.38,.0));
        float center = max(.0,dot(ray,bearing));
        float front = pow(center,6.);
        float near = pow(center,34.);
        sky += vec3(.61,.775,.91)*flash*(.161+.566*front+.536*near)*cloud*(.484+.805*n);
    }
    float curtain = texture(weather,ray.xy*vec2(1.46,4.73)-vec2(TIME*.003,.0)).r;
    // Low scud cuts across the brighter bank behind the eastern spur.
    // Use both existing velocities so the edge changes as it moves.
    float east = smoothstep(-.08,.131,ray.x)*smoothstep(.57,.78,-ray.z);
    // Wet air rises over the saddle and falls away down the lee side.
    // The bright bank and its higher ragged edge move together.
    float fall = .047*(smoothstep(.048,.343,ray.x)-.42);
    float lip = ray.y-.262+.084*(n-.5)+.075*(curtain-.5)+.054*(m-.5)+east*fall;
    float ceiling = smoothstep(-.006,.022,lip)*(1.-smoothstep(.034,.101,lip));
    float rim = 1.-smoothstep(.0,.046,abs(lip+.013));
    float veil = ray.y-.236+.091*(n-.5)+east*(fall+.057*(curtain-.5));
    float horizon = exp(-abs(veil)*17.23);
    float lee = smoothstep(.0,.077,.003-lip);
    sky += vec3(.084,.115,.143)*horizon*(.17+curtain)*(1.-.18*east);
    sky *= 1.-east*(ceiling*(.135+.115*m)+.158*lee);
    sky += vec3(.045,.077,.092)*rim*east*(.27+1.1*curtain);
    sky += vec3(.031,.025,.015)*east*ceiling;
    // The lit underside of the low deck picks up the town. Above the
    // saddle the cloud falls into darkness, except during a real strike.
    vec3 night = mix(vec3(.852,.741,.747),vec3(.62,.571,.615),smoothstep(.17,.407,ray.y));
    sky *= mix(night,vec3(.986,.905,.935),smoothstep(.0,.66,flash));
    ALBEDO = sky;
}
