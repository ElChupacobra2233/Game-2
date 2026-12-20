shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D runoff : repeat_enable, filter_linear_mipmap;
uniform vec3 lamp = vec3(-3.98,5.298,-38.);
uniform vec2 sheet_size = vec2(3.31,1.358);
uniform sampler2D traces : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D room : repeat_disable, filter_linear;
uniform bool reflection = false;
uniform vec3 capture_eye = vec3(.0);
uniform float rain = .63;
uniform float flash = .0;
uniform float electricity = 1.;
uniform float street_power = 1.;
varying vec2 meters;
varying vec3 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    meters = vec2(world.x-world.z,-world.y);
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

// Millimetre-scale tracks stay on the pane as a heavy bead gains speed.
// Each run leaves a narrowing meniscus instead of moving its whole trail.
vec4 rivulet(vec2 p,float t,float grit) {
    float channel = p.x*17.31;
    float lane = floor(channel)+19.;
    vec3 random = fract(lane*vec3(.271,.483,.373));
    random += dot(random,random.zxy+27.59);
    vec3 seed = fract((random.xxy+random.yxx)*random.zyx);
    float phase = fract(t*(.047+.121*seed.y) + seed.z);
    float tip = phase*2.441-.171+.017*sin(phase*63.+seed.x*4.)+.026*sin(phase*16.+seed.y*3.);
    float behind = tip-p.y;
    float weave = sin(p.y*17.35+seed.y*9.)*2.73+sin(p.y*53.1+seed.x*37.)*.92;
    float offset = (fract(channel)-.5+.596*(seed.x-.5))*57.77+weave+(grit-.5)*6.97;
    float x = abs(offset);
    float extent = .116+seed.z*.441;
    float width = 2.19+seed.y*2.44;
    float bead = length(vec2(x,behind*721.))/width;
    float cap = 1.-smoothstep(.54,1.18,bead);
    float trace = (1.-smoothstep(.017,extent,behind))*smoothstep(.0,.007,behind);
    float stroke = 1.-smoothstep(.0,.38+trace*1.96,x);
    float body = max(cap,trace*stroke);
    vec2 grad = vec2(offset/width,clamp(behind*631./width,-1.,1.));
    float highlight = (1.-smoothstep(.0,.49,abs(bead-.76)))*(.24+.76*smoothstep(-.001,.004,behind));
    float edge = trace*stroke*min(1.,.19+abs(grit-.5)*4.19);
    return vec4((grad-.28)*body*.74,body,highlight+edge*.48);
}

void fragment() {
    bool north = abs(world.z+1.7)<.04;
    vec3 n = north ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    float dist = distance(CAMERA_POSITION_WORLD,world);
    float far = smoothstep(.48,2.25,dist);
    float t = TIME*(.36+.64*rain);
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
    vec4 held = texture(runoff,coords,-.883);
    vec2 stagger = vec2(.04,.022)*sin(vec2(.8,.63)*t+meters.x*14.);
    vec2 slow = meters*vec2(.96,.81)-vec2(.0,t*.126+stagger.x);
    vec2 fast = meters*vec2(.773,.71)+vec2(.415,-t*.251+stagger.y);
    vec4 a = texture(traces,slow,-.19);
    vec4 b = texture(traces,fast,-.19);
    vec4 line = rivulet(UV*sheet_size,t,grit);
    vec2 slope = held.rg-.502 + ((a.rg-.502)+.77*(b.rg-.502)+line.rg)*wet;
    float run = max(line.b,max(a.a,b.a*.89))*wet;
    float glaze = max(held.b,run);
    float ridge = max(held.a,max(line.a,(a.b+.77*b.b)*1.52)*wet);
    float margin = min(.5-abs(UV.x-.5),.5-abs(UV.y-.5));
    float intensity = (.38+.62*far)*(.81+.19*wet);
    float channel = smoothstep(.884,.962,UV.y);
    float streak = .42*line.b*(1.-line.a);
    float feature = clamp((glaze*.97+ridge*.93)*intensity+channel*.145+streak,.0,.971);
    vec3 refracted = texture(view_tex,clamp(SCREEN_UV+slope*.031,vec2(.001),vec2(.999))).rgb;
    float rim = pow(1.-clamp(dot(eye,n),.0,1.),3.);
    vec3 source = north ? lamp : vec3(-13.,3.8,3.65);
    float d = length(-eye-normalize(source-world));
    float amber = exp(-10.86*d)*street_power;
    vec3 light = mix(vec3(.439,.568,.674),vec3(.971,.479,.184),min(1.,amber*2.56));
    if(north){
        // The reserve unit remains on its own battery during a grid cut.
        vec3 tail = normalize(vec3(15.4,.92,-56.5)-world);
        float brake = 1.-smoothstep(.0,.072,length((-eye-tail)*vec3(.77,1.18,.77)));
        light = mix(light,vec3(.943,.119,.052),brake*.72);
    }
    float gleam = clamp(ridge*1.64+max(.0,slope.y*1.32+slope.x*.15)+run*.107,.0,1.);
    float glow = .672+.43*smoothstep(.0,.237,-eye.y)+.386*flash+amber*1.821;
    float edge = 1.-smoothstep(.0,.029,margin);
    vec3 drop = refracted*(.48+.27*grit)+vec3(.018,.035,.071);
    drop += light*(gleam*.575+ridge*.41)*glow*(.61+.66*grit);
    // Faint, physically projected return of the room behind the player.
    vec3 veil = vec3(.126,.221,.314)*(.72+.38*grit+flash*.28);
    float haze = .021+abs(grit-.46)*.073+rim*.172+edge*.11;
    if(reflection){
        vec2 sample_uv = room_sample(n,north,CAMERA_POSITION_WORLD-world,UV);
        vec3 interior = texture(room,clamp(sample_uv+slope*.013,vec2(.001),vec2(.999))).rgb;
        float strength = (.016+.051*far+.064*rim)*(1.-flash*.77);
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
