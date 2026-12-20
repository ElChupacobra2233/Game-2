shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float rain = .75;
uniform vec3 lamp = vec3(.0,3.,.0);
uniform vec3 color : source_color = vec3(1.,.71,.27);
uniform bool reservoir = false;
uniform float bus_x = -100.;
uniform float spill_x = -100.;
uniform float surge = .0;
uniform float overflow = .0;
varying vec3 here;
// Channel coordinates follow the gathering current toward the gate.
// XY gives lateral displacement and upstream distance, Z gives strength.
vec3 channel(vec2 p) {
    bool side = abs(p.x)>5.62;
    float x = side ? abs(p.x)-7.16 : p.x-spill_x;
    float z = p.y+6.02;
    float width = .95+.163*max(.0,z);
    float flow = (1.-smoothstep(.72,4.58,z))*(1.-smoothstep(1.014,1.732,abs(x/width)));
    return vec3(x,z,flow*(side ? overflow : 1.+surge*.36));
}
void vertex(){
    if(reservoir){
        vec3 c = channel(VERTEX.xz);
        float t = TIME*4.44;
        float rolls = .68*sin(c.y*5.9+t+c.x*c.x)+.41*cos(c.y*8.31+t*1.6-c.x*3.65);
        float side = smoothstep(.24,1.14,abs(c.x));
        float crease = abs(VERTEX.x)>5.62 ? .072 : -.068;
        VERTEX.y = c.z*(rolls*.113+mix(crease,.084,side));
    }
    here = VERTEX;
    here.y += MODEL_MATRIX[3].y;
}
void fragment(){
    vec2 p = here.xz;
    float t = runoff_phase(TIME)*1.13;
    vec3 v = normalize((CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz)-vec3(p.x,.0,p.y));
    vec3 c = vec3(.0);
    if(reservoir) c = channel(p);
    float jet = c.z;
    vec2 pull = vec2(.17*jet*sin(c.x),jet);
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
        if(jet>.001){
            float stream = c.x/(.94+.146*max(.0,c.y));
            vec2 current = vec2(stream*.712,log(1.+max(.0,c.y)*.68));
            vec3 froth = texture(weather,current*vec2(.74,.52)+vec2(.0,t*.34)).rgb;
            float twist = .22*sin(current.y*6.+t*3.3)+(w.r-.5)*.53;
            float edge = 1.-smoothstep(.031,.361,abs(abs(stream+twist*.29)-.94));
            float crest = smoothstep(.24,.97,sin(c.y*5.9+t*4.44+c.x*c.x+twist));
            float foam = smoothstep(.34,.72, froth.g*.52+n.r*.36+w.g*.23+wave*.19);
            float wash = .048+foam*(.29+.23*edge)+.17*edge+.13*crest;
            float streaks = smoothstep(.62,.91,froth.r+twist*.27);
            surface += vec3(.68,.84,.87)*(wash+streaks*.32)*jet;
        }
        float churn = (1.-smoothstep(.1,.93,c.y))*(.11+.21*w.g);
        surface += vec3(.48,.67,.73)*churn;
    }
    ALBEDO = surface + vec3(.15,.21,.23)*crowns*rain;
}
