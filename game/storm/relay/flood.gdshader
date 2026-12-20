shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float rain = .75;
uniform vec3 lamp = vec3(.0,3.,.0);
uniform vec3 color : source_color = vec3(1.,.71,.27);
uniform bool reservoir = false;
uniform float bus_x = -100.;
uniform float spill_x = -100.;
varying vec3 here;
void vertex(){
    here = VERTEX;
    here.y = MODEL_MATRIX[3].y;
}
void fragment(){
    vec2 p = here.xz;
    float t = TIME*(.68+.32*rain);
    vec3 v = normalize((CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz)-vec3(p.x,.0,p.y));
    vec2 q = p-vec2(spill_x,-6.16);
    float jet = (1.-smoothstep(1.34,2.45,abs(q.x))) * (1.-smoothstep(-.05,4.83,q.y));
    vec2 pull = vec2(.17*jet*sin(q.x),jet);
    vec3 n = texture(weather,p*.116 + t*vec2(.055,.096)+pull*.083*sin(t*2.41)).rgb;
    vec3 w = texture(weather,p*.37 + t*vec2(-.11,.171)+pull*.11*cos(t*4.43)).rgb;
    float wave = (.67*n.g+.59*w.g-.64);
    float crowns = (texture(weather,p*.51).b-.50)*sin(8.*t);
    vec3 wave_normal = normalize(vec3(.066*wave+.061*crowns,1.,.177*wave+.041*crowns));
    vec3 spec = reflect(-v,wave_normal);
    float glare = max(0.,dot(spec,normalize(lamp-here)));
    float far = pow(max(.0,1.-v.y),2.);
    vec3 surface = vec3(.054,.095,.12) + vec3(.075,.136,.171)*(far+n.r+wave);
    surface += color*(.24*pow(glare,18.)+.73*pow(glare,56.))*(.93+.63*wave);
    if(bus_x > -50.){
        vec2 truck = abs(p-vec2(bus_x,-3.182));
        float side = 1.-smoothstep(1.19,2.24,truck.y+.46*wave);
        float sweep = 1.-smoothstep(4.14,6.23,truck.x+.26*wave);
        surface *= 1.-.52*side*sweep;
        vec2 headlamp = vec2(bus_x-5.346,-2.19);
        vec2 d = p-headlamp;
        surface += vec3(.83,.74,.48)*exp(-length(d*vec2(.68,1.99))*1.27)*(.43+wave);
    }
    if(reservoir){
        float foam = smoothstep(.21,.86, n.r*.79+w.g*.47+.41*wave);
        float wash = jet * (.17 + foam*.67);
        wash += (1.-smoothstep(.1,.93,q.y))*.27*foam;
        surface += vec3(.72,.88,.91)*wash;
    }
    ALBEDO = surface + vec3(.15,.21,.23)*crowns*rain;
}
