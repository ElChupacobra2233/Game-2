shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://storm/gust.gdshaderinc"
// A sheet of fast falling rain lit by the yard lamps.
uniform float rain = .6;
uniform float flash = 0.;
uniform float electricity = 1.;
uniform float waterline = -.446;
varying float lit;
varying float closeness;
void vertex() {
    vec3 p = VERTEX;
    float seed = COLOR.r;
    if(COLOR.a<.5){
        float age = fract(seed+TIME*(1.07+.49*COLOR.g))*4.33;
        float impulse = 4.*age*(1.-age);
        p.y = waterline+.007+p.y*max(.0,impulse);
        p.x += (UV.x-.5)*.061*min(1.,age);
        float cutoff = smoothstep(.0,.081,age)*(1.-smoothstep(.12,1.,age));
        float glow = exp(-abs(p.x+.103*(-p.z))*.679);
        lit = electricity*glow;
        closeness = COLOR.b*cutoff*(.481+.719*rain);
    }else{
        float drop = fract(seed - TIME * (.91 + .48 * COLOR.g));
        // Each streak remembers the front that carried it over the roof.
        // Keep a quad's tip and tail together, even in a sharp crosswind.
        float wind = squall(TIME+(drop-.5)*.51,p.xz);
        float tilt = (.061+.257*wind)*(.72+.34*rain);
        p.x += (1.-drop)*7.5*tilt-.967-p.y*(tilt-.133);
        p.z += (1.-drop)*(.246*wind-.067);
        p.y += 7.5 * drop - .73;
        float d = min(distance(p, vec3(-3.98,5.298,-38.)), distance(p,vec3(-13.,3.8,3.65)));
        d = min(d, distance(p,vec3(-.79,3.697,16.408)));
        lit = max(0., 1.-d*.216) * electricity;
        if(p.z< -26.){
            lit = electricity*(.537+.463*max(.0,1.-d*.093));
            closeness = COLOR.b*(.55+rain*.527)*electricity*(.48+.92*max(.0,1.-d*.145));
            closeness *= smoothstep(-.53,.1,p.y)*(1.-smoothstep(5.19,6.22,p.y));
        }else closeness = COLOR.b * (.35 + rain * .75) * step(COLOR.r*.82, .2 + rain) * smoothstep(-.56, .2, p.y);
        closeness *= .81+.434*wind;
    }
    VERTEX = p;
}
void fragment() {
    if(COLOR.a<.5){
        // With smoothed edges a thin drop is shaded a little past its rim.
        float a = min(1.,abs(UV.x*2.-1.));
        float crest = pow(1.-a,2.61)+pow(a,6.19)*(.61+.39*COLOR.g);
        ALBEDO = mix(vec3(.589,.748,.926),vec3(1.,.589,.213),lit);
        ALPHA = crest*closeness*(.43+.534*lit+.39*flash)*(1.-abs(UV.y-.63));
    }else{
        ALBEDO = mix(vec3(.42,.58,.72), vec3(1.,.603,.246), lit);
        ALPHA = max(.0,1.-abs(2.*UV.y-1.)) * (.29 + .48*lit + .67*flash) * closeness;
    }
}
