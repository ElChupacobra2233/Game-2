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
    if(COLOR.b>.91 && COLOR.g<.05){
        // Distant forest on the river spur. Thin cloud rolls between
        // this ridge and the taller, darker trees on the lower bank.
        vec2 uv2 = vec2(p.x,p.y)*vec2(.116,.022);
        vec3 timber = texture(weather,uv2).rgb;
        float tide = 14.06+1.41*cos(.31*p.x)+1.37*(2.*cloud-1.);
        float layer = 1.-smoothstep(.0,5.68,abs(p.y-tide));
        vec3 relief = vec3(.109,.149,.184)*(.79+timber.r*.31+.157*timber.g);
        vec3 frost = vec3(.244,.306,.372)*(.61+.381*cloud+.257*twig.g);
        land = mix(relief,frost,layer*(.47+.44*cloud));
    }
    if(relay){
        float thickness = 1.-smoothstep(10.,25.,p.y);
        vec3 steel = vec3(.083,.121,.155)*(.77+cloud*.46);
        land = mix(steel,land,.16+.27*thickness);
    }
    ALBEDO = land*(1.+flash*.973);
}
