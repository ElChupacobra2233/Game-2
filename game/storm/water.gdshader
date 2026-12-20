shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.;
uniform float rain = .63;
uniform float electricity = 1.;
varying vec3 point;
void vertex(){
    point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
float specular_trail(vec3 loc, vec3 view, vec2 ripple) {
    vec3 dir = loc - point;
    vec2 along = normalize(dir.xz);
    float trail = 1.0 - abs(dot(along, vec2(-view.z, view.x)) + ripple.x * .34);
    float dist = length(dir.xz);
    float penumbra = max(.0, dot(normalize(dir), reflect(-view, vec3(.0, 1., .0))));
    float reach = clamp(dot(along, -view.xz) * 3., 0., 1.);
    float sharp = pow(max(.0, trail), 36.) * (penumbra * .91 + .09);
    return reach * sharp * (1. + ripple.y) / (1. + dist * .07) + .84 / (1. + dist * dist);
}
void fragment(){
    vec3 view = normalize(CAMERA_POSITION_WORLD - point);
    float t = TIME * (.58 + .42 * rain);
    vec2 uv = point.xz;
    vec3 a = texture(weather, uv * .21 + vec2(t * .067, t * .046)).rgb;
    vec3 b = texture(weather, uv * .427 - vec2(t * .056, t * .17)).rgb;
    float crowns = texture(weather, uv * .37).b * sin(t * 8.) + texture(weather, uv * .412).b * cos(t * 11.);
    vec2 ripple = vec2((a.r + .83 * b.g - .9) * .69, (a.g + b.g - 1.) * 1.64) + (crowns * .22);
    float fresnel = pow(1. - abs(view.y), 2.);
    vec3 water = vec3(.035,.066,.083) + vec3(.077,.13,.168) * fresnel * (.64 + .32 * ripple.y + .52 * a.r);
    water += vec3(.21,.32,.43) * flash * (1. + .29 * ripple.y);
    float lamps = specular_trail(vec3(-4.2, 3.75,-10.), view, ripple);
    lamps += specular_trail(vec3(-13., 3.8,3.65), view, ripple);
    float far = specular_trail(vec3(10.6, 4.2, -18.0), view, ripple);
    vec3 sodium = vec3(1., .56, .19) * lamps;
    vec3 mercury = vec3(.42, .72, .81) * far;
    water += (sodium * .79 + mercury * .64) * electricity;
    // The van casts a soft pool of reflected darkness.
    vec2 q = point.xz - vec2(3.9, -7.6);
    float s = sin(.56);
    float c = cos(.56);
    vec2 under = q * mat2(vec2(c,s),vec2(-s,c));
    float occlusion = smoothstep(-.48, .48, max(abs(under.x) - 1., abs(under.y) - 2.27));
    ALBEDO = water * mix(.28, 1., occlusion);
}
