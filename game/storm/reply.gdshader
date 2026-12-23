shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_add;
// A steady white lens over a broad haze. A matched pair is a single mesh
// at each location, disabled entirely while no lamp test is in progress.
// On the call box the lamps lie flat behind the edge of the roof: there it is
// the rain over them that is lit, and a little of the wet air in front.
#include "res://storm/night.gdshaderinc"
uniform float roof = 0.;    // Width of a card in metres. The edge lies across its middle.
varying vec3 seen;

// Light as this renderer keeps it until the film sees it.
vec3 kept(vec3 light) {
    return max(vec3(0.),1.055*pow(light,vec3(.41667))-.055);
}

void vertex() {
    seen = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
    vec2 p = UV - .5;
    float d = length(p);
    if (roof>0.) {
        vec3 eye = CAMERA_POSITION_WORLD;
        vec2 at = vec2(p.x,-p.y)*roof;
        float over = smoothstep(-.002,.003,at.y);
        float up = max(at.y,0.);
        // The light goes up as a cone. Most of the rain in it is glow.
        float wide = .036+.42*up;
        float cone = pow(.036/wide,2.)*exp(-at.x*at.x/(wide*wide));
        // A few drops come down through it near enough to be seen one by one.
        float pixel = distance(eye,seen)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
        float drops = 0.;
        float lamp = step(1.22,seen.z);
        for (int i=0; i<2; i++) {
            float lane = at.x/.013+at.y*.9+float(i)*.5;
            float a = fract(sin((floor(lane)+float(i)*71.+lamp*137.)*12.9898)*4375.85);
            float b = fract(a*91.73);
            float fall = fract((at.y+TIME*(6.1+1.9*b))/.83+a);
            float thin = max(pixel*.55,.0014);
            float across = (fract(lane)-.5)*.013/thin;
            drops += exp(-across*across)*(.0014/thin)*b*b*smoothstep(0.,.015,fall)*(1.-smoothstep(.03,.05+.09*b,fall));
        }
        // On the glass itself they jump.
        float glass = 9.*exp(-at.x*at.x/.0010-up/.010);
        float haze = .60/(1.+pow(length(at-vec2(0.,.008))/.026,2.2));
        float light = ((cone*(.50+26.*drops)+glass)*over+haze)*(1.-smoothstep(.35,1.,2.*d));
        // Kept light does not add up like light (storm/rain_veil.gdshader). Below
        // the edge is the sign, and that is lit already.
        vec3 look = normalize(seen-eye);
        vec3 behind = mix(vec3(.10),night_glare(eye,seen)+.6*night_deck(normalize(vec3(look.x,.08,look.z))),over);
        vec3 more = kept(behind+vec3(.93,.97,1.)*light)-kept(behind);
        ALBEDO = night_film(pow((more+.055)/1.055,vec3(2.4)));
        ALPHA = 1.;
    } else {
        float lens = 1.-smoothstep(.047,.092,d);
        float glow = pow(max(0.,1.-2.*d),3.);
        float ray = pow(max(0.,1.-abs(p.y)*14.),5.) * max(.0,1.-abs(p.x)*2.);
        ALBEDO = vec3(.89,.96,1.);
        ALPHA = lens+glow*.774+.212*ray;
    }
}
