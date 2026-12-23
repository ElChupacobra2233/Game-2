shader_type spatial;
#define ROOM_OWN_VERTEX
#define ROOM_REACH .034
#include "res://desk/desk_light.gdshaderinc"

// Sheet metal, castings and glass of the task lamp and the microphone. The
// scratches and the oxide are in object space: oxide in red, polish in green,
// tool marks along and across the turn in blue and alpha.
uniform sampler2D coupon : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float metal : hint_range(0.,1.) = .67;
uniform float rough : hint_range(0.,1.) = .34;
uniform float age : hint_range(0.,2.) = 1.;
uniform float lamp_on : hint_range(0.,1.) = 0.;
uniform float press : hint_range(0.,1.) = 0.;
uniform float neck_angle = 0.;
uniform int kind = 0;
varying vec3 pos;
varying vec3 tool;
varying vec3 side;

void vertex() {
    // Unroll the spring immediately above the threaded foot onto a circular
    // arc. The capsule and grille turn as one rigid assembly past the arc.
    // These are local distances in metres from the cast base.
    if (neck_angle > .00001 && VERTEX.y > .061) {
        const float length_free = .043;
        float station = min(VERTEX.y-.061,length_free);
        float radius = length_free/neck_angle;
        float angle = neck_angle*station/length_free;
        float c = cos(angle);
        float s = sin(angle);
        mat2 turn = mat2(vec2(c,s),vec2(-s,c));
        vec2 relative = VERTEX.yz - vec2(.061+station,-.014);
        // Inner coils close very slightly while the outside of the bend
        // opens. Correct the normal with the inverse longitudinal stretch.
        if (station < length_free) {
            NORMAL.y /= 1.-relative.y/radius;
        }
        float half_s = sin(.5*angle);
        vec2 center = vec2(.061,-.014) + radius*vec2(s,2.*half_s*half_s);
        VERTEX.yz = center + turn*relative;
        NORMAL.yz = turn*NORMAL.yz;
        NORMAL = normalize(NORMAL);
    }
    pos = VERTEX;
    side = NORMAL;
    room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
    vec3 pole = abs(NORMAL.y)>.985 ? vec3(1.,0.,0.) : vec3(0.,1.,0.);
    tool = normalize(mat3(MODELVIEW_MATRIX) * cross(pole,NORMAL));
}

void fragment() {
    vec4 sheet = texture(coupon,UV);
    vec3 n = normalize(NORMAL);
    vec3 tangent = normalize(tool+.000001);
    NORMAL = normalize(n+(tangent*(sheet.b-.5)+cross(n,tangent)*(sheet.a-.5))*age*.42);
    float oxide = clamp(sheet.r*age,0.,1.);
    float fine = smoothstep(.24,1.,1.-sheet.g);
    vec3 body = mix(COLOR.rgb,COLOR.rgb*vec3(.35,.45,.44),oxide)*(.86+.29*fine);
    vec3 glow = vec3(0.);
    float gloss = clamp(rough+(sheet.g-.39)*age*.66,.14,.88);
    float solid = metal*(1.-.69*oxide);
    if (kind==1 && lamp_on>0.) {
        // White enamel a hand's width from the bulb. The globe is sixteen
        // times as bright as what it lights, so there has to be room for it
        // on the film: yellow round the bulb, amber on the way to the lip.
        vec3 shell = pos-vec3(-.212,.3198,-.0082);
        float axial = dot(shell,vec3(.249,.968,-.035));
        vec3 to = ROOM_BULB-room_position;
        float d2 = max(dot(to,to),.0016);
        vec3 face = dot(room_normal,to)<0. ? -room_normal : room_normal;
        float cosine = .25+.75*max(0.,dot(face,to)/sqrt(d2));
        float edge = mix(.16,1.,smoothstep(-.004,.052,axial))*(1.-.55*smoothstep(.069,.082,axial));
        float close = .0072/d2;
        glow = ROOM_LAMP*mix(vec3(.72,.50,.26),vec3(.72,.64,.50),edge)*room_power.x*(2.6*close*close*cosine*edge*(1.-.35*oxide));
    }
    if (kind==2) glow = press*vec3(2.4,.30,.012);
    // Thumbs keep the switch, the neck and the arm bright. The rest is dusty.
    DeskTouch marks = desk_handled(pos,side,mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX));
    float up = clamp(room_normal.y*1.25-.2,0.,1.);
    body *= 1.-.12*marks.grease*(1.-solid);
    gloss += (gloss<.42 ? .16 : -.08)*marks.grease;
    float dust = (kind==0 ? .008+.060*up*(.25+marks.dust) : .004)*age;
    DESK_SURFACE(room_linear(body),gloss,solid,1.,glow,marks,dust,.75*(1.-oxide),.06)
}
