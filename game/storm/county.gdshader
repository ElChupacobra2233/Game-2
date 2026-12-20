shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Across the flooded apron, wet enamel picks up a cold stripe of sky at
// grazing angles, the sodium lamp to the west, and stray red from the trunk.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 lamp;
uniform int part;
uniform float beam = .0;
uniform float electricity = 1.;
uniform float flash = 0.;
varying vec3 world;
varying vec3 local;
void vertex(){
    local = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
    vec3 ray = reflect(-eye,normal);
    vec3 source = normalize(lamp-world);
    vec3 paint = max(vec3(.0),COLOR.rgb);
    if(OUTPUT_IS_SRGB) paint = pow(paint,vec3(.4545));
    float rim = pow(1.-clamp(abs(dot(eye,normal)),.0,1.),3.);
    float sky = smoothstep(.04,.88,ray.y);
    float cloud = texture(weather,world.xz*vec2(.77,.44)+world.y*.41).r;
    float hazard = electricity*pow(max(.0,dot(ray,source)),26.);
    float shadow = .38+.62*smoothstep(-.13,.61,world.y);
    vec3 light = vec3(.183,.201,.224)+vec3(.072,.084,.119)*max(normal.y,.0);
    light += vec3(.116,.064,.023)*max(.0,dot(normal,source))*electricity;
    vec3 gloss = vec3(.202,.307,.406)*(.034+sky*(.37+rim*.86))*(.78+cloud*.44);
    // The crowns of the roof and wheel arches return the low strip
    // of cloud even at angles too shallow to reflect the upper sky.
    float edge = rim*max(.0,normal.y)*(.57+.92*cloud);
    gloss += vec3(.126,.17,.228)*edge;
    gloss += vec3(.867,.381,.121)*hazard*.47;
    vec3 finish = paint*light;
    if(part==0) finish *= .793;
    if(part==5) finish *= .81;
    if(part==1){
        gloss *= .774;
        finish *= .38;
    }
    if(part==2||part==4) gloss *= 1.79;
    if(part==3){
        gloss *= .119;
        finish *= .727;
    }
    if(part==6) finish *= 1.45;
    float red = smoothstep(.21,.65,paint.r-paint.g*.72);
    if(part==7){
        gloss *= .134;
        float lens = 1.-smoothstep(.0,.181,distance(vec2(abs(local.x),local.y),vec2(.82,.71)));
        float grate = .756+.244*sin(local.y*160.);
        finish += (vec3(.737,.003,.001)+vec3(.34,.053,.025)*lens)*grate*red*(.246+.754*COLOR.r);
    }
    if(part==9) finish += vec3(1.,.988,.933)*(1.67+.23*sin(local.x*184.))*beam;
    if(part==8) {
        // Amber side marker and a cold return on its wet chrome bezel.
        finish += vec3(.835,.172,.015)+vec3(.63,.931,1.03)*beam;
    }
    float taillight = smoothstep(1.12,2.62,-local.z)*max(.0,normal.y+.17);
    // A thin run of brake light on the lip of the wet bumper.
    gloss += vec3(.224,.013,.005)*taillight;
    vec3 haze = vec3(.028,.034,.04)*(.82+.35*cloud);
    ALBEDO = (finish+gloss)*shadow+haze + vec3(.31,.43,.54)*(paint+.17)*flash;
}
