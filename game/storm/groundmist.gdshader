shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://storm/gust.gdshaderinc"
// Two staggered banks of water vapour crossing the ditches and treeline.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float rain = .65;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = .0;
uniform float electricity = 1.;
varying vec3 p;
varying float glow;
void vertex(){
    p = VERTEX;
    glow = .23+.77*smoothstep(-.63,.84,dot(normalize(VERTEX.xz),lightning_dir.xz));
}
void fragment(){
    float t = runoff_phase(TIME);
    vec2 flow = vec2(p.x-p.z*.71,p.y);
    vec2 uv = flow * vec2(.067,.187);
    float a = texture(weather,uv - t*vec2(.037,.005)).r;
    float b = texture(weather,uv*vec2(1.71,2.36)-t*vec2(.079,.007)+vec2(.19,a*.21)).r;
    float layer = smoothstep(13.,24.,length(p.xz));
    float density = a*.68+b*.46;
    float shape = smoothstep(-.86,.41,p.y)*(1.-smoothstep(.15,1.24+3.73*density+layer,p.y));
    float lamp = min(distance(p,vec3(-3.98,5.298,-38.)),distance(p,vec3(-13.,3.8,3.65)));
    lamp = min(lamp,distance(p,vec3(-.79,3.69,16.4)));
    vec3 fog = mix(vec3(.125,.21,.253),vec3(.242,.341,.391),layer);
    fog += vec3(.33,.165,.046) * max(.0,1.-lamp*.147) * electricity;
    fog += vec3(.35,.44,.49)*flash*glow;
    ALBEDO = fog;
    ALPHA = clamp(shape*smoothstep(.173,.89,density)*(.37+.12*layer)*(.73+.27*rain),.0,.54);
    float far = length(p.xz);
    if(far>74. && far<82.){
        float shelf = 1.-smoothstep(.0,8.69,abs(p.y-6.19-4.12*(b-.51)));
        // A thinner bank crosses the high spur. It also softens the
        // seam between the nearest deck of fog and the distant ridge.
        float upper = 1.-smoothstep(.0,7.16,abs(p.y-16.63+3.47*(b-.5)));
        vec3 veil = mix(vec3(.146,.216,.271),vec3(.213,.285,.357),upper);
        ALBEDO = veil*(1.+flash*glow*.91);
        ALPHA = (shelf*.349+.198*upper)*smoothstep(.0,.94,density);
    }else if(far>82.){
        float shoulder = 15.09+1.61*sin(p.x*.21)+.81*cos(p.x*.31);
        float band = 1.-smoothstep(.0,7.18,abs(p.y-shoulder-4.3*(a-.5)));
        ALBEDO = vec3(.267,.342,.423)*(1.+flash*glow*.94);
        ALPHA = band*smoothstep(.093,.873,density)*.379;
    }else if(p.z< -4. && far>34.){
        vec2 flow2 = vec2(flow.x*.032,flow.y*.43)-vec2(t*.031,.0);
        float w = texture(weather,flow2).g;
        float fog1 = 1.-smoothstep(.0,1.021+w*1.419,abs(p.y-.74));
        float gold = exp(-abs(p.x-.103*p.z)*.54)*electricity;
        // A little red backscatter hangs in spray under the boot.
        float stop = 1.-smoothstep(.0,5.12,abs(p.x+.265*p.z));
        float spill = stop*stop*(.43+.69*w)*(.63+.37*rain);
        ALBEDO = vec3(.141,.19,.23)+vec3(.694,.341,.121)*gold*(.73+w*.55);
        ALBEDO += vec3(.098,.007,.0)*spill;
        // Less spray on the raised eastern edge of the road.
        ALPHA = fog1*(.347+.311*a+.22*w)*(1.-.29*smoothstep(3.,13.,p.x));
    }else if(p.z< -4.){ ALPHA *= .17; }
}
