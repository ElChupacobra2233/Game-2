shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_always;
uniform float flash = .0;
uniform bool held = false;
uniform float presence = 1.;
uniform float waterline = -.42;
varying float elevation;
varying vec3 local;
void vertex() {
    local = VERTEX;
    elevation = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
    float motion = held ? .0 : 1.;
    float cord = smoothstep(.405,.46,VERTEX.x);
    VERTEX.x += motion * cord * sin(TIME*3.2+VERTEX.y*3.) * .013;
    float hem = smoothstep(.445,.49,VERTEX.y)*(1.-smoothstep(.48,.88,VERTEX.y));
    VERTEX.x -= motion * .012 * hem * (1. + sin(TIME*4.2+VERTEX.x*3.));
}
void fragment(){
    if(elevation < waterline) discard;
    float edge = pow(1. - max(.0,dot(NORMAL,VIEW)), 2.);
    float rain = .74 + .26*sin(local.x*97.+local.y*13.);
    vec3 rim = vec3(.057,.113,.15) * edge * rain;
    if(held) rim += vec3(.047,.086,.115) * edge;
    vec3 oilskin = COLOR.rgb*((held ? .84 : .57)+flash*.67)+rim*(.27+flash*.73);
    if (held) {
        vec3 n = (INV_VIEW_MATRIX*vec4(NORMAL,.0)).xyz;
        float seam = smoothstep(.57,.99,dot(n,normalize(vec3(-.363,.941,-.147))));
        oilskin += vec3(.073,.092,.087)*seam*rain;
    }
    // The red caps of the receiver stay visible against the unlit hood.
    if (COLOR.r>.217) {
        oilskin += vec3(.075,.035,.027)*edge;
    }
    if (!held) {
        // Blown spray over dark cloth. The colour of the receiver is only
        // unmistakable in the held close view at the end of the shift.
        vec3 raincoat = mix(oilskin,vec3(dot(oilskin,vec3(.16,.52,.32))),.714);
        vec3 air = vec3(.052,.086,.115)+vec3(.073,.122,.14)*flash;
        oilskin = mix(raincoat*.74,air,.72+.12*rain);
    }
    ALBEDO = oilskin;
    ALPHA = presence;
}
