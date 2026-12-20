shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 neck_axis = vec3(0.,1.,0.);
uniform bool plaid=true;
uniform bool under_glass=false;
uniform float cover=0.;
uniform float neck_lift = 0.;
uniform float hand_side = 0.;
uniform vec4 bend = vec4(0.);
varying vec3 p;
void vertex() {
	p = vec3(VERTEX.x,VERTEX.y,-VERTEX.z);
	if (hand_side != 0.) {
		// A continuous arc through each knuckle keeps fingernails on
		// the skin. The very base of the thumb and palm stay at rest.
		float x = p.x*hand_side;
		float flex = mix(bend.x,bend.y,smoothstep(-.024,-.014,x));
		flex = mix(flex,bend.z,smoothstep(-.006,.004,x));
		flex = mix(flex,bend.w,smoothstep(.013,.024,x));
		float span = mix(.075,.059,smoothstep(.013,.025,x));
		float key = max(0.,(p.z-.088)/span)*smoothstep(-.049,-.039,x);
		float angle = -flex*smoothstep(.0,.8,key);
		vec2 cs = vec2(cos(angle),sin(angle));
		vec2 delta = VERTEX.yz-vec2(.011,-.088);
		VERTEX.yz = vec2(.011,-.088)+vec2(dot(delta,vec2(cs.x,-cs.y)),dot(delta,cs.yx));
		NORMAL.yz = vec2(dot(NORMAL.yz,vec2(cs.x,-cs.y)),dot(NORMAL.yz,cs.yx));
	} else if (p.y>.558 && floor(UV.x)==3.) {
		// Blend the throat up from the still collar. The tilt follows
		// the skull while the axial turn stretches the surface gently.
		float mix_at = smoothstep(.559,.654,p.y);
		vec3 delta = (neck_axis-vec3(0.,1.,0.))*(p.y-.582);
		delta.y += neck_lift-dot(VERTEX.xz-vec2(0.,-.055),neck_axis.xz);
		VERTEX += delta*mix_at;
		NORMAL.y -= dot(NORMAL.xz,neck_axis.xz)*mix_at;
		NORMAL = normalize(NORMAL);
	}
}
float shade(vec2 center, vec2 scale) {
	vec2 q = (vec2(abs(p.x),p.y)-center)/scale;
	return exp(-dot(q,q));
}
void fragment() {
	vec2 flat_uv = vec2(p.x+p.z*.61,p.y+p.z*.32);
	vec3 fibers = texture(grain,flat_uv*3.8).rgb;
	// Each triangle has one finish. The integral part identifies the cloth
	// or skin, the fractional part stores the metallic response.
	int fabric = int(floor(UV.x));
	float roughness = UV.y;
	vec3 color = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		color = mix(pow((color+.055)/1.055,vec3(2.4)),color/12.92,lessThanEqual(color,vec3(.04045)));
	}
	float gloss = .22;
	METALLIC = 0.;
	float surface = roughness;
	if(plaid && fabric==0 && COLOR.g>.12 && COLOR.g<.285 && COLOR.b>COLOR.r) {
		// A brushed check breaks across the shoulder blades. Keep the
		// turned collar and the seam above the yoke free of the pattern.
		vec2 check_uv=vec2(p.x+.164*p.z,p.y+.238*p.z);
		check_uv+=.0033*sin(vec2(32.,42.)*p.y+vec2(p.x*18.,p.z*93.));
		vec2 square=abs(fract(check_uv*15.4)-.5);
		float warp=smoothstep(.14,.177,square.x);
		float weft=smoothstep(.132,.177,square.y);
		float stitch=1.-smoothstep(.018,.058,min(abs(square.x-.337),abs(square.y-.337)));
		float selvedge=1.-smoothstep(.015,.046,min(abs(square.x-.073),abs(square.y-.073)));
		float down=texture(grain,check_uv*19.4).g;
		vec3 band=vec3(.24,.222,.176)*stitch;
		float relief=under_glass ? .51 : 1.;
		color*=mix(.924,.452+.529*(warp+weft),relief);
		color+=band*(.323*relief);
		color*=vec3(1.55,1.02,.809)*(.71+.43*down+.17*fibers.g-.23*selvedge);
		if(under_glass) {
			// No strobing high-contrast check under a two-line interlace.
			// Catch the amber spill at the yoke, cut by hair at the nape.
			float shadow=shade(vec2(.015,.519),vec2(.131,.109));
			color*=.84-.355*shadow;
		}
		surface=.966;
		gloss=.088;
	} else if(under_glass && plaid && fabric==0) {
		// Shirt edge folded underneath the heavy collar.
		color*=.602-.213*shade(vec2(.049,.571),vec2(.081,.053));
		gloss=.084;
	} else if(fabric==1) {
		float r = atan(p.x,p.z+.013);
		float hair = texture(grain,vec2(r*.41+p.y*.87+.028*fibers.g,p.y*1.86)).r;
		color *= .36 + 1.12*hair + .11*fibers.r;
		surface = .73+.2*hair;
		gloss = .078;
	} else if(fabric==2 || fabric==3) {
		float pores = texture(grain,flat_uv*8.9).g;
		float mottling = texture(grain,flat_uv*1.74).g;
		color *= vec3(.924,.967,1.01)*(.627+.194*pores+.34*mottling+.149*fibers.g);
		color = mix(color,vec3(.174,.153,.127),.133);
		if(fabric==2) {
			float front = smoothstep(.016,.055,p.z);
			float bone = shade(vec2(.031,.135),vec2(.029,.021));
			float socket = shade(vec2(.032,.13),vec2(.023,.013));
			float fold = shade(vec2(.047,.078),vec2(.014,.023));
			float lip = shade(vec2(.005,.063),vec2(.028,.01));
			float hollow = shade(vec2(.037,.09),vec2(.021,.041));
			float brow = shade(vec2(.034,.153),vec2(.033,.007));
			float hairline = smoothstep(.139,.208,p.y);
			float under = 1.-smoothstep(.022,.069,p.y);
			float trench = shade(vec2(.021+.004*sin(p.y*77.),.094),vec2(.004,.027));
			float lid = .119+1.8*(abs(p.x)-.03)*(abs(p.x)-.03)+.001*sin(111.*p.x);
			float fatigue = shade(vec2(.032,lid),vec2(.021,.007));
			float tear = shade(vec2(.019+.002*sin(96.*p.y+49.*p.x),.116),vec2(.003,.012));
			float flush = shade(vec2(.047,.098),vec2(.023,.013));
			float dark = (.547*bone+.428*socket+.183*fold+.171*lip+.224*hollow+.235*brow+.144*trench);
			float ridge = shade(vec2(.009,.09+.16*abs(p.x)),vec2(.007,.0035));
			float lids = shade(vec2(.033,.14+.0014*sin(p.x*66.)),vec2(.015,.0029));
			dark += .33*ridge-lids*(.062+.068*mottling);
			float streak = shade(vec2(.036+.002*sin(p.y*110.+p.x*62.),.107),vec2(.006,.023));
			dark += streak*(.064+.186*mottling);
			dark += (.19*fatigue+.17*tear)*(.51+.99*mottling);
			color *= 1.-front*clamp(dark*(.933+.149*mottling),.0,.935);
			color *= 1.-.71*hairline-.45*under;
			color *= mix(vec3(1.),vec3(.75,.73,.85),(bone+.54*fatigue)*front);
			color *= mix(vec3(1.),vec3(1.,.902,.879),flush*front);
		} else {
			float under = smoothstep(.543,.638,p.y+.0037*sin(p.x*61.));
			float base = (1.-smoothstep(.57,.601,p.y))*step(.518,p.y);
			float tendon = shade(vec2(.021+.27*(p.y-.563),.599),vec2(.005,.053));
			color *= 1.-.668*under-.214*base-.134*tendon;
		}
		surface = .83 + .08*pores;
		gloss = .092;
	} else if(fabric==4) {
		float grain_y = texture(grain,flat_uv*10.6).r;
		color *= .63+.47*grain_y+.23*fibers.r;
		surface = max(.57,roughness-.15*fibers.r+.08*grain_y);
		gloss = .24;
	} else if(fabric==5) {
		float crease = texture(grain,p.xy*vec2(21.,2.4)).g;
		color = mix(color,vec3(.166,.149,.112),.21)*(.49+.29*fibers.g+.39*crease);
		surface = .79+.11*crease;
		gloss = .121;
	} else if(fabric==6) {
		METALLIC = clamp((fract(UV.x)-.125)*2.,0.,1.);
		gloss = .50;
	} else if(fabric==8) {
		// Rubbed vinyl. The top edge has polished under many hands.
		float surface_wear=smoothstep(.919,.987,p.y+.023*(fibers.g-.5));
		float grain_y=texture(grain,flat_uv*9.8).r;
		color*=.718+.29*fibers.g+.18*grain_y+.143*surface_wear;
		surface=clamp(.411+.151*grain_y-.194*surface_wear,.196,.65);
		gloss=.415+.285*surface_wear;
	} else if(fabric==7) {
		// Clouded sclera, a dark limbus and deep dilated pupils. Only
		// the reflected highlights have their own light response.
		vec2 off = vec2(abs(p.x)-.0314,p.y-.1294-.00056*sign(p.x));
		float r = length(off);
		float iris = 1.-smoothstep(.0059,.00658,r);
		float pupil = 1.-smoothstep(.0038,.00414,r);
		float ring = smoothstep(.00506,.00596,r);
		float rim = smoothstep(.001,.006,abs(off.y));
		color = mix(vec3(.245,.256,.231),vec3(.133,.172,.161)*(.62+.71*fibers.r-.48*ring),iris);
		color = mix(color,vec3(.022,.028,.029),pupil);
		color *= 1.-.44*rim-.19*smoothstep(.006,.015,abs(off.x));
		surface = .31;
		gloss = .41;
	} else {
		float wear = texture(grain,flat_uv*1.3).g;
		color *= (.46 + .47*wear+.54*fibers.b);
		surface = min(1.,roughness+.043*fibers.g);
	}
	if(under_glass) {
		if(fabric==2) {
			float brim=smoothstep(.058,.133,p.y+.015*fibers.g);
			float brow=shade(vec2(.047,.129),vec2(.07,.031));
			color*=mix(.812,.39,cover)*(1.-.345*brim)*(1.-.324*brow);
			gloss*=.64-.317*cover;
		} else if(fabric==7) {
			color*=.34-.21*cover;
			gloss*=.25;
		} else if(fabric==3 && p.y>.52) {
			color*=1.-.37*cover;
		}
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = max(color,vec3(.0001));
	ROUGHNESS = surface;
	SPECULAR = gloss;
}
