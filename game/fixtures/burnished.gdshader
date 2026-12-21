shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The sheet and its dirt are in object space. Distant window panes,
// ceiling tubes and the wooden work surface are reflected in room space.
uniform sampler2D coupon : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float metal : hint_range(0.,1.) = .67;
uniform float rough : hint_range(0.,1.) = .34;
uniform float age : hint_range(0.,2.) = 1.;
uniform float reflectance : hint_range(0.,1.) = .8;
uniform float lamp_on : hint_range(0.,1.) = 0.;
uniform float ceiling_on : hint_range(0.,1.) = 1.;
uniform float press : hint_range(0.,1.) = 0.;
uniform float neck_angle = 0.;
uniform bool microphone = false;
uniform int kind = 0;
uniform vec3 bulb_world;
varying vec3 location;
varying vec3 pos;
varying vec3 tool;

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
    pos=VERTEX;
    location=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 pole=abs(NORMAL.y)>.985 ? vec3(1.,0.,0.) : vec3(0.,1.,0.);
    tool=normalize(mat3(MODELVIEW_MATRIX) * cross(pole,NORMAL));
}

float band(float c, float width, float soft) {
    return 1.-smoothstep(width,width+soft,abs(c));
}

void fragment() {
    vec4 sheet=texture(coupon,UV);
    vec3 n=normalize(NORMAL);
    vec3 tangent=normalize(tool+.000001);
    n=normalize(n+(tangent*(sheet.b-.5)+cross(n,tangent)*(sheet.a-.5))*age*.64);
    NORMAL=n;
    vec3 color=COLOR.rgb;
    float oxide=clamp(sheet.r*age,0.,1.);
    float fine=smoothstep(.24,1.,1.-sheet.g);
    float bright=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
    float gloss=clamp(rough+(sheet.g-.39)*age*.66,.14,.88);
    vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n));
    float pane=smoothstep(.34,.7,-ray.z)*band(ray.y-.17,.26,.19);
    pane*=1.-.86*band(abs(ray.x)-.39,.016,.051);
    pane*=1.-.54*band(ray.y-.04,.009,.03);
    float tube=smoothstep(.34,.69,ray.y)*band(ray.z-.25,.01,.07+gloss*.16);
    float bounce=smoothstep(.08,.59,-ray.y);
    float pool=smoothstep(.79,.995,dot(ray,normalize(vec3(-.42,-.58,.45))));
    vec3 refl=vec3(.259,.388,.559)*pane + vec3(.39,.44,.54)*tube*ceiling_on;
    refl+=vec3(.473,.267,.132)*lamp_on*(.91*pool+.23*bounce);
    refl+=vec3(.15,.125,.083)*smoothstep(.84,1.,ray.x);
    // Broad amber return from the varnished table. It catches the inward
    // facing channels of the arm, and vanishes if the task lamp goes out.
    vec3 delta=bulb_world-location;
    vec3 nw=mat3(INV_VIEW_MATRIX)*n;
    float range=length(delta);
    vec3 direct=delta/max(.0001,range);
    vec3 lower=normalize(delta+vec3(-.07,-.315,.041));
    float lobe=max(0.,dot(nw,direct));
    float near_arm=smoothstep(.102,.143,range)*(1.-smoothstep(.38,.74,range));
    float hot=pow(max(0.,dot(ray,direct)),mix(51.,13.,gloss));
    float bench=pow(max(0.,dot(ray,lower)),10.);
    float diffuse=.75*lobe+.44*max(0.,dot(nw,lower));
    refl+=vec3(1.,.64,.318)*lamp_on*near_arm*(.89*diffuse+1.54*hot+2.08*bench);
    // Cold strips rake the top of the shade and warm light catches
    // on the two polished channels facing the work surface.
    float hood=1.-smoothstep(.111,.174,range);
    float ribbon=band(ray.x+.35,.024,.115)*smoothstep(.29,.84,ray.y);
    float bright_edge=band(ray.y+.48,.009,.068)*near_arm*smoothstep(.16,.72,ray.x);
    refl+=vec3(.89,.909,.98)*ribbon*hood*ceiling_on*.54;
    refl+=vec3(1.,.758,.483)*bright_edge*lamp_on*1.68;
    refl*=reflectance*(.46+bright*.94)*clamp(1.38-1.46*gloss,.12,1.);
    // The thin oxide darkens the brass in broken islands while clean
    // tool marks stay visible at a distance through mipmapped roughness.
    vec3 body=mix(color,color*vec3(.35,.45,.44),oxide);
    body*=mix(vec3(1.),vec3(.816,.789,.871),hood*metal);
    refl*=mix(vec3(1.),vec3(.851,.881,.942),hood*metal);
    ALBEDO=body*(.86+.29*fine);
    METALLIC=metal*(1.-.69*oxide);
    ROUGHNESS=gloss;
    SPECULAR=.52;
    EMISSION=refl*mix(vec3(1.),sqrt(max(vec3(.001),color)),.53)+body*.028;
    if(microphone && metal>.1) {
        // The broad cheek of the lacquered steel foot faces the oak.
        // The rounded lip and basket pick up the paper and the lamp.
        float crown=smoothstep(.034,.084,pos.y);
        float clear=smoothstep(.7632,.7752,location.y);
        float up=max(0.,nw.y);
        float low=.62*max(0.,nw.z)+.38*up;
        float rake=max(0.,dot(nw,normalize(vec3(.52,-.22,.48))));
        float rim=band(pos.y-.022,.001,.0025)*smoothstep(.042,.052,length(pos.xz));
        float line=pow(max(0.,dot(ray,direct)),10.);
        vec3 table=vec3(.162,.097,.046)*(.41*low+.48*rake+.22*bounce);
        vec3 glass=vec3(.053,.084,.114)*(.47*low+.43*pane+.32*up);
        vec3 warm=vec3(1.,.624,.306)*(.176*line+.16*rim*rake+.091*crown*diffuse);
        // Fine transverse ridges on the talk paddle wear through
        // faster than the broad flat of the cast foot.
        float cap=1.-smoothstep(.008,.012,pos.y);
        float ridges=cap*smoothstep(.42,.66,metal);
        warm+=vec3(.091,.059,.033)*ridges*up;
        float cured=clear*(.39+.57*fine)*(1.-oxide*.73);
        EMISSION+=cured*(lamp_on*(table+warm)+glass*(.31+.69*ceiling_on));
    }
    if(kind==1) {
        // The rolled lip screens the edge of the enamel. The bowl turns
        // toward the opal glass as it narrows, then meets the dark socket.
        vec3 shell=pos-vec3(-.212,.3198,-.0082);
        float axial=dot(shell,vec3(.249,.968,-.035));
        float edge=mix(.51,1.,smoothstep(.001,.012,axial));
        float socket=1.-.47*smoothstep(.069,.082,axial);
        float inner=1.-smoothstep(.066,.106,range);
        float porcelain=(.334+.431*inner+.063*lobe)*edge*socket;
        EMISSION+=lamp_on*vec3(1.,.636,.299)*porcelain*(.95+.069*fine-.29*oxide);
    }
    if(kind==2) {
        // Frosted glass. At grazing angles a warmer shell surrounds the hot core.
        float core=smoothstep(.061,.723,clamp(dot(n,VIEW),0.,1.));
        EMISSION=lamp_on*mix(vec3(.779,.437,.176),vec3(1.49,1.142,.789),core);
    }
    if(kind==3) {
        EMISSION=press*vec3(2.,.45,.055)*(1.-.4*bright);
    }
    if(kind==4) {
        vec3 p=pos-vec3(-.212,.3198,-.0082);
        float lip=band(length(p)-.102,.003,.004)*band(dot(p,vec3(.249,.968,-.035)),.002,.003);
        float half_tone=max(0.,dot(normalize(direct+mat3(INV_VIEW_MATRIX)*VIEW),nw));
        float burnish=near_arm*pow(half_tone,4.3);
        EMISSION+=lamp_on*(lip*vec3(.68,.31,.059)+burnish*vec3(.84,.54,.32));
    }
}
