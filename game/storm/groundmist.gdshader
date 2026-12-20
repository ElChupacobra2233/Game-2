shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://storm/gust.gdshaderinc"
// Road spray, fog in the ditches and two elevated banks in the timber.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float rain = .65;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = .0;
uniform float electricity = 1.;
varying vec3 p;
varying float glow;
varying float radius;
void vertex(){
    p = VERTEX;
    radius = length(p.xz);
    glow = .23+.77*smoothstep(-.63,.84,dot(normalize(VERTEX.xz),lightning_dir.xz));
}
void fragment(){
    float t = runoff_phase(TIME);
    vec2 flow = vec2(p.x-p.z*.71,p.y);
    vec2 uv = flow * vec2(.067,.187);
    float a = texture(weather,uv - t*vec2(.037,.005)).r;
    if(radius>34. && radius<74. && p.z< -4.){
        // Tire spray stays near the water. It needs no upper cloud sample.
        vec2 flow2 = vec2(flow.x*.032,flow.y*.43)-vec2(t*.031,.0);
        float w = texture(weather,flow2).g;
        float fog1 = 1.-smoothstep(.0,1.239+w*1.449,abs(p.y-.639));
        float gold = exp(-abs(p.x-.103*p.z)*.54)*electricity;
        float stop = 1.-smoothstep(.0,5.12,abs(p.x+.265*p.z));
        // Tail lights catch spray under the trunk on the raised east shoulder.
        float spill = stop*stop*(.43+.69*w)*(.63+.37*rain);
        // The bank thins over the raised east shoulder. Keep the
        // wheels and the near half of the rear bumper in silhouette.
        float shoulder = smoothstep(3.,13.,p.x);
        ALBEDO = vec3(.166,.224,.272)-vec3(.042,.065,.093)*shoulder;
        ALBEDO += vec3(.731,.349,.103)*gold*(.73+w*.71);
        ALBEDO += vec3(.278,.021,.006)*spill;
        ALPHA = fog1*(.331+.312*a+.248*w)*(1.-.747*shoulder);
    }else{
        float b = texture(weather,uv*vec2(1.71,2.36)-t*vec2(.079,.007)+vec2(.19,a*.21)).r;
        float density = a*.68+b*.46;
        if(radius>82.){
            float shoulder = 15.09+1.61*sin(p.x*.21)+.81*cos(p.x*.31);
            float band = 1.-smoothstep(.0,7.18,abs(p.y-shoulder-4.3*(a-.5)));
            ALBEDO = vec3(.267,.342,.423)*(1.+flash*glow*.94);
            ALPHA = band*smoothstep(.093,.873,density)*.379;
        }else if(radius>74.){
            float shelf = 1.-smoothstep(.0,8.69,abs(p.y-6.19-4.12*(b-.51)));
            // A thinner bank softens the seam between the deck of fog and the ridge.
            float upper = 1.-smoothstep(.0,7.16,abs(p.y-16.63+3.47*(b-.5)));
            vec3 veil = mix(vec3(.159,.231,.285),vec3(.224,.297,.375),upper);
            ALBEDO = veil*(1.+flash*glow*.91);
            ALPHA = (shelf*.435+.247*upper)*smoothstep(.0,.94,density);
        }else{
            float layer = smoothstep(13.,24.,radius);
            float shape = smoothstep(-.86,.41,p.y)*(1.-smoothstep(.15,1.24+3.73*density+layer,p.y));
            float lamp = min(distance(p,vec3(-13.,3.8,3.65)),distance(p,vec3(-.79,3.69,16.4)));
            vec3 fog = mix(vec3(.125,.21,.253),vec3(.242,.341,.391),layer);
            fog += vec3(.33,.165,.046) * max(.0,1.-lamp*.147) * electricity;
            ALBEDO = fog+vec3(.35,.44,.49)*flash*glow;
            ALPHA = clamp(shape*smoothstep(.173,.89,density)*(.37+.12*layer)*(.73+.27*rain),.0,.54);
            if(p.z< -4.) ALPHA *= .17;
        }
    }
}
