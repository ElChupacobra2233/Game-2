shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://storm/gust.gdshaderinc"
// The leaf fold and the lobed skin are geometry. Highlights break up with
// the wind, including little reflected cold spots from the flooded apron.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float electricity = 1.;
uniform float flash = 0.;
uniform float rain = .62;
varying vec3 world;
void vertex(){
    float wind = squall(TIME-.14,VERTEX.xz);
    float strength = (.27+.73*rain)*(.67+.89*wind);
    float gust = sin(.83*TIME+VERTEX.z*.423)+.34*sin(1.87*TIME+VERTEX.x*.65+VERTEX.y*.227);
    float branch = smoothstep(.52,5.47,VERTEX.y);
    float flutter = sin(4.3*TIME+VERTEX.x*8.26+VERTEX.z*6.11);
    float leaf = step(1.5,UV.x)*(1.-step(3.5,UV.x))*UV.y;
    VERTEX.x += ((.054*gust+.073*wind)*branch+flutter*.014*leaf)*strength;
    VERTEX.y -= .024*leaf*flutter*strength;
    world = VERTEX;
}
void fragment() {
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    n *= dot(eye,n)>.0 ? 1. : -1.;
    vec3 key = normalize(vec3(1.,.74,.68));
    vec3 lamp = normalize(vec3(-3.98,5.298,-38.)-world);
    vec3 reflected = reflect(-eye,n);
    vec3 twig = texture(weather,(world.xy+.26*world.zy)*.642).rgb;
    vec3 spray = texture(weather,vec2(world.x+world.z,world.y)*.143).rgb;
    float wet = .35+.65*rain;
    float sky = smoothstep(.03,.91,reflected.y);
    float pearl = pow(max(.0,dot(reflected,key)),31.);
    float highlight = pow(max(.0,dot(reflected,lamp)),24.)*electricity;
    float facing = .34+.66*max(.0,dot(n,key));
    float edge = pow(1.-clamp(abs(dot(n,eye)),.0,1.),2.3);
    vec3 light = vec3(.159,.236,.303)*sky*.39;
    light += vec3(.38,.51,.638)*pearl;
    light += vec3(.33,.197,.061)*highlight;
    light *= (.63+twig.g*.48+edge*.47)*wet;
    vec3 pigment;
    if(UV.x>3.5){
        float blush = (.5+.5*cos(UV.x*18.85+twig.r*1.4))*sin(UV.y*3.141);
        vec3 red = vec3(.253,.023,.047);
        vec3 ochre = vec3(.233,.103,.028);
        pigment = mix(red,ochre,smoothstep(.536,.774,spray.r+.061*blush));
        pigment *= .83+.14*blush+.19*twig.b;
        light *= .911;
    }else if(UV.x>1.5){
        vec3 green = vec3(.052,.092,.055);
        vec3 autumn = vec3(.212,.128,.031);
        float turn = smoothstep(.512,.768,spray.g*.34+spray.r*.69);
        pigment = mix(green,autumn,turn);
        float vein = 1.-smoothstep(.0,.044,abs(UV.x-2.5));
        pigment += vec3(.035,.041,.037)*vein;
        light *= .77+.54*twig.g;
    }else{
        pigment = vec3(.052,.034,.021)*(.55+.69*spray.r);
        light *= .29;
    }
    vec3 haze = vec3(.014,.026,.038)*(.84+.22*twig.r);
    ALBEDO = pigment*facing+light+haze+flash*(vec3(.127,.214,.273)*facing+pigment*.91);
}
