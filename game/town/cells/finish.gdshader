shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, ambient_light_disabled;
// Everything solid in the cells. COLOR is what the tracer found: how much of the
// surroundings a point sees, and in alpha how exposed it is.
#include "res://world/torch.gdshaderinc"
// What of the flashlight arrives in rooms this pale, and where its brightness bends.
const float TORCH_GAIN = 3.4;
const float TORCH_BEND = 1.3;
uniform float sky = 0.;		// Only for what stands in the open: the night on every upper edge.
varying vec3 there;
uniform vec3 tint : source_color = vec3(.5);
uniform vec3 below : source_color = vec3(.3);	// Under the chip, or the dado of a wall.
uniform float rough = .6;
uniform float metal = 0.;
uniform int kind = 0;		// 0 paint on steel, 1 block wall, 2 floor, 3 slab, 4 bare metal, 5 wool, 6 ticking, 7 plaster,
	// 8 tiles, 9 wood, 10 brick, 11 canvas, 12 print, 13 smooth things of rubber, china or glass,
	// 14 cotton braided round a wire. Its colour is in COLOR.
uniform float wear = .5;
uniform vec3 ambient = vec3(.0040,.0046,.0058);
uniform vec3 bulb = vec3(0.);	// Colour of the two lamps, as bright as they burn now.
uniform vec3 blue = vec3(0.);
uniform sampler2D sheet : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cells_river = -9.;
uniform vec3 caged = vec3(0.,-99.,0.);	// The lamp in the corridor, in the world.
varying vec3 at;
varying vec3 out_there;
varying float level;

void vertex() {
	at = VERTEX;
	out_there = NORMAL;
	there = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	level = there.y;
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
	float soil = 0., rise = 0., gone = 0., shine = 0.;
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
		rise = -joint*.0017+(near.g-.5)*.0005;
		float dado = smoothstep(-.001,.001,.115+.004*(near.r-.5)-at.y);
		base = mix(tint,below,dado);
		r = mix(rough+.12,rough-.10,dado);
		// Damp comes up through the wall, and paint lets go above it.
		float damp = smoothstep(.55,.0,at.y+.96-1.1*(broad.r-.32));
		// Few and large, at the joints and over the damp, never the same twice.
		vec4 far_off = lay(at.zxy*1.13+11.3,w.zxy,5.3);
		gone = smoothstep(.60,.63,near.b*.42+broad.g*.40+far_off.r*.34+damp*.26+joint*.05-.18);
		base = mix(base,vec3(.30,.285,.25),gone*.8);
		rise -= gone*.0008;
		soil = joint*.16+damp*.45+near.a*.12+smoothstep(.45,.75,broad.r)*.22;
	} else if (kind==2) {
		soil = .22*broad.r+.18*near.b+.30*(1.-COLOR.g);
		base = tint*(.86+.16*near.r)*mix(1.,.84,smoothstep(.35,.80,broad.r));
		rise = (near.g-.5)*.0012-near.b*.0008;
	} else if (kind==3) {
		// The boards it was poured on.
		float board = abs(fract(at.x/.145)-.5)*.145;
		rise = -(1.-smoothstep(.0,.004+foot,.0725-board))*.002+(near.g-.5)*.0012;
		base *= .95+.10*fract(sin(floor(at.x/.145)*91.7)*43.3);
		// Water has come through a few seams, dried, and come again: a pale middle, a brown rim.
		vec4 vast = lay(at.zyx+5.1,w.zyx,6.1);
		float leak = vast.r*.75+broad.r*.25;
		float rim = smoothstep(.50,.545,leak)*(1.-smoothstep(.545,.60,leak));
		base = mix(base,base*vec3(.62,.47,.30),rim*.45+smoothstep(.55,.62,leak)*.16);
		soil = .10*broad.g+(1.-COLOR.g)*.35;
	} else if (kind==0) {
		// Four coats of gray green, chipped to the gray primer and to iron that has rusted for years.
		float edge = 1.-COLOR.a;
		float chip = near.b*.6+near.r*.55+(1.-smoothstep(.25,.95,COLOR.a))*wear;
		gone = smoothstep(.755,.785,chip);
		float iron = smoothstep(.785,.83,chip);
		vec3 rust = mix(vec3(.055,.028,.016),vec3(.13,.066,.034),near.g);
		base = mix(base,mix(vec3(.20,.20,.19),rust,iron),gone);
		r = mix(r,mix(.80,.92,iron),gone);
		// What runs down from it: the same noise, drawn out along the bar.
		vec2 run = vec2((w.x>w.z ? at.z : at.x)*2.1,at.y*.16);
		float stain = smoothstep(.56,.80,texture(grain,run*2.3).r)*(1.-gone)*(1.-w.y);
		base = mix(base,base*vec3(.56,.40,.27),stain*.62*smoothstep(.30,.42,wear));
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
		// Plain gray wool. The threads are only there for somebody with his nose in it.
		vec2 yarn = sin(vec2(q.x+q.y,q.x-q.y)*2100.)*(1.-smoothstep(.0004,.0012,foot));
		rise = (yarn.x*yarn.y)*.00008+(texture(grain,q/.31).g-.5)*.0005+(texture(grain,q/.055).g-.5)*.0011;
		base *= 1.+.10*yarn.x*yarn.y;
		// Felted by thirty years of washing: lighter lint, dark thin places, a tide line.
		vec4 felt = texture(grain,q/.055), felt2 = texture(grain,q/.19+.4);
		base *= (.62+.38*felt.g+.36*felt2.r)*(.80+.40*broad.r);
		float tide = at.y-cells_river-.24-.16*(broad.g-.3);
		base *= 1.-.34*smoothstep(.02,-.10,tide)-.22*smoothstep(.018,.0,abs(tide));
		base = mix(base,base*.42,smoothstep(.10,-.10,at.y-cells_river-.10*(near.r-.2)));	// It drinks.
		soil = 0.;
	} else if (kind==7) {
		float dado = smoothstep(-.001,.001,1.10+.003*(near.r-.5)-at.y);
		float line = smoothstep(.022,.020,abs(at.y-1.10));
		base = mix(mix(tint,below,dado),below*.45,line);
		r = mix(rough,rough-.25,max(dado,line));
		rise = (near.g-.5)*.0009;
		vec4 vast = lay(at+1.3,w,7.1);
		soil = smoothstep(.30,1.05,vast.r*.7+broad.r*.3)*.20+(1.-COLOR.g)*.22+near.a*.10+smoothstep(.25,.0,at.y)*.4+smoothstep(2.2,2.8,at.y)*.25;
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
		soil = joint*.7+.14*broad.r+.18*near.a+(1.-COLOR.g)*.25;
		r = rough+.30*near.r+lane*.18;
		rise = -joint*.0006+(near.g-.5)*.0002;
		// Boots have brought the rain in.
		float puddle = smoothstep(.46,.70,broad.r+.20*exp(-pow((at.z+.4)/1.1,2.)))*lane;
		r = mix(r,.10,puddle); base *= mix(1.,.80,puddle);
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
		// The puddle on the doorstep (cell "oil" of outside_prints.py) holds the lamp.
		float pool = step(.9,w.y)*step(.9,at.z)*step(1856./2048.,UV.x)*step(.53,UV.y)*step(UV.y,.72);
		r = mix(r,.14,pool);
		shine = pool;
		rise = pool*near.r*.0010;
	} else if (kind==13) {
		soil = .25*broad.r;
		r = rough+.12*near.r;
	} else if (kind==14) {
		vec4 fine = lay(at,w,.040);
		vec4 dots = lay(at+1.7,w,.013);
		// The braid runs both ways. From further off it is only dull.
		vec2 q = w.x>.5 ? at.zy : (w.y>.5 ? at.xz : at.xy);
		vec2 yarn = sin(vec2(q.x+q.y,q.x-q.y)*5200.);
		float weave = yarn.x*yarn.y*(1.-smoothstep(.00012,.0004,foot));
		base = COLOR.rgb*(1.+.30*weave)*(.75+.5*dots.g);
		float worn = smoothstep(.50,.72,fine.r*.6+dots.b*.5);
		base = mix(base,below,.18+.45*worn);		// Dust and old wax.
		r = rough;
		rise = weave*.00010+(dots.r-.5)*.00012;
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
	SPECULAR = shine>0. ? .5 : kind==5 || kind==12 || kind==14 ? .12 : .5;
	// Light that has been round the room, traced by bounce.py.
	vec3 up = normalize(out_there);
	// Metal upstairs keeps a rim of the night, so that keys and lock can be found.
	vec3 night_ = ambient*(kind==0 || kind==4 ? 1.+3.5*step(-5.4,at.z)*smoothstep(.9,.2,abs(dot(NORMAL,VIEW))) : 1.);
	EMISSION = base*(night_*COLOR.rgb+UV2.x*bulb+UV2.y*blue+torch_return(there,up)*min(TORCH_GAIN,1.)*COLOR.rgb
		+sky*(max(up.y,0.)+(kind==9 ? .10+.55*smoothstep(1.75,2.06,at.y)*smoothstep(.2,.7,broad.r+near.r*.4) : 0.))*vec3(.55,.70,1.));
}

// Lambert and GGX for every lamp. Only the flashlight brings a beam of its own.
// The pipe along the corridor stands close to its wall, so a shadow map draws its edge
// like a saw. It is a straight round bar: how far from its middle does the light pass?
float past_the_pipe(vec3 from) {
	vec2 bar = caged.xy+vec2(-.63,-.80);
	vec2 to = from.xy-there.xy;
	float along = clamp(dot(bar-there.xy,to)/max(dot(to,to),1e-4),0.,1.);
	float off = length(there.xy+to*along-bar);
	float soft = .004+.10*length(bar-there.xy);
	float z = mix(there.z,from.z,along)-caged.z;
	return mix(1.,smoothstep(.0305-soft*.5,.0305+soft,off),step(abs(z+1.2),3.8)*step(.02,along));
}

void light() {
	vec3 falls = LIGHT_COLOR*ATTENUATION/PI;
	if (torch_is(SPECULAR_AMOUNT)) {
		falls = mix(vec3(.75),TORCH_COLOUR,.80)/TORCH_COLOUR*torch_falling(there)*torch_shade(there,ATTENUATION)*TORCH_GAIN;
		if (kind==1) falls *= past_the_pipe(torch_at.xyz);
		falls /= 1.+TORCH_BEND*max(falls.r,falls.g);
	}
	// The cage of the lamp in the corridor: five wires crossed under the glass, two rings.
	// Drawn into the shadow map they threw stairs on every wall. The glass is wide, so
	// their shadows are soft from the start.
	if (abs(SPECULAR_AMOUNT-1.44)<.03) {
		vec3 to = there-caged;
		float flat_ = length(to.xz)+1e-4;
		float turn_ = atan(to.z,to.x)*10./(2.*PI);
		float side_ = abs(fract(turn_+.5)-.5)*(2.*PI/10.)*flat_/length(to);
		float tilt = atan(to.y,flat_);
		float wire = 1.-smoothstep(.012,.060,side_);
		wire = max(wire,1.-smoothstep(.012,.055,abs(tilt-.80)));
		wire = max(wire,1.-smoothstep(.012,.055,abs(tilt-.30)));
		falls *= 1.-.58*wire*smoothstep(.10,.25,length(to));
		if (kind==1) falls *= past_the_pipe(caged);
		// Behind the bars the blanket hangs in the shade of its own upper edge.
		if (kind==5 && at.x>-.69) falls *= .15;
	}
	float nl = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += falls*nl;
	vec3 h = normalize(VIEW+LIGHT);
	float nh = max(dot(NORMAL,h),0.), nv = max(dot(NORMAL,VIEW),1e-3), vh = max(dot(VIEW,h),0.);
	float a = max(ROUGHNESS*ROUGHNESS,.004);
	float d = nh*nh*(a*a-1.)+1.;
	float k = a*.5;
	float shine = min(a*a/(d*d)*.25/((nl*(1.-k)+k)*(nv*(1.-k)+k)),40.);
	vec3 f0 = mix(vec3(kind==5 || kind==12 ? .008 : .04),ALBEDO,METALLIC);
	SPECULAR_LIGHT += falls*nl*shine*(f0+(1.-f0)*pow(1.-vh,5.));
}
