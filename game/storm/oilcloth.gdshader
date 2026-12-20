shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = .0;
uniform float electricity = 1.;
varying vec3 fiber;
varying float height;
void vertex() {
    fiber = VERTEX;
    height = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment() {
    vec2 p = vec2(fiber.x+.42*fiber.z,fiber.y-.29*fiber.z+.08*fiber.x);
    vec3 grain = texture(weather,p*4.44).rgb;
    vec3 wet = texture(weather,p*vec2(1.057,2.7)).rgb;
    float crease = texture(weather,p*vec2(1.82,6.741)).g;
    vec3 n = (INV_VIEW_MATRIX*vec4(NORMAL,.0)).xyz;
    float shoulder = smoothstep(.03,.82,n.y);
    float rubber = 1.-smoothstep(.0,.35,height);
    float shine = max(.0,.58*wet.g+.53*grain.b-.33);
    float fleck = .797+wet.r*.197+grain.r*.217;
    float tape = smoothstep(.65,.77,COLOR.g)*smoothstep(.52,.65,COLOR.b);
    vec3 coat = COLOR.rgb * fleck * (.79+.41*crease) * (1.-.31*rubber);
    vec3 sky = vec3(.093,.189,.218);
    float rim = pow(max(.0,1.-abs(dot(NORMAL,VIEW))),2.);
    float back = (rim*.37+shoulder*.47)*(.65+.45*shine);
    ALBEDO = coat;
    EMISSION = sky*back*(.77+.61*flash) + coat*(.044+.107*electricity+.29*flash);
    EMISSION += vec3(.61,.669,.52)*tape*(.19+.12*electricity+.546*flash);
    ROUGHNESS = .631-.219*shine-.091*rubber;
    METALLIC = .048;
    SPECULAR = .266+.193*shine;
}
