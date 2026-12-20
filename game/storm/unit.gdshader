shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D condensation : repeat_enable, filter_linear_mipmap;
uniform sampler2D stencils : source_color, filter_linear_mipmap;
uniform float flash = 0.;
uniform float electricity = 1.;
uniform bool stencilled = false;
varying vec3 world;
varying vec3 local;

void vertex() {
    local = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
    vec3 ray = reflect(-eye,normal);
    float horizontal = smoothstep(.38,.94,abs(normal.y));
    vec2 p = mix(vec2(world.x+world.z, world.y),world.xz,horizontal);
    vec3 dirt = texture(weather,p * vec2(.683,.547)).rgb;
    vec2 beads = texture(condensation,p*.89).rg-.502;
    float stains = texture(weather,p.yx * vec2(.39,.79)).g;
    float wetness = smoothstep(-.39,.59,world.y);
    float shadow = (.69+.31*wetness)*(.871+dirt.r*.197);
    vec3 coat = COLOR.rgb;
    if (OUTPUT_IS_SRGB) coat = pow(max(coat,vec3(.0)),vec3(.4545));
    if (stencilled) coat = texture(stencils,UV).rgb;
    vec3 beam = normalize(vec3(-4.2,3.75,-10.)-world);
    vec3 back = normalize(vec3(10.6,4.2,-18.)-world);
    vec3 blue = vec3(.13,.26,.35);
    vec3 amber = vec3(.38,.27,.142);
    float fresnel = pow(clamp(1.-abs(dot(eye,normal)),.0,1.),2.4);
    vec3 reflected = smoothstep(.01,.80,ray.y) * vec3(.105,.156,.17);
    reflected += electricity * (amber * pow(max(dot(ray,beam),0.),18.) + blue * pow(max(dot(ray,back),0.),12.));
    vec3 ambient = (amber*max(.0,dot(normal,beam)) + blue*max(.0,dot(normal,back))) * electricity;
    coat *= .877 + mix(stains*.135,dirt.r*.089,horizontal);
    float shine = max(.0,dot(beads,vec2(-.78,.92)));
    reflected *= .22 + .84*fresnel;
    float lamp = min(1.,.26+max(.0,normal.y)*.77);
    reflected += vec3(.178,.234,.285)*lamp*shine;
    float sky = max(.0,normal.y);
    vec3 bounce = vec3(.021,.038,.049)*(.75+.57*sky);
    // Pressed glass fluting catches the yard light on the sealed beams.
    if (local.z>2.44 && abs(local.x)>.55 && local.y>.833) {
        float flutes = pow(abs(sin(local.x*257.)),3.);
        float ridge = pow(abs(cos(local.y*63.)),4.);
        reflected += vec3(.128,.156,.158) * (.36*ridge+flutes*.54+shine)*(.48+.52*electricity);
        coat *= .57+.31*flutes+.12*ridge;
    }
    ALBEDO = coat*shadow;
    EMISSION = (ambient*coat*.56 + bounce*coat + reflected*(1.+flash))*shadow;
    ROUGHNESS = .177 + .169*dirt.r;
    METALLIC = .27;
}
