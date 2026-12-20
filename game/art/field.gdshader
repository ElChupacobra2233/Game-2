shader_type spatial;
render_mode cull_disabled;
#include "res://desk/pencil/contact.gdshaderinc"

uniform sampler2D stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(.87843,.86667,.92941);
uniform vec3 hand_tip;
uniform bool hand_active;
uniform vec3 bus_feet;
uniform float lift;
uniform float heading;
varying vec3 world;
varying vec3 local;

void vertex() {
    local = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

// Broad contact from the body and two narrow bands at the axles. The area
// gets softer and lighter as the miniature is lifted to clear the folds.
float bus_shade(vec3 d) {
    d.xz=mat2(vec2(cos(heading),sin(heading)),vec2(-sin(heading),cos(heading)))*d.xz;
    vec2 body = vec2(d.x-.003, d.z) / (vec2(.033, .011) + lift * .42);
    float deck = exp(-dot(body,body));
    vec2 axle = vec2(abs(d.x-.0035)-.0256, abs(d.z)-.0087);
    axle /= vec2(.004,.0048)+lift*.56;
    float wheels = exp(-dot(axle,axle));
    return max(.14,1.-(.74*deck+.66*wheels)*exp(-lift*65.));
}

void fragment() {
    vec3 base = texture(stock, UV).rgb * tint * COLOR.rgb;
    vec3 d = local - bus_feet;
    if (abs(d.x)<.094 && abs(d.z)<.064) base *= bus_shade(d);
    if (hand_active) base *= map_hand_contact(world,hand_tip);
    ALBEDO = base;
    SPECULAR=.14;
    ROUGHNESS=.88;
}
