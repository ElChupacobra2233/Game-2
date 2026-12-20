shader_type spatial;
render_mode cull_disabled, fog_disabled;
// Wheel spokes and hubcaps rotate around the axles in the shared body draw.
// Unit distance is taken directly from the scene transform for a clean seek.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = .0;
uniform vec2 rotor;
varying vec3 local;
varying vec3 world;
void vertex() {
    if(COLOR.a>.3 && COLOR.a<.6){
        float phase = -MODEL_MATRIX[3].x/(.342*length(MODEL_MATRIX[0].xyz));
        vec2 axle = vec2(VERTEX.x<.0 ? -1.478 : 1.423, .342);
        mat2 spin = mat2(vec2(cos(phase),sin(phase)),vec2(-sin(phase),cos(phase)));
        VERTEX.xy = spin*(VERTEX.xy-axle)+axle;
        NORMAL.xy = spin*NORMAL.xy;
    }
    local = VERTEX;
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n = (INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
    vec3 ray = reflect(normalize(world-CAMERA_POSITION_WORLD),n);
    vec2 uv = local.xy + local.z*.37;
    vec3 damp = texture(weather,uv*.38).rgb;
    float glint = pow(clamp(1.-abs(dot(NORMAL,VIEW)),.0,1.),2.4);
    float sky = max(.0,n.y);
    vec3 paint = COLOR.rgb*(.84+.16*damp.r);
    vec3 beacon = (vec3(.51,.041,.025)*rotor.x + vec3(.037,.096,.58)*rotor.y);
    float roof = smoothstep(.83,1.42,local.y)*max(.0,1.-abs(local.x+.29));
    vec3 slick = vec3(.11,.177,.261)*(.24+.76*damp.g)*(.39*sky+.62*glint);
    if(COLOR.a<.3){
        vec2 pine_uv = vec2(ray.x+.019*world.x,.061*ray.y)*vec2(1.34,1.);
        float ridge = texture(weather,pine_uv).g;
        slick += vec3(.074,.134,.165)*(.27+ridge*1.1);
        slick += beacon*roof*.12;
    }
    ALBEDO = paint*.63;
    EMISSION = paint*(.128+.57*flash)+slick*(1.+flash)+beacon*roof*sky*.63;
    EMISSION += vec3(.036,.051,.073)*(.79+.26*damp.r);
    ROUGHNESS = .21+.14*damp.g;
    METALLIC = .17;
}
