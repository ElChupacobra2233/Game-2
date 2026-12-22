shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://storm/gust.gdshaderinc"

uniform sampler2D runoff : repeat_enable, filter_linear_mipmap;
uniform vec3 lamp = vec3(-3.98,5.298,-38.);
uniform vec2 sheet_size = vec2(3.31,1.358);
uniform sampler2D traces : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D room : repeat_disable, filter_linear;
uniform bool reflection = false;
uniform bool task_light = false;
uniform vec3 capture_eye = vec3(.0);
uniform float rain = .63;
uniform float flash = .0;
uniform float electricity = 1.;
uniform float street_power = 1.;
uniform vec4 reserve = vec4(.0);
uniform float beyond = 0.;	// The eye looks through the water and not at it.
varying vec2 meters;
varying vec3 world;
varying float wind;
varying vec3 from_bulb;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    meters = vec2(world.x-world.z,-world.y);
    wind = squall(TIME-.63,world.xz);
    // Centre of the incandescent bulb in the desk fixture.
    vec3 offset = CAMERA_POSITION_WORLD-vec3(.485,1.1032,-.149);
    from_bulb = offset/max(.001,length(offset));
}

// Correct the small translation between off-axis renders at an average room depth.
// Mirrors are horizontally reversed, with left-to-right defined separately per wall.
vec2 room_sample(vec3 normal, bool north, vec3 eye, vec2 base_uv) {
    vec3 side = north ? vec3(-1.,0.,0.) : vec3(0.,0.,1.);
    vec3 captured = capture_eye-world;
    float old_dist = max(.05,dot(captured,normal));
    float dist = max(.05,dot(eye,normal));
    vec3 diff = (captured-eye*(old_dist/dist)) * (3.6 / (old_dist+3.6));
    vec2 projected = vec2(dot(diff,side),-diff.y)/sheet_size;
    return vec2(1.-base_uv.x,base_uv.y)+projected;
}

#include "res://storm/rain.gdshaderinc"

void fragment() {
    bool north = abs(world.z+1.7)<.04;
    vec3 n = north ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    float dist = distance(CAMERA_POSITION_WORLD,world);
    float far = smoothstep(.48,2.25,dist);
    // An eye focused on the horizon spreads each drop by the width of its own
    // pupil, however near the glass is.
    float melt = beyond*log2(max(1.,.008*PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y/(2.*dist)));
    float t = runoff_phase(TIME);
    float wet = .41+.59*rain;

    // Sparse mobile beads and the meniscus along the upper transom.
    // Water breaks into silver beads under the sky, amber around the lamp.
    vec2 coords = vec2(UV.x*.98+.0243,UV.y*.887);
    float grit = texture(weather,meters*.874).r;
    // More water accumulates just below the upper weather strip. Gather
    // that band into the top of the glass without stretching a clamped texel.
    if(north){
        coords.y = min(UV.y,.168)*.393+1.026*max(.0,UV.y-.168);
    }
    vec4 held = texture(runoff,coords,-.883+melt);
    // Overlapping beads collect under the transom, break loose in gusts
    // and gather again on the lip below. The extra film is confined to
    // the margins so that a close inspection can still read the relay.
    float roof = (1.-smoothstep(.17,.452,UV.y))*(.76+.24*wind);
    float lip = smoothstep(.872,.974,UV.y)*.673;
    // Under the short west awning, runoff falls in broader hanging
    // chains. Its edge meets the mullion, so the two gutters stay
    // separate when the operator looks across the panes.
    bool sheltered = north && world.x < -1.025;
    float shade = sheltered ? 1.-smoothstep(.18,.356,UV.y) : .0;
    float band = max(roof,lip);
    if(band>.0){
        vec2 wet_uv = vec2(UV.x*1.491+.273,UV.y<.5 ? .011+max(.0,UV.y-.113)*.63 :
            .047+max(.0,.986-UV.y)*1.921);
        if(sheltered && UV.y<.5){
            wet_uv = vec2(UV.x*.731+.279,UV.y*.157+.003+max(.0,UV.y-.181)*.281);
        }
        vec4 rim_film = texture(runoff,wet_uv,-.916+melt);
        if(UV.y>.5) rim_film.g = 1.-rim_film.g;
        float gather = band*(.66+.39*wet);
        held.rg += (rim_film.rg-.502)*gather;
        held.ba = max(held.ba,rim_film.ba*gather);
    }
    vec2 stagger = vec2(.04,.022)*sin(vec2(.8,.63)*t+meters.x*14.);
    vec2 slow = meters*vec2(.96,.81)-vec2(.0,t*.126+stagger.x);
    vec2 fast = meters*vec2(.773,.71)+vec2(.415,-t*.251+stagger.y);
    vec4 a = texture(traces,slow,-.19+melt);
    vec4 b = texture(traces,fast,-.19+melt);
    vec2 pane = UV*sheet_size;
    vec4 line = rivulet(pane,t,grit);
    // A smaller pendant behind the first one catches its track. Their
    // gradients coalesce as the second bead runs into the leading edge.
    float follow = .5+.5*sin(pane.x*6.71+t*.98);
    vec2 catch_up = vec2(.0016*follow,.003+follow*.088);
    vec4 pair = rivulet(pane-catch_up,t,grit);
    float join = (.43+.34*wind)*(.53+.47*roof);
    line = mix(line,pair,join*smoothstep(.0,.48,pair.b-line.b));
    line *= 1.-.55*min(1.,melt*.5);
    vec2 slope = held.rg-.502 + ((a.rg-.502)+.77*(b.rg-.502)+line.rg)*wet;
    float run = max(line.b,max(a.a,b.a*.89))*wet;
    float glaze = max(held.b,run);
    float ridge = max(held.a,max(line.a,(a.b+.77*b.b)*1.52)*wet);
    float margin = min(.5-abs(UV.x-.5),.5-abs(UV.y-.5));
    float intensity = (.38+.62*far)*(.81+.19*wet)*(1.-.126*roof);
    float channel = smoothstep(.884,.962,UV.y)*(.85+.34*wind);
    float streak = .47*line.b*(1.-line.a);
    float catchment = smoothstep(.527,.743,UV.x)*roof;
    float volume = (glaze*1.03+ridge*.978)*intensity*(1.+.069*far);
    float feature = clamp(volume+channel*.145+streak,.0,.971);
    vec3 refracted = texture(view_tex,clamp(SCREEN_UV+slope*.031,vec2(.001),vec2(.999))).rgb;
    float rim = pow(1.-clamp(dot(eye,n),.0,1.),3.);
    vec3 source = north ? lamp : vec3(-13.,3.8,3.65);
    vec3 toward = -eye-normalize(source-world);
    // The fixture shields the upward spray. Preserve the cool sky above it.
    toward.y *= 1.+.496*smoothstep(.013,.139,toward.y);
    float d = length(toward);
    float amber = exp(-10.86*d)*street_power*(1.-.93*smoothstep(.044,.151,toward.y));
    vec3 light = mix(vec3(.425,.594,.741),vec3(.978,.441,.149),min(1.,amber*2.56));
    if(north){
        // The reserve unit remains on its own battery during a grid cut.
        vec3 tail = normalize(vec3(15.4,.92,-56.5)-world);
        float brake = 1.-smoothstep(.0,.073,length((-eye-tail)*vec3(.72,1.17,.72)));
        light = mix(light,vec3(.963,.048,.022),brake*.83);
    }
    float gleam = clamp(ridge*1.64+max(.0,slope.y*1.32+slope.x*.15)+run*.107,.0,1.);
    float high = smoothstep(.086,.345,-eye.y);
    float moon = north ? smoothstep(.0,.397,-eye.x) : .0;
    float glow = .572+(.031+.112*moon)*high+.386*flash+amber*1.63;
    glow *= 1.+(.165*roof+.132*catchment)*far-.283*shade;
    if(north && reserve.w>.0){
        vec3 flare = normalize(reserve.xyz-world);
        float glint = 1.-smoothstep(.0,.163,length((-eye-flare)*vec3(.76,1.2,.76)));
        light = mix(light,vec3(.843,.912,.967),reserve.w*glint*.79);
        glow += reserve.w*glint*.81;
    }
    // A droplet over the source catches the light through its
    // centre as well as its rim.
    float filament = 1.-smoothstep(.002,.012,d);
    feature *= 1.-.529*filament*street_power;
    // The underside of the shade warms drops directly around the
    // filament. The angular falloff moves with the player, and leaves
    // the glass clear when leaning past the light or opening the circuit.
    float task = .0;
    if (task_light) {
        float circle = smoothstep(.989,.9993,dot(eye,from_bulb));
        float below = eye.y-from_bulb.y;
        float open_side = smoothstep(-.011,.061,below)*(1.-smoothstep(.074,.147,below));
        task = circle*open_side*smoothstep(.0,.61,from_bulb.z)*(1.-.58*flash);
        light = mix(light,vec3(1.,.644,.264),task*.899);
        glow += task*.978;
        feature = min(.977,feature+task*glaze*.351);
    }
    float edge = 1.-smoothstep(.0,.029,margin);
    vec3 drop = refracted*(.48+.27*grit)+vec3(.018,.035,.071);
    // Thin film turns the distant glow into a broken vertical line.
    // A broader patch under a hanging bead stays dark between highlights.
    float hairline = min(.84,abs(slope.x))*(.32+.166*grit);
    float under = smoothstep(.04,.34,-slope.y-.21*abs(slope.x));
    drop *= 1.-.39*under*far-.316*shade*glaze;
    // The low sodium light illuminates a thin film of spray between
    // the drawn-out highlights. Keep its warm core below the sky.
    drop += vec3(1.,.424,.122)*(amber*.129+.422*task)*glaze;
    drop += light*(gleam*.493+ridge*.309+hairline)*glow*(.66+.59*grit);
    // Faint, physically projected return of the room behind the player.
    vec3 veil = vec3(.113,.191,.276)*(.72+.38*grit+flash*.28);
    float haze = .021+abs(grit-.46)*.073+rim*.172+edge*.11;
    if(reflection){
        vec2 sample_uv = room_sample(n,north,CAMERA_POSITION_WORLD-world,UV);
        vec3 interior = texture(room,clamp(sample_uv+slope*.013,vec2(.001),vec2(.999))).rgb;
        float strength = (.014+.038*far+.055*rim)*(1.-flash*.77);
        veil = mix(veil,interior,strength/(haze+strength));
        haze += strength;
    } else {
        vec3 ray = reflect(-eye,n);
        vec2 overhead = world.xz+ray.xz*(2.75-world.y)/max(.015,ray.y);
        vec2 fixture = min(abs(overhead-vec2(.617,.865)),abs(overhead-vec2(-1.85,2.575)))-vec2(.58,.21);
        float bulb = exp(-max(fixture.x,.0)*10.-max(fixture.y,.0)*12.)*step(.01,ray.y)*electricity;
        veil += vec3(.19,.207,.193)*bulb;
        haze += bulb*.034;
    }
    ALBEDO = mix(veil,drop,feature);
    ALPHA = clamp(haze+feature*.818,.0,.957);
}
