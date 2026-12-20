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
    vec3 bearing = normalize(lightning_dir+vec3(.0,.38,.0));
    float center = max(.0,dot(ray,bearing));
    float front = pow(center,6.);
    float near = pow(center,34.);
    sky += vec3(.57,.79,.88)*halo*.164*cloud;
    sky += vec3(.61,.775,.91)*flash*(.161+.566*front+.536*near)*cloud*(.484+.805*n);
    float horizon = exp(-abs(ray.y-.232+.091*(n-.5))*16.41);
    float curtain = texture(weather,ray.xy*vec2(1.23,4.73)-vec2(TIME*.003,.0)).r;
    sky += vec3(.088,.117,.146)*horizon*(.12+curtain);
    sky *= vec3(.953,.915,.969);
    ALBEDO = sky;
}
