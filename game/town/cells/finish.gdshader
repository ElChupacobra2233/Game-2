shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, ambient_light_disabled;
// Everything solid in the cells. COLOR is what the tracer found: how much of the
// surroundings a point sees, and in alpha how exposed it is.
uniform vec3 tint : source_color = vec3(.5);
uniform vec3 below : source_color = vec3(.3);	// Under the chip, or the dado of a wall.
uniform float rough = .6;
uniform float metal = 0.;
uniform int kind = 0;		// 0 paint on steel, 1 block wall, 2 floor, 3 slab, 4 bare metal, 5 wool, 6 ticking, 7 plaster,
	// 8 tiles, 9 wood, 10 brick, 11 canvas, 12 print, 13 smooth things of rubber, china or glass.
uniform float wear = .5;
uniform vec3 ambient = vec3(.0040,.0046,.0058);
uniform vec3 bulb = vec3(0.);	// Colour of the two lamps, as bright as they burn now.
uniform vec3 blue = vec3(0.);
uniform sampler2D sheet : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cells_river = -9.;
varying vec3 at;
varying vec3 out_there;
varying float level;

void vertex() {
	at = VERTEX;
	out_there = NORMAL;
	level = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

vec4 lay(vec3 p, vec3 w, float size) {
	return texture(grain,p.zy/size)*w.x+texture(grain,p.xz/size)*w.y+texture(grain,p.xy/size)*w.z;
}

void fragment() {
	// The mirror under the water sees only what stands above it.
	if (CAMERA_POSITION_WORLD.y<cells_river && level<cells_river) discard;
	vec3 w = pow(abs(normalize(out_there)),vec3(6.));
	w /= w.x+w.y+w.z;
	vec4 broad = lay(at,w,2.3);
	vec4 near = lay(at+3.7,w,.42);
	float soil = 0., rise = 0., gone = 0.;
	vec3 base = tint;
	float r = rough, m = metal;
	float foot = length(fwidth(at));
	if (kind==1) {
		// Blocks of 40 by 20 cm in running bond, painted so often that the joints are only dents.
		vec2 q = vec2(w.x>.5 ? at.z : at.x,at.y+.96);
		q.x += step(.5,fract(q.y*2.5))*.2;
		vec2 cell = abs(fract(q*vec2(2.5,5.))-.5);
		vec2 away = (.5-cell)*vec2(.4,.2);
		float joint = 1.-smoothstep(.0025,.0060+foot,min(away.x,away.y));
		joint *= 1.-smoothstep(.01,.03,foot)*.5;
		rise = -joint*.0017+(near.g-.5)*.0012;
		float dado = smoothstep(-.001,.001,.115+.004*(near.r-.5)-at.y);
		base = mix(tint,below,dado);
		r = mix(rough+.12,rough-.10,dado);
		// Damp comes up through the wall, and paint lets go above it.
		float damp = smoothstep(.55,.0,at.y+.96-1.1*(broad.r-.32));
		gone = smoothstep(.52,.56,near.b*.55+broad.r*.55+damp*.30-.12);
		base = mix(base,vec3(.30,.285,.25),gone*.8);
		rise -= gone*.0008;
		soil = joint*.16+damp*.45+near.a*.12+smoothstep(.45,.75,broad.r)*.22;
	} else if (kind==2) {
		soil = .55*broad.r+.25*near.b;
		base = mix(tint,tint*.62,smoothstep(.45,.68,broad.r));
		rise = (near.g-.5)*.0005-near.b*.0008;
	} else if (kind==3) {
		// The boards it was poured on.
		float board = abs(fract(at.x/.145)-.5)*.145;
		rise = -(1.-smoothstep(.0,.004+foot,.0725-board))*.002+(near.g-.5)*.0012;
		base *= .86+.28*fract(sin(floor(at.x/.145)*91.7)*43.3);
		soil = smoothstep(.40,.85,broad.r)*.6;
	} else if (kind==0) {
		// Four coats of gray green, chipped down to the red lead and to the iron.
		float edge = 1.-COLOR.a;
		float chip = near.b*.6+near.r*.55+(1.-smoothstep(.25,.95,COLOR.a))*wear;
		gone = smoothstep(.72,.76,chip);
		float iron = smoothstep(.86,.90,chip);
		base = mix(base,mix(below,vec3(.17,.155,.14),iron),gone);
		r = mix(r,mix(.75,.38,iron),gone);
		m = mix(m,.8,iron*gone);
		rise = -gone*.0004+(near.g-.5)*.0005;
		soil = edge*.12*(1.-gone)+smoothstep(.5,.7,broad.r)*.25;
	} else if (kind==4) {
		float bright = 1.-smoothstep(.25,.9,COLOR.a);
		base = mix(tint*(.55+.5*near.r),tint*1.15,bright);
		r = mix(rough+.28*near.r+.08,rough*.8,bright);
		base = mix(base,vec3(.16,.085,.045),smoothstep(.56,.66,broad.r*.6+near.b*.35+near.r*.25-.10)*(1.-bright)*wear);
		rise = (near.g-.5)*.0003-near.a*.0002;
	} else if (kind==5) {
		vec2 q = w.x>.5 ? at.zy : (w.y>.5 ? at.xz : at.xy);
		vec3 wool = texture(grain,q/.11).rgb;
		rise = (wool.g-.5)*.0011;
		// Two woven stripes near the hem and the cotton shows where it is thin.
		base = mix(base,vec3(.055,.056,.062),smoothstep(.012,.008,abs(abs(at.y+.36)-.035)));
		base *= .62+.60*wool.g;
		// Years of hands and damp: lighter where it is worn, a brown tide line above the wet.
		base *= mix(1.,1.18,smoothstep(.45,.9,broad.g)*.6);
		base = mix(base,base*vec3(.72,.62,.50),.6*smoothstep(.35,.85,broad.r)+.5*smoothstep(.05,.0,abs(at.y-cells_river-.26-.14*(near.r-.5))));
		base = mix(base,base*.42,smoothstep(.10,-.10,at.y-cells_river-.10*(near.r-.2)));	// It drinks.
		soil = .3*broad.r;
	} else if (kind==7) {
		float dado = smoothstep(-.001,.001,1.10+.003*(near.r-.5)-at.y);
		float line = smoothstep(.022,.020,abs(at.y-1.10));
		base = mix(mix(tint,below,dado),below*.45,line);
		r = mix(rough,rough-.25,max(dado,line));
		rise = (near.g-.5)*.0009;
		vec4 vast = lay(at+1.3,w,7.1);
		soil = smoothstep(.40,.95,vast.r*.7+broad.r*.3)*.42+near.a*.12+smoothstep(.25,.0,at.y)*.4+smoothstep(2.2,2.8,at.y)*.25;
	} else if (kind==8) {
		vec2 q = at.xz/.305;
		vec2 id = floor(q);
		vec2 seam = .5-abs(fract(q)-.5);
		float joint = 1.-smoothstep(.0025,.006+foot*3.,min(seam.x,seam.y));
		float odd = fract(sin(dot(id,vec2(12.99,78.23)))*43758.5);
		base = mix(tint,below,step(.5,fract((id.x+id.y)*.5)))*(.88+.2*odd);
		base *= .86+.28*texture(grain,q*vec2(.9,.22)+odd).g;
		// Where everybody walks: from the door to the gate.
		float lane = exp(-pow((at.x-1.5)/.55,2.))*step(-3.8,at.z)+exp(-pow((at.z+4.35)/.45,2.))*step(-2.2,at.x)*step(at.x,1.9);
		soil = joint*.7+.35*broad.r+.3*near.a;
		r = rough+.30*near.r+lane*.18;
		rise = -joint*.0006+(near.g-.5)*.0002;
		// Boots have brought the rain in.
		float puddle = smoothstep(.50,.62,broad.r+.20*exp(-pow((at.z+.4)/1.1,2.)))*lane;
		r = mix(r,.10,puddle); base *= mix(1.,.6,puddle);
	} else if (kind==9) {
		vec3 q = at;
		vec2 along = w.y>.5 ? q.zx : (w.x>.5 ? q.yz : q.yx);
		float ring = texture(grain,along*vec2(6.5,.55)).g*.6+texture(grain,along*vec2(17.,1.1)+.3).g*.4;
		base = mix(tint*.62,tint*1.15,smoothstep(.25,.75,ring));
		gone = 1.-smoothstep(.25,.9,COLOR.a);
		base = mix(base,base*1.25,gone*wear);
		r = rough+.2*near.r;
		rise = (ring-.5)*.0005;
		soil = .28*broad.r+near.a*.12;
	} else if (kind==10) {
		// The bricks themselves are modelled. These are the colours of their fires.
		float odd = fract(sin(dot(floor(vec3(at.x*4.7,at.y*14.3,at.z*4.7)),vec3(12.99,78.23,37.7)))*43758.5);
		base = tint*(.62+.62*odd);
		rise = (near.g-.5)*.0007;
		r = .55;		// In the rain.
		soil = .35*broad.r;
	} else if (kind==11) {
		rise = (texture(grain,(w.y>.5 ? at.xz : w.x>.5 ? at.zy : at.xy)/.09).g-.5)*.0009;
		soil = .4*broad.r;
	} else if (kind==12) {
		vec4 page = texture(sheet,UV);
		if (page.a<.5) discard;
		base = page.rgb*tint;
	} else if (kind==13) {
		soil = .25*broad.r;
		r = rough+.12*near.r;
	} else {
		// Blue pairs of stripes across the bunk, faded, and old sweat.
		float s = abs(fract(at.z/.062)-.5)*.062;
		float edge = .0012+foot;
		float stripe = 1.-smoothstep(.0035,.0035+edge,abs(s-.010));
		base = mix(base,vec3(.12,.15,.21),stripe*.6);
		base *= mix(vec3(1.),vec3(.72,.66,.56),smoothstep(.45,.80,broad.r));
		rise = (near.g-.5)*.0008;
	}
	base *= 1.-.62*soil;
	// A hand above the river everything is dark and shines.
	float wet = kind==5 ? 0. : smoothstep(.075,.012,level-cells_river-.05*near.r);
	base *= mix(1.,.68,wet);
	r = mix(r,.16,wet*(1.-m));
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec3 rx = cross(py,NORMAL), ry = cross(NORMAL,px);
	float det = dot(px,rx);
	vec3 slope = sign(det)*(dFdx(rise)*rx+dFdy(rise)*ry);
	NORMAL = normalize(abs(det)*NORMAL-slope*mix(1.,.25,wet)*smoothstep(.006,.001,foot*.5));
	ALBEDO = base*mix(vec3(1.),COLOR.rgb,.55);
	ROUGHNESS = clamp(r,.08,1.);
	METALLIC = m;
	SPECULAR = kind==5 || kind==12 ? .12 : .5;
	// Light that has been round the room, traced by bounce.py.
	EMISSION = base*(ambient*COLOR.rgb+UV2.x*bulb+UV2.y*blue);
}
