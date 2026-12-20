shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://storm/gust.gdshaderinc"
uniform sampler2D tree : filter_linear_mipmap;
uniform float rain = .7;
uniform bool valley = false;
uniform bool relay = false;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = 0.;
varying vec3 world;
varying float vapor;
varying float glow;
void vertex(){
    world = VERTEX;
    glow = .23+.77*smoothstep(-.63,.84,dot(normalize(VERTEX.xz),lightning_dir.xz));
    float sway = sin(TIME * 1.8 + world.z * .33 + world.x * .12) + sin(TIME * 3.1 + world.z * .73) * .36;
    float wind = squall(TIME-.46,world.xz);
    VERTEX.x += (sway*.68+.52+wind) * rain * (.103+.085*wind) * pow(max(0., 1. - UV.y), 1.87);
    vapor = .88 + .12 * sin(world.x * .23 - world.z*.31 + TIME * .4);
}
void fragment(){
    vec4 twig = texture(tree, UV);
    if (twig.a < .387) discard;
    if(valley && (world.z< -27. || relay)){
        float r = length(world.xz);
        float f = relay ? smoothstep(22.,64.,r) : smoothstep(79.,118.,r);
        float low_branch = 1.-smoothstep(1.,8.,world.y);
        vec3 trunk = vec3(.022,.039,.052) + vec3(.029,.055,.074)*twig.r;
        vec3 cloud = vec3(.141,.188,.244);
        float fog = (.071+.469*f+.059*low_branch)*vapor;
        // The firs behind the spur sit on a much higher, misty shelf.
        // Match the base to that slope. Only their tips cut into the sky.
        if(!relay && COLOR.b>.91 && COLOR.g<.05){
            float bank = smoothstep(.0,.62,UV.y);
            trunk = mix(vec3(.031,.068,.096),vec3(.079,.121,.166),bank);
            fog = .152+.116*twig.r;
        }
        ALBEDO = mix(trunk,cloud,fog)+vec3(.155,.241,.305)*(flash*glow*(.257+fog));
    }
    else {
    float haze = smoothstep(14., 72., length(world.xz));
    float low = 1. - smoothstep(-4., 5., world.y);
    float mist = (.13 + haze * .86 + low * .79) * vapor;
    vec3 pine = vec3(.010, .029, .033) * (.63 + twig.r);
    vec3 cloud = vec3(.125, .196, .219);
    float strike = glow * flash * (.15 + .88*min(1.,mist)) * (.51 + .28 * twig.r);
    ALBEDO = mix(pine, cloud, clamp(mist,.0,.92)) + vec3(.27,.396,.419) * strike;
    }
}
