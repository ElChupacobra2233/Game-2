shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Beyond the access road the forest floor rises to a second shelf.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform bool relay = false;
uniform float flash = 0.;
// Horizontal road positions of Bus 7 and Medic 3, visibility and beacon level.
uniform vec4 traffic = vec4(0.);
varying vec3 p;
void vertex(){p = VERTEX;}

// A few minutes of arc through wet glass. Let the nearer trees and hanging
// fog interrupt the light. The spur itself is the receiving surface.
float marker(vec2 d) {
    float radius = dot(d,d);
    return exp(-33.*radius)+.31*exp(-3.1*radius)+.069*exp(-.65*radius);
}
vec3 road_light(vec2 point, float cloud) {
    float y = point.y-15.84-.044*point.x-.067*sin(.91*point.x);
    if(abs(y)>2.1 || point.x<-.54 || point.x>22.) return vec3(0.);
    vec3 light = vec3(0.);
    if(traffic.x>0.) {
        vec2 bus = vec2(point.x-traffic.x,y);
        // Three high clearance lamps, one low red marker and the wash
        // across the road ahead. The carriage stays dark between them.
        float amber = marker(bus-vec2(-1.27,.72))+marker(bus-vec2(-.27,.72))
                    + marker(bus-vec2(.73,.72));
        light += vec3(1.12,.639,.155)*amber;
        light += vec3(.899,.094,.025)*marker(bus-vec2(-1.27,.24));
        light += vec3(.953,.849,.568)*marker(bus-vec2(1.226,.31));
        vec2 beam = (bus-vec2(2.16,.18))*vec2(.71,4.3);
        light += vec3(.53,.47,.28)*cloud*exp(-dot(beam,beam));
    }
    if(traffic.y>0.) {
        vec2 medic = vec2(point.x-traffic.y,y);
        // A mechanical rotor behind a ruby dome. Reduced flashes keep the
        // light constant while the truck follows the same road.
        float red = marker(medic-vec2(.037,.67))*traffic.w;
        float white = marker(medic-vec2(.952,.27));
        light += vec3(1.59,.138,.08)*red+vec3(.89,.948,.954)*white;
        vec2 haze = (medic-vec2(0.,.716))*vec2(.73,1.32);
        light += vec3(.83,.041,.009)*traffic.w*cloud*exp(-dot(haze,haze));
    }
    return light*traffic.z*(1.-.58*flash);
}
void fragment(){
    vec2 uv = vec2(p.x-.014*p.z,p.y);
    vec3 twig = texture(weather,uv*vec2(.067,.021)).rgb;
    float cloud = texture(weather,uv*vec2(.017,.041)-vec2(.009*TIME,.0)).r;
    float mist = smoothstep(2.,14.,p.y) * cloud;
    float rim = pow(max(.0,1.-UV.y),4.)*.17;
    float fog = smoothstep(87.,123.,length(p.xz));
    vec3 base = mix(vec3(.042,.061,.075),vec3(.069,.091,.121),fog);
    vec3 land = base*(.73+.41*twig.r+.15*twig.g+rim)+vec3(.051,.072,.103)*mist;
    if(COLOR.b>.91 && COLOR.g<.05){
        // Distant forest on the river spur. Thin cloud rolls between
        // this ridge and the taller, darker trees on the lower bank.
        vec2 uv2 = vec2(p.x,p.y)*vec2(.116,.022);
        vec3 timber = texture(weather,uv2).rgb;
        float tide = 14.06+1.41*cos(.31*p.x)+1.37*(2.*cloud-1.);
        float layer = 1.-smoothstep(.0,5.68,abs(p.y-tide));
        vec3 relief = vec3(.077,.111,.151)*(.79+timber.r*.31+.157*timber.g);
        vec3 frost = vec3(.184,.248,.309)*(.61+.381*cloud+.257*twig.g);
        land = mix(relief,frost,layer*(.43+.42*cloud));
        if(traffic.z>0.) land += road_light(p.xy,cloud);
    }
    if(relay){
        float thickness = 1.-smoothstep(10.,25.,p.y);
        vec3 steel = vec3(.083,.121,.155)*(.77+cloud*.46);
        land = mix(steel,land,.16+.27*thickness);
    }
    ALBEDO = land*(1.+flash*.973);
}
