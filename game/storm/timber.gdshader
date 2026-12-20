shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Beyond the access road the forest floor rises to a second shelf.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform bool relay = false;
uniform float flash = 0.;
varying vec3 p;
void vertex(){p = VERTEX;}
void fragment(){
    vec2 uv = vec2(p.x-.014*p.z,p.y);
    vec3 twig = texture(weather,uv*vec2(.067,.021)).rgb;
    float cloud = texture(weather,uv*vec2(.017,.041)-vec2(.009*TIME,.0)).r;
    float mist = smoothstep(2.,14.,p.y) * cloud;
    float rim = pow(max(.0,1.-UV.y),4.)*.17;
    float fog = smoothstep(87.,123.,length(p.xz));
    vec3 base = mix(vec3(.042,.061,.075),vec3(.069,.091,.121),fog);
    vec3 land = base*(.73+.41*twig.r+.15*twig.g+rim)+vec3(.051,.072,.103)*mist;
    if(relay){
        float thickness = 1.-smoothstep(10.,25.,p.y);
        land = mix(land,vec3(.046,.062,.078),thickness);
    }
    ALBEDO = land*(1.+flash*.973);
}
