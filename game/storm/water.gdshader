shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 lightning_dir = vec3(.033,.0,-.999);
uniform float flash = 0.;
uniform float rain = .63;
uniform float electricity = 1.;
uniform float payphone = 0.;
uniform vec4 cruiser = vec4(.0);
uniform vec4 wake = vec4(.0);
varying vec3 point;
void vertex(){
    point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
float specular_trail(vec3 loc, vec3 view, vec2 ripple) {
    vec3 dir = loc - point;
    vec2 along = normalize(dir.xz);
    float diff = abs(dot(along, vec2(-view.z, view.x)) + ripple.x * .29);
    float trail = max(0., 1. - diff);
    float dist = length(dir.xz);
    float penumbra = max(.0, dot(normalize(dir), reflect(-view, vec3(.0, 1., .0))));
    float reach = smoothstep(-.36,.48,dot(along, -view.xz));
    float sharp = pow(trail, 27.) * (penumbra * .91 + .09);
    float soft = pow(trail, 7.) * .31;
    return reach * (sharp + soft) * (1. + ripple.y*.88) / (1. + dist * .12) + .75 / (1. + (dist * dist)*1.31);
}
// Resolve a few of the large drops at the window and beneath the yard cameras.
// Fine wavelets in the weather texture carry the rest at greater distances.
vec3 impact(vec2 location, float t) {
    vec2 cell = floor(location);
    float cycle = fract(dot(cell,vec2(.78193,.45731))*dot(cell,vec2(.0564,.1137)));
    float when = t*(.67+.53*cycle) + cycle*5.731;
    vec3 h = fract(vec3(cell,floor(when)) * vec3(.1031,.1030,.0973));
    h += dot(h,h.yxz + 33.33);
    vec3 seed = fract((h.xxy+h.yxx)*h.zyx);
    float age = fract(when);
    vec2 delta = fract(location)-(.263+.474*seed.xy);
    float radius = length(delta);
    float ridge = (radius-age*(.133+.064*seed.z))*16.;
    float wave = (1.-smoothstep(.0,1.,abs(ridge)))*(1.-age)*(.34+.66*seed.z);
    float core = (1.-smoothstep(.0,.074,radius))*(1.-smoothstep(.0,.159,age));
    return vec3((delta/max(radius,.008))*wave*(ridge+.36), wave*.37+core*.61);
}
void fragment(){
    vec3 view = normalize(CAMERA_POSITION_WORLD - point);
    float t = TIME * (.58 + .42 * rain);
    vec2 uv = point.xz;
    vec3 a = texture(weather, uv * .21 + vec2(t * .067, t * .046)).rgb;
    vec3 b = texture(weather, uv * .427 - vec2(t * .056, t * .17)).rgb;
    float wave = (texture(weather, uv * .57).b-.5) * sin(t * 7.);
    float crowns = wave + (texture(weather, uv * .612).b-.5) * cos(t * 11.);
    float motion = .45 + rain*.82;
    vec2 ripple = vec2((a.r + .83 * b.g - .9) * .84, (a.g + b.g - 1.) * 1.79) * motion + (crowns * .48);
    vec3 ring = vec3(.0);
    float near_rain = (1.-smoothstep(6.,14.,length(point-CAMERA_POSITION_WORLD)))*rain;
    if (near_rain>.001) {
        vec2 skew = mat2(vec2(.84,.54),vec2(-.54,.84))*uv + .023*(a.rg-.5);
        ring = impact(skew*2.65,t*1.87)*near_rain;
        ripple += ring.xy*.85;
    }
    // Short bow waves where the line worker wades through the car park.
    float swell = 0.;
    if (wake.w>0.) {
        vec2 offset = uv-wake.xy;
        float trail = clamp(offset.y,.0,1.);
        float d = length(offset*vec2(1.6,1.0-.63*trail));
        float surge = .5+.5*sin(d*24.-wake.z*10.+a.r*2.);
        swell = wake.w*surge*surge*(1.-smoothstep(.04,.94,d));
        ripple += swell*normalize(offset+vec2(.001))*.68;
    }
    float fresnel = pow(1. - abs(view.y), 2.);
    vec3 water = vec3(.037,.063,.077) + vec3(.077,.123,.143) * fresnel * (.64 + .32 * ripple.y + .52 * a.r);
    if (flash>.001) {
        float facing = dot(normalize(-view.xz+vec2(.001)),lightning_dir.xz);
        float sky = .32+.596*smoothstep(-.61,.87,facing);
        float streak = .374*pow(clamp(facing+.07*ripple.x,.0,1.),48.);
        water += vec3(.165,.26,.31)*flash*(sky+streak)*(1.+.28*ripple.y);
    }
    // The frame behind the flood contains reflected proxies for nearby objects.
    // Bending their silhouettes in screen space keeps a rapidly moving response
    // to wind without needing a second camera or a full scene render.
    vec2 distortion = ripple * vec2(.016,.038) * min(1., view.y*6.);
    vec3 above = texture(backdrop,clamp(SCREEN_UV+distortion,vec2(.001),vec2(.999))).rgb;
    float reflected = max(above.g,above.b);
    float mask = 1. - smoothstep(.056,.164 + flash * .18,reflected);
    water = mix(water, above * .37 + water * .29, mask*.72);
    float lamps;
    float far = .0;
    if(point.z > 7.) {
        lamps = specular_trail(vec3(-.79,3.697,16.408),view,ripple);
        lamps += .29 * specular_trail(vec3(0.,2.47,9.86),view,ripple);
    } else {
        lamps = specular_trail(vec3(-4.2, 3.75,-10.), view, ripple);
        lamps += specular_trail(vec3(-13., 3.8,3.65), view, ripple);
        far = specular_trail(vec3(10.6, 4.2, -18.0), view, ripple);
    }
    vec3 sodium = vec3(1., .56, .19) * lamps;
    vec3 mercury = vec3(.42, .72, .81) * far;
    water += (sodium * .85 + mercury * .72) * electricity * (1. - .57*mask);
    if(cruiser.z+cruiser.w>.0 && point.z< -1.) {
        float bar = specular_trail(vec3(cruiser.x-.296,1.919,cruiser.y),view,ripple);
        float headlights = specular_trail(vec3(cruiser.x+3.11,.996,cruiser.y),view,ripple);
        water += (vec3(.95,.071,.027)*cruiser.z+vec3(.038,.193,1.)*cruiser.w)*bar*.91;
        water += vec3(.97,.73,.42)*(cruiser.z+cruiser.w)*headlights*.2;
    }
    if(point.x < -3. && abs(point.z) < 6.) {
        float handset = specular_trail(vec3(-7.23,1.53,1.22),view,ripple);
        float beacon = specular_trail(vec3(-7.34,2.02,1.22),view,ripple);
        water += vec3(.27,.52,.65) * handset * .38;
        water += vec3(1.,.58,.22) * beacon * payphone;
    }
    water += ring.z * (vec3(.197,.245,.29)*(.79+flash*.88) + (sodium+mercury)*.49*electricity);
    if (point.z< -2. && point.y< -.17) {
        // Faded parking stripes are just visible through shallow water in
        // the first hour. Align the bays to the truck's parked heading.
        vec2 ground = point.xz-vec2(4.38,-8.28)-view.xz*(point.y+.61)*.74+ripple*.06;
        float cross_lot = dot(ground,vec2(.563,.827));
        float heading = dot(ground,vec2(-.827,.563));
        float strip = abs(fract(cross_lot/2.842)-.5)*2.842;
        float marking = 1.-smoothstep(.031,.065,min(strip,abs(heading+2.64)));
        float wear = smoothstep(.19,.53,a.r)*smoothstep(.22,.55,b.g);
        float grit = exp(-1.86*(point.y+.61)/max(.14,view.y));
        float bed = 1.-smoothstep(-.39,-.17,point.y);
        if (abs(cross_lot)<7.14 && abs(heading)<2.703) {
            water += vec3(.287,.262,.173)*marking*wear*grit*bed*(1.-mask*.71);
        }
    }
    // Mist skimming the surface near the tree line.
    float mist = smoothstep(13.,34.,length(uv - vec2(.0,max(.0,min(uv.y,9.))))) * (.55 + a.r*.45);
    water = mix(water,vec3(.084,.133,.157)*(1.+flash*.76),mist);
    ALBEDO = max(vec3(.0),water + vec3(.074,.136,.177)*swell + vec3(.044,.061,.07) * crowns * rain);
    ALPHA = 1.;
}
