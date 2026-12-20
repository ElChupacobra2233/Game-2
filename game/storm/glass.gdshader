shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D condensation : repeat_enable, filter_linear_mipmap;
uniform sampler2D traces : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D room : repeat_disable, filter_linear;
uniform bool reflection = false;
uniform vec3 capture_eye = vec3(.0);
uniform float rain = .63;
uniform float flash = .0;
uniform float electricity = 1.;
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
    vec2 projected = vec2(dot(diff,side)/(north ? 6.72 : 3.02),-diff.y/1.52);
    return vec2(1.-base_uv.x,base_uv.y)+projected;
}

void fragment() {
    float t = TIME * (.36+.64*rain);
    float distance_to_sill = distance(CAMERA_POSITION_WORLD,world);
    float far = smoothstep(.36,2.1,distance_to_sill);
    vec2 uv = meters*1.43;
    vec2 flow = vec2(uv.x,uv.y-t*.244);
    flow.y += .25*sin(uv.x*10.)+.14*sin(uv.x*17.+.65*t);
    vec2 beads = texture(condensation,uv).rg-.502;
    vec2 film = texture(condensation,flow*vec2(1.3,.69)).ba-.502;
    float grit = texture(weather,meters*.64).r;

    // Alternating thin trails and heavier abrupt runs. Preserve fine glints
    // at the desk, where opposite surface normals cancel at lower mip levels.
    float column = meters.x*7.61;
    vec2 slow = meters*vec2(.81,.759)-vec2(.0,t*.112+.031*sin(1.2*t+column));
    vec2 fast = meters*vec2(.523,.614)+vec2(.415,-t*.201-.068*sin(t*1.72+column*.42));
    vec4 a = texture(traces,slow);
    vec4 b = texture(traces,fast);
    float body = clamp(.95*a.a+.77*b.a,.0,1.)*(.37+.63*rain);
    float ridge = (.88*a.b+.74*b.b)*(.37+.63*rain);
    vec2 trail = a.rg-.502+(b.rg-.502)*.86;
    vec2 slope = beads*.747+film*rain*1.1+trail*(.69+rain*.69);
    // Nearby drops soften so the service number can be read through the pane.
    slope *= mix(.47,1.,smoothstep(.32,1.27,distance_to_sill));
    float mask = min(1.,length(slope)*2.7+body*(.41+.35*far));
    vec3 refracted = texture(view_tex,clamp(SCREEN_UV+slope*.025,vec2(.001),vec2(.999))).rgb;
    float shine = clamp(slope.y*2.3+slope.x*.48+ridge*(.67+1.38*far),.0,1.);
    vec3 drop = refracted*(.74+.17*grit)+vec3(.744,.833,.866)*(.211+.154*grit+flash*.346)*shine;
    drop += vec3(.088,.123,.133)*body*(.39+.8*far);

    bool north = abs(world.z+1.7)<.04;
    vec3 n = north ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
    float rim = pow(1.-clamp(dot(eye,n),.0,1.),3.);
    vec3 veil = vec3(.18,.265,.32)*(.72+.38*grit+flash*.28);
    float coverage = .035+abs(grit-.46)*.13+rim*.23;
    if (reflection) {
        vec2 sample_uv = room_sample(n,north,CAMERA_POSITION_WORLD-world,UV);
        vec3 interior = texture(room,clamp(sample_uv+slope*.021,vec2(.001),vec2(.999))).rgb;
        float return_light = (.032+.113*far+.063*rim)*(1.-flash*.77);
        veil = mix(veil,interior,return_light/(coverage+return_light));
        coverage += return_light;
    } else {
        // Low-cost ceiling reflections for backends without a second render.
        vec3 ray = reflect(-eye,n);
        vec2 overhead = world.xz+ray.xz*(2.75-world.y)/max(.015,ray.y);
        vec2 light = min(abs(overhead-vec2(.617,.865)),abs(overhead-vec2(-1.85,2.575)))-vec2(.58,.21);
        float fixture = exp(-max(light.x,.0)*10.-max(light.y,.0)*12.)*step(.01,ray.y)*electricity;
        veil += vec3(.47,.48,.39)*fixture;
        coverage += fixture*.138;
    }
    ALBEDO = mix(veil,drop,mask);
    ALPHA = clamp(coverage+mask*.79+ridge*.22,.0,.94);
}
