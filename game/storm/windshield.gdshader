shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D condensation : repeat_enable, filter_linear_mipmap;
uniform sampler2D traces : repeat_enable, filter_linear_mipmap;
uniform sampler2D forest : filter_linear_mipmap;
uniform float flash = .0;
uniform float electricity = 1.;
varying vec3 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL,.0)).xyz);
    float front = smoothstep(.3,.5,n.y);
    vec2 p = UV*vec2(.814+.81*front,.505);
    vec2 bead = texture(condensation,p).rg-.502;
    vec4 tail = texture(traces,p*1.21-vec2(.0,TIME*.126));
    vec2 wet = (tail.rg-.502)+bead;
    vec3 ray = reflect(-eye,normalize(n+vec3(wet,wet.y)*.24));
    float fresnel = pow(clamp(1.-dot(n,eye),.0,1.),2.);
    float stain = texture(weather,p.yx*vec2(.37,.69)).g;
    float glint = clamp(dot(wet,vec2(.62,.87))+tail.b*1.47,.0,1.);
    vec3 sodium = normalize(vec3(-4.2,3.75,-10.)-world);
    vec3 blue = normalize(vec3(10.6,4.2,-18.)-world);
    float amber = pow(max(.0,dot(ray,sodium)),16.);
    float cold = pow(max(.0,dot(ray,blue)),10.);
    vec3 sky = mix(vec3(.061,.115,.15),vec3(.153,.218,.263),smoothstep(-.13,.82,ray.y));
    vec2 branches = vec2(fract((ray.x+ray.z)*1.73),clamp(.914-ray.y*1.63,.0,1.));
    float tree = texture(forest,branches).a;
    vec3 reflection = sky*(.61+.61*stain)*(.67+.27*front-.39*tree);
    reflection += (vec3(.54,.317,.176)*amber+vec3(.17,.34,.394)*cold)*electricity;
    reflection += (.42*glint+.06*tail.a)*vec3(.578,.72,.82);
    // The top band stays blue. Seat backs, steering wheel and mirror remain
    // visible through the lower glass, even at a steep angle from the desk.
    float tint = 1.-smoothstep(.04,.18,UV.y);
    ALBEDO = reflection*(1.+flash*.88)*(.96-.38*tint);
    ALPHA = clamp(.378+fresnel*.44+tint*.25+glint*.53+tail.a*.17,.0,.933);
}
