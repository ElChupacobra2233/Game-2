shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// Dimensions on the original casting are millimetres. Paint loss is
// concentrated on rolled edges and corners exposed to a child's fingers.
uniform int trim=0;
uniform sampler2D transfer : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 mm;
varying vec3 face;

float fleck(vec3 cell) {
	vec3 p=fract(cell*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

// Wear breaks into connected islands where the roof rolls down to
// the window moulding. Wrap one field over the top and flanks.
float wear(vec2 p){
	vec2 q=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	float a=mix(fleck(vec3(q,8.3)),fleck(vec3(q+vec2(1.,0.),8.3)),f.x);
	float b=mix(fleck(vec3(q+vec2(0.,1.),8.3)),fleck(vec3(q+vec2(1.),8.3)),f.x);
	return mix(a,b,f.y);
}

void vertex(){
	mm=VERTEX*1000.;
	face=NORMAL;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment(){
	vec3 base=COLOR.rgb;
	float rough=.58;
	float metal=.0;
	// Fade subpixel flecks toward the average pigment. A single roof
	// pixel can cover several chips at the normal reading distance.
	float footprint=max(length(dFdx(mm)),length(dFdy(mm)));
	float speck=mix(fleck(floor(mm*3.68)),.5,smoothstep(.13,.7,footprint));
	float grain=mix(fleck(floor(mm*vec3(.52,1.47,1.56))),.5,smoothstep(.46,1.91,footprint));
	float chip=mix(fleck(floor(mm*1.38)),.5,smoothstep(.32,1.48,footprint));
	if(trim==0){
		if(base.r>.20){
			float yellow=smoothstep(.134,.60,base.g);
			base=mix(vec3(.686,.402,.108),vec3(.839,.619,.232),yellow);
			float border=smoothstep(.088,.44,max(abs(face.x*face.y),abs(face.z*face.y)));
			float rail=smoothstep(6.95,9.1,abs(mm.z))*smoothstep(19.3,22.8,mm.y);
			float end=smoothstep(33.2,36.8,abs(mm.x));
			float edge=max(border,max(rail,.79*end));
			float scuff=wear(vec2(mm.x*.395,.612*mm.z+.314*mm.y));
			float nick=grain*.17+speck*.13+chip*.21+scuff*.49+.222*edge;
			float loss=smoothstep(.817,.939,nick);
			float zinc=smoothstep(.864,.952,nick);
			base+=vec3(.063,.071,.053)*(scuff-.5);
			base=mix(base,vec3(.327,.193,.074),loss);
			base=mix(base,vec3(.72,.68,.595),zinc);
			float abrasion=pow(abs(sin(mm.x*.17+mm.z*3.1+mm.y*9.4)),18.)*edge;
			base=mix(base,vec3(.886,.784,.549),abrasion*.21);
			base+=vec3(.047,.049,.041)*border*(1.-loss);
			rough=.294+.061*speck+.035*grain+.083*loss;
			metal=mix(.06,.49,zinc);
		} else {
			base=vec3(.086,.072,.058);
			rough=.32;
		}
	} else if(trim==1){
		base=mix(vec3(.055,.051,.047),vec3(.137,.132,.115),base.r*32.);
		rough=.68;
	} else if(trim==2){
		base=vec3(.254,.231,.203)+base*.61;
		metal=.72;
		rough=.23+.15*speck;
		// Oxide on the rolled seam kills the brightest subpixel flashes.
		if(mm.y>20.){
			metal=.29;
			rough=.42+.13*chip;
		}
	} else if(trim==3){
		if(base.b>base.r){
			// Painted-on panes, each pressed at a slightly different angle.
			float skew=fleck(vec3(floor((mm.x+36.)/6.4),.821,1.77))-.5;
			base=vec3(.085,.098,.098)*(1.+.5*skew);
			NORMAL=normalize(NORMAL+vec3(skew*.05,.03*skew,0.));
		} else if (base.r<.15){
			base=vec3(.105,.087,.062);
		} else {
			base=mix(vec3(.61,.084,.043),vec3(.98,.577,.168),smoothstep(.04,.24,base.g));
			if (COLOR.b>.35) base=vec3(.91,.897,.866);
		}
		rough=.16;
	} else {
		vec4 type=texture(transfer,UV);
		if(type.a<.10) discard;
		base=type.rgb;
		// Screen print edges pick up the yellow underneath at a distance.
		if(UV.y<.218){
			base=mix(vec3(.594,.347,.082),base,smoothstep(.08,.49,type.a));
		}
		rough=.435;
	}
	// The tyres sit deep in their arches and the floor pan faces the paper.
	float cavity=mix(.55,1.,smoothstep(1.5,9.,mm.y));
	ROOM_SURFACE(room_linear(clamp(base*(.914+.101*speck+.063*grain),vec3(0.),vec3(1.))),rough,metal,cavity,vec3(0.))
}
