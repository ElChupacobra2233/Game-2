shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

// Dimensions on the original casting are millimetres. Paint loss is
// concentrated on rolled edges and corners exposed to a child's fingers.
uniform int trim=0;
uniform bool lamp_on=true;
uniform sampler2D transfer : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 mm;
varying vec3 face;
varying vec3 world;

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
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 base=COLOR.rgb;
	float rough=.58;
	float metal=.0;
	float spec=.22;
	// Fade subpixel flecks toward the average pigment. A single roof
	// pixel can cover several chips at the normal reading distance.
	float footprint=max(length(dFdx(mm)),length(dFdy(mm)));
	float speck=mix(fleck(floor(mm*3.68)),.5,smoothstep(.13,.7,footprint));
	float grain=mix(fleck(floor(mm*vec3(.52,1.47,1.56))),.5,smoothstep(.46,1.91,footprint));
	float chip=mix(fleck(floor(mm*1.38)),.5,smoothstep(.32,1.48,footprint));
	float light=smoothstep(3.,23.,mm.y);
	float rim=pow(1.-clamp(dot(VIEW,NORMAL),.0,1.),2.);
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
			base+=vec3(.067,.071,.063)*border*(1.-loss);
			base*=mix(.76,1.,light);
			base+=vec3(.095,.106,.122)*rim;
			rough=.294+.061*speck+.035*grain+.083*loss;
			metal=mix(.06,.49,zinc);
			spec=.47;
		} else {
			base=vec3(.086,.072,.058)+vec3(.095,.097,.102)*rim;
			rough=.32;
			spec=.38;
		}
	} else if(trim==1){
		base=mix(vec3(.055,.051,.047),vec3(.137,.132,.115),base.r*32.);
		spec=.20;
		rough=.68;
	} else if(trim==2){
		base=vec3(.254,.231,.203)+base*.61;
		base*=mix(.82,1.,light);
		base+=vec3(.34,.36,.39)*rim;
		metal=.48;
		spec=.81;
		rough=.23+.15*speck;
		// Oxide on the rolled seam kills the brightest subpixel flashes.
		if(mm.y>20.){
			metal=.29;
			spec=.39;
			rough=.42+.13*chip;
		}
	} else if(trim==3){
		if(base.b>base.r){
			float glass=smoothstep(13.5,20.3,mm.y);
			float sheen=smoothstep(18.2,20.,mm.y+mm.x*.018);
			base=mix(vec3(.072,.076,.078),vec3(.147,.198,.195),glass);
			base+=vec3(.094,.105,.12)*sheen+vec3(.142,.167,.185)*rim;
			base-=vec3(.032)*step(.48,fract(mm.x*.15625))*glass;
		} else if (base.r<.15){
			base=vec3(.105,.087,.062);
		} else {
			base=mix(vec3(.61,.084,.043),vec3(.98,.577,.168),smoothstep(.04,.24,base.g));
			if (COLOR.b>.35) base=vec3(.91,.897,.866);
		}
		spec=.84;
		rough=.16;
	} else {
		vec4 type=texture(transfer,UV);
		if(type.a<.10) discard;
		base=type.rgb;
		// Screen print edges pick up the yellow underneath at a distance.
		if(UV.y<.218){
			base=mix(vec3(.594,.347,.082),base,smoothstep(.08,.49,type.a));
		}
		spec=.31;
		rough=.435;
	}
	ALBEDO=base*(.914+.101*speck+.063*grain);
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
	// Reflect the same desk shade and window band as the oak. Cast zinc
	// and glass stay glossier than the worn lettering and soft rubber.
	vec3 normal=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 ray=reflect(normalize(world-CAMERA_POSITION_WORLD),normal);
	float clarity=1.-smoothstep(.18,.57,rough);
	float lip=abs(ray.y-.28+.08*ray.x);
	float window=pow(max(0.,-ray.z),2.)*(1.-smoothstep(.08,.36,lip));
	float strip=pow(max(0.,dot(ray,normalize(vec3(-.5,.35,-.74)))),24.);
	vec3 reflected=vec3(.146,.204,.265)*(.53*window+strip);
	if(lamp_on){
		vec3 lamp=normalize(vec3(.481,1.074,-.143)-world);
		float hit=max(.0,dot(ray,lamp));
		float pool=pow(hit,22.)*.26+pow(hit,94.)*.98;
		reflected+=vec3(1.,.79,.57)*pool;
		// Warm desk surface behind the operator, seen in the glass.
		reflected+=vec3(.105,.067,.041)*smoothstep(.1,.91,ray.z)*(.47+.53*rim);
	}
	// Paper returns a broad amber band onto the lower flanks. Preserve
	// dark window gaskets and the tread under each hub.
	float upright=1.-smoothstep(.14,.94,normal.y);
	float bounce=(lamp_on ? .232 : .024)*upright*(.92-.25*light);
	float glass_band=(trim==3 && COLOR.b>COLOR.r ? .078 : .0);
	float cap=(trim==2 ? .071 : .0);
	vec3 return_light=(base*vec3(1.,.94,.87)+vec3(glass_band+cap))*bounce;
	// The broad dark band is the room and desk reflected by the panes.
	// Each pane sits at a slightly different angle in the pressed shell.
	vec3 detail=vec3(0.);
	if(trim==3 && COLOR.b>COLOR.r){
		float jambs=step(15.45,mm.x)*step(.92,face.z);
		float pane_x=mix((mm.x+36.)/6.4,(mm.x-15.79)/3.41,jambs);
		float skew=fleck(vec3(floor(pane_x),.821,1.77))-.5;
		float pane=fract(pane_x);
		float pitch=mm.y+(.23*mm.x+2.*ray.x+2.18*skew)+4.6*ray.y;
		float trim_glint=1.-smoothstep(.0,.44,abs(fract(pitch*.166)-.56));
		float side=step(.84,abs(face.z));
		float band=1.-smoothstep(.27,.92,abs(mm.y-17.41+skew*.22));
		float recess=1.-smoothstep(.22,.54,abs(pane-.5));
		float reveal=smoothstep(13.71,15.02,mm.y)*(1.-smoothstep(19.17,21.,mm.y));
		float inside=side*mix(.32,1.,recess)*mix(.42,1.,reveal);
		detail+=vec3(.102,.139,.149)*inside*(.27+.57*trim_glint+.32*skew+.21*rim);
		detail+=vec3(.098,.063,.034)*side*(.73+skew*.36);
		detail+=vec3(.122,.109,.086)*band*(.65+trim_glint*.5)*side;
		detail*=lamp_on ? 1. : .28;
	}
	// Sidewall bevel and concentric rim catch the paper beneath the bus.
	vec2 hub=vec2(mm.x-(mm.x<0. ? -22. : 29.3),mm.y-4.31);
	float radius=length(hub);
	if(abs(mm.z)>9.96 && radius<4.45){
		float rise=hub.y/max(.01,radius);
		float ring=1.-smoothstep(.08,.47,abs(radius-2.29));
		float latch=1.-smoothstep(.33,.89,radius);
		float tread=1.-smoothstep(.04,.35,abs(radius-3.78));
		float sheen=step(2.,float(trim))*(.136+.116*ring+.089*latch);
		detail+=vec3(.98,.847,.747)*(.031+sheen+tread*.033)*(.86-.42*rise)*(lamp_on ? 1. : .38);
	}
	EMISSION=reflected*clarity*(.69+.27*speck)+return_light+detail;
}
