shader_type canvas_item;
render_mode unshaded;

// A cut changes the silhouette, including the shadow of the underlying stock.
uniform vec4 cuts = vec4(0.0);
uniform bool damp = false;
uniform bool shade = false;
uniform bool waterline = false;
uniform bool stub = false;
uniform float backlit : hint_range(0.0, 1.0) = 0.0;

float grain(vec2 p) {
    vec3 a = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x+a.y)*a.z);
}
float paper(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
    return mix(mix(grain(cell),grain(cell+vec2(1.,0.)), f.x),
               mix(grain(cell+vec2(0.,1.)),grain(cell+vec2(1.)), f.x), f.y);
}
void fragment() {
    vec2 stock = vec2(1100., stub ? 210. : 640.);
    vec2 p = UV * stock;
    vec2 r = stock-p;
    float tooth = paper(p*.37) * 1.6;
    float edge = min(min(p.x,p.y),min(r.x,r.y));
    if (!stub) {
        vec4 hyp = vec4(p.x+p.y, r.x+p.y, r.x+r.y, p.x+r.y) - cuts * 61.0;
        edge = min(edge,min(min(hyp.x,hyp.y),min(hyp.z,hyp.w)));
    }
    float seam = stub ? r.y : p.y;
    float torn = length(vec2(mod(p.x,16.)-8.,seam));
    edge = min(edge, torn-1.25);
    float alpha = smoothstep(tooth-1., tooth+1.,edge);
    if (waterline) {
        // The removed half leaves the exact cut silhouette on Form 97-B.
        float tide = paper(p/48.)*13. + paper(p/6.)*8. + paper(p/2.)*4.;
        float stain = 1. - smoothstep(.2, 2.8, abs(edge-tide));
        alpha *= .06 + .16 * paper(p/50.) + .22 * stain + .07 * sin(UV.y*6.);
        COLOR.rgb = vec3(.18,.09,.012);
    } else if (shade) {
        COLOR.rgb = vec3(.012,.009,.004);
    } else {
        vec3 ink = COLOR.rgb;
        if (damp) {
            // Wicking rises in narrow fibres from the lower, soaked edge.
            float bloom = paper(p/102.)*.32 + paper(p/43.)*.13 + paper(p/13.)*.042 + paper(p/3.)*.03;
            float tide = bloom + UV.y*.74 + .13*cos(UV.x*7.) - .72;
            float stain = smoothstep(-.018,.01,tide);
            float rim = 1.-smoothstep(.0,.018,abs(tide+.01));
            float curl = smoothstep(.60,1.,UV.y)*sin(p.x*.065 + 6.*bloom);
            ink = ink * vec3(.8,.84,.82) + vec3(.021,.04,.058);
            ink *= 1.-.145*stain-.112*rim+.036*curl;
        }
        ink += (1.-smoothstep(1.,4.,edge))*.085;
        COLOR.rgb = mix(ink,ink*vec3(1.08,1.06,1.04)+.075,backlit);
    }
    COLOR.a *= alpha;
}
