shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

uniform sampler2D cutis : filter_linear_mipmap,repeat_enable;
uniform sampler2D marbling : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;
uniform bool nail = false;
uniform bool lit = false;
uniform bool ceiling = false;
uniform float force = 0.;
uniform float flex = 0.;
varying vec3 skin;
varying vec3 weights;
varying float tip;

void vertex() {
    skin = VERTEX;
    weights = pow(abs(NORMAL),vec3(3.));
    weights /= max(.001,dot(weights,vec3(1.)));
    // Flex through both joints as the pad separates from the cap.
    tip = (1.-smoothstep(.011,.028,skin.x))*(1.-smoothstep(.010,.015,abs(skin.z)));
    float joint = (1.-smoothstep(.023,.054,skin.x))*(1.-smoothstep(.011,.018,abs(skin.z)));
    float theta = .173*joint*flex;
    mat2 bend = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)));
    VERTEX.xy = vec2(.031,.036)+bend*(skin.xy-vec2(.031,.036));
    NORMAL.xy = bend*NORMAL.xy;
    float compression=force*tip*(1.-smoothstep(.0,.009,skin.y));
    VERTEX.xz *= (1.+.075*compression);
    VERTEX.y -= min(VERTEX.y,.00055)*compression;
}

vec3 relief(vec3 n,vec3 p,float h) {
    vec3 a = cross(dFdy(p),n);
    vec3 b = cross(n,dFdx(p));
    float v = dot(dFdx(p),a);
    vec3 slope = (dFdx(h)*a+dFdy(h)*b)*sign(v)/max(abs(v),.000000001);
    return normalize(n-slope*inversesqrt(1.+4.*dot(slope,slope)));
}

void fragment() {
    vec3 q=skin*18.32;
    vec3 q0=skin/.054;
    vec3 a=texture(cutis,q0.xy).rgb-.5;
    vec3 b=texture(cutis,q0.xz).rgb-.5;
    vec3 c=texture(cutis,q0.zy).rgb-.5;
    vec3 gradient=vec3(a.xy,.0)*weights.z+vec3(b.x,.0,b.y)*weights.y+vec3(.0,c.yx)*weights.x;
    float pore=dot(vec3(a.b,b.b,c.b),weights.zyx);
    vec3 slope = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*gradient*(nail?.051:.52);
    NORMAL = normalize(NORMAL-slope+NORMAL*dot(NORMAL,slope));
    vec3 fine=texture(dermis,q.xy).rgb*weights.z+texture(dermis,q.xz).rgb*weights.y+texture(dermis,q.zy).rgb*weights.x;
    vec3 vein=texture(marbling,q.xy).rgb*weights.z+texture(marbling,q.xz).rgb*weights.y+texture(marbling,q.zy).rgb*weights.x-.5;
    vec3 base=COLOR.rgb*vec3(.785,.849,.862);
    float dry=smoothstep(.012,.034,skin.y);
    float hair=fine.g*dry*smoothstep(.042,.118,skin.x);
    float height=-.000061*fine.r+.000058*vein.r+.000095*hair;
    if (nail) {
        float bed=smoothstep(.52,.976,abs(UV.x))*.12;
        float grain_line=.78*sin(52.*UV.x+1.87*UV.y)+.49*sin(79.*UV.x+.91*UV.y);
        base*=1.-bed;
        base+=vec3(.029,.021,.023)+.0057*grain_line+.013*pore;
        base+=vec3(.036,.067,.058)*tip*force;
        float border=smoothstep(.72,.984,abs(UV.x))*.13+.094*(1.-smoothstep(0.,.121,UV.y));
        float end=smoothstep(.82,.935,UV.y)*(1.-smoothstep(.84,.99,abs(UV.x)));
        base=base*(1.-border)+vec3(.041,.062,.058)*end;
        height=height*.12+.000009*grain_line;
        ROUGHNESS=.419+.08*pore;
        SPECULAR=.265;
    } else {
        // Broken, converging creases run across the top of the proximal joint.
        float crease=0.;
        for(int j=0;j<5;++j){
            float k=float(j)-2.;
            float d=skin.x-.031+.52*(skin.y-.044)+k*.00153;
            d+=(.00026+.000081*k)*sin(531.*skin.z+1.34*k)+19.*skin.z*skin.z;
            crease+=exp(-d*d/.000000216)*(.73-.144*abs(k));
        }
        crease*=smoothstep(.033,.045,skin.y)*(1.-smoothstep(.005,.012,abs(skin.z)));
        height-=.000177*crease;
        base+=(.047*vein.r+.023*vein.g+.055*pore);
        base*=1.-.19*fine.r-.125*crease-.36*hair;
        base*=mix(.82,1.,dry);
        base+=vec3(.038,.029,.029)*tip*force;
        ROUGHNESS=clamp(.69-.096*dry+.073*pore-.07*vein.r,.44,.84);
        SPECULAR=.296;
    }
    NORMAL=relief(NORMAL,VERTEX,height);
    float grazing=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),3.);
    vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    float dryness=clamp(.79+.89*vein.b+.49*pore-.51*fine.r,.05,1.63);
    float side=max(.0,dot(n,normalize(vec3(.852,.478,-.131))));
    float window=max(.0,dot(n,normalize(vec3(-.35,.471,-.78))));
    float overhead=max(.0,dot(ray,normalize(vec3(.24,.961,.375))));
    float edge=max(.0,dot(ray,normalize(vec3(.962,.285,.08))));
    vec3 sheen=vec3(.0);
    if (lit) {
        sheen += vec3(1.,.813,.633)*(.172*pow(edge,19.)+.223*pow(edge,72.))*dryness;
        sheen += base*vec3(.309,.233,.181)*side;
        sheen += vec3(1.,.854,.715)*(.044*pow(overhead,8.)+.074*pow(overhead,41.))*dryness;
    }
    if (ceiling) {
        sheen+=vec3(.052,.058,.069)*pow(max(.0,dot(ray,normalize(vec3(-.4,.862,-.23)))),16.)*dryness;
        sheen+=base*vec3(.081,.091,.101)*max(.0,n.y);
    }
    sheen+=vec3(.024,.036,.061)*window*(.91+.28*dryness);
    float warmth=(lit?.173:.065)+grazing*.063;
    ALBEDO=base;
    EMISSION=base*vec3(.987,.944,.891)*warmth+sheen;
}
