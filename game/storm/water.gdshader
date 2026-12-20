shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;
uniform float flash = 0.;
uniform float rain = .63;
uniform float electricity = 1.;
uniform float payphone = 0.;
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
    float fresnel = pow(1. - abs(view.y), 2.);
    vec3 water = vec3(.037,.063,.077) + vec3(.077,.123,.143) * fresnel * (.64 + .32 * ripple.y + .52 * a.r);
    water += vec3(.165,.26,.31) * flash * (1. + .28 * ripple.y);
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
    if(point.x < -3. && abs(point.z) < 6.) {
        float handset = specular_trail(vec3(-8.15,1.13,1.22),view,ripple);
        float beacon = specular_trail(vec3(-8.15,1.65,1.22),view,ripple);
        water += vec3(.27,.52,.65) * handset * .38;
        water += vec3(1.,.58,.22) * beacon * payphone;
    }
    // Mist skimming the surface near the tree line.
    float mist = smoothstep(13.,34.,length(uv - vec2(.0,max(.0,min(uv.y,9.))))) * (.55 + a.r*.45);
    water = mix(water,vec3(.084,.133,.157)*(1.+flash*.76),mist);
    ALBEDO = max(vec3(.0),water + vec3(.044,.061,.07) * crowns * rain);
    ALPHA = 1.;
}
