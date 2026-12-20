shader_type spatial;
render_mode cull_disabled;
// Weathered steel, asphalt and concrete, with a restrained sky reflection.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){
    p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz;
    vec2 uv = vec2(p.x + p.z*.73, p.y - p.z*.31 + p.x*.27);
    vec3 age = texture(weather,uv*.237).rgb;
    vec3 grit = texture(weather,uv*1.53).rgb;
    float runoff = texture(weather,uv.yx*vec2(.059,.47)).g;
    float wear = (.61+.37*age.r+.24*grit.r)*(.79+.33*runoff);
    float up = max(0.,n.y);
    float rim = pow(max(.0,1.-abs(dot(NORMAL,VIEW))), 3.);
    float wet = .16+.61*age.r+.29*grit.g;
    vec3 painted = COLOR.rgb * wear;
    vec3 sheen = vec3(.16,.24,.286) * wet * (rim*.44+.33*up);
    ALBEDO = painted;
    ROUGHNESS = clamp(.61-.41*wet,.16,.71);
    METALLIC = .08;
    EMISSION = sheen + painted*(.126+up*.062);
    EMISSION += painted*(1.-COLOR.a)*.35;
}
