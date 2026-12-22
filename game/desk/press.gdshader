shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

#include "res://desk/pores.gdshaderinc"
uniform sampler2D marbling : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;
uniform bool nail = false;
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
    room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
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
    vec4 micro=dermal_relief(skin,weights);
    float pore=micro.w;
    vec3 slope = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*micro.xyz*(nail?.051:.52);
    NORMAL = dry_normal(NORMAL,slope);
    vec3 fine=texture(dermis,q.xy).rgb*weights.z+texture(dermis,q.xz).rgb*weights.y+texture(dermis,q.zy).rgb*weights.x;
    vec3 vein=texture(marbling,q.xy).rgb*weights.z+texture(marbling,q.xz).rgb*weights.y+texture(marbling,q.zy).rgb*weights.x-.5;
    vec3 base=COLOR.rgb*vec3(.785,.849,.862);
    float dry=smoothstep(.012,.034,skin.y);
    float hair=fine.g*dry*smoothstep(.042,.118,skin.x);
    float height=-.000061*fine.r+.000058*vein.r+.000095*hair;
    float rough;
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
        rough=.419+.08*pore;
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
        rough=clamp(.69-.096*dry+.073*pore-.07*vein.r,.44,.84);
    }
    NORMAL=relief(NORMAL,VERTEX,height);
    ROOM_SURFACE(room_linear(clamp(base,vec3(0.),vec3(1.))),rough,0.,1.,vec3(0.))
}
