shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Normal slopes of a stationary bead field and a second moving film.
uniform sampler2D condensation : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float rain = 0.63;
uniform float flash = 0.0;
uniform float electricity = 1.0;

varying vec2 meters;
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    meters = vec2(world.x - world.z, -world.y);
}
void fragment() {
    float t = TIME * (.36 + .64 * rain);
    vec2 uv = meters * 1.43;
    vec2 flow = vec2(uv.x, uv.y - t * .244);
    // Shear the film at a different speed in each column, keeping lines coherent.
    flow.y += .25 * sin(uv.x * 10.) + .14 * sin(uv.x * 17. + .65 * t);
    vec2 static_normal = texture(condensation, uv).rg - 0.502;
    vec2 stream_normal = texture(condensation, flow * vec2(1.3, .69)).ba - 0.502;
    vec2 coarse_normal = texture(condensation, uv * .565 - vec2(.5, t * .045)).ba - .502;
    float grit = texture(weather, meters * .64).r;
    vec2 slope = static_normal * .77 + stream_normal * rain * 1.5 + coarse_normal * .66;
    // At the sill the eye focuses through the rain. Keep very near droplets
    // soft enough that the service number remains readable through the glass.
    slope *= mix(.62,1.,smoothstep(.24,.81,distance(CAMERA_POSITION_WORLD,world)));
    float mask = min(1., length(slope) * 2.7);
    vec3 refracted = texture(view_tex, clamp(SCREEN_UV + slope * .025, vec2(.001), vec2(.999))).rgb;

    // Dim, soft strips reflected from the fluorescent fixtures above the console.
    vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
    vec3 refl = reflect(eye, abs(world.z + 1.7) < .04 ? vec3(0.,0.,1.) : vec3(1.,0.,0.));
    vec2 overhead = (world.xz + refl.xz * (2.75 - world.y) / max(.015, refl.y));
    vec2 light = min(abs(overhead - vec2(.617, .865)),abs(overhead - vec2(-1.85,2.575))) - vec2(.58,.21);
    float fixture = exp(-max(light.x, 0.)*10. - max(light.y,0.)*12.) * step(.01, refl.y);
    float rim = pow(1.-max(dot(NORMAL, VIEW), .0), 3.);
    float glint = clamp(slope.y * 2.75 + slope.x * .42, 0., 1.);
    float cold = (.30 + .29 * grit + flash * .38);
    vec3 drop = refracted * (.75 + .11*grit) + vec3(.68, .86, .96)*cold*glint;
    vec3 veil = vec3(.18, .265, .32) * (.7 + .38*grit + flash*.28);
    veil += vec3(.47, .48, .39) * fixture * electricity;
    ALBEDO = mix(veil, drop, mask);
    ALPHA = clamp(.045 + abs(grit - .46) * .136 + mask * .79 + rim * .32 + fixture*.138*electricity, 0., .93);
}
