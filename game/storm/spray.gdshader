shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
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
        p.y += 7.5 * drop - .73;
        p.x -= drop * (.6 + .54 * rain);
        float d = min(distance(p, vec3(-3.98,5.298,-38.)), distance(p,vec3(-13.,3.8,3.65)));
        d = min(d, distance(p,vec3(-.79,3.697,16.408)));
        lit = max(0., 1.-d*.216) * electricity;
        if(p.z< -26.){
            lit = electricity*(.34+.66*max(.0,1.-d*.136));
            closeness = COLOR.b*(.27+rain*.68)*electricity*(.3+.8*max(.0,1.-d*.164));
            closeness *= smoothstep(-.53,.1,p.y)*(1.-smoothstep(5.19,6.22,p.y));
        }else closeness = COLOR.b * (.35 + rain * .75) * step(COLOR.r*.82, .2 + rain) * smoothstep(-.56, .2, p.y);
    }
    VERTEX = p;
}
void fragment() {
    if(COLOR.a<.5){
        float a = abs(UV.x*2.-1.);
        float crest = pow(1.-a,2.61)+pow(a,6.19)*(.61+.39*COLOR.g);
        ALBEDO = mix(vec3(.589,.748,.926),vec3(1.,.589,.213),lit);
        ALPHA = crest*closeness*(.43+.534*lit+.39*flash)*(1.-abs(UV.y-.63));
    }else{
        ALBEDO = mix(vec3(.42,.58,.72), vec3(1.,.68,.32), lit);
        ALPHA = (1.-abs(2.*UV.y-1.)) * (.29 + .48*lit + .67*flash) * closeness;
    }
}
