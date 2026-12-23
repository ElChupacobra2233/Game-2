shader_type spatial;
// Moulded fir, enamelled sashes, the blind and the ceiling tees. The parts come
// from tools/station/room_shell.py, which says what their vertices carry.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_lay.gdshaderinc"
#include "res://world/room_tide.gdshaderinc"
uniform vec2 sheet = vec2(1.6,.4);	// Metres covered by the sheet, X with the grain.
uniform bool enamelled = false;		// Steel under coats of paint. Fir otherwise.
uniform float close_up = .05;

// Top coat, the coat under it and the gloss of a clean face, by kind: sash,
// putty, slat, tee, cord and moth.
const vec4 COAT[6] = vec4[6](vec4(.262,.246,.180,.41),vec4(.222,.204,.146,.70),vec4(.330,.292,.205,.47),vec4(.300,.268,.192,.60),vec4(.235,.198,.128,.96),vec4(.112,.089,.062,.96));
const vec3 UNDER[6] = vec3[6](vec3(.066,.070,.052),vec3(.105,.090,.064),vec3(.30,.295,.28),vec3(.070,.034,.016),vec3(.12,.10,.065),vec3(.04,.03,.02));
const vec3 RUST = vec3(.092,.036,.013);
const vec3 SCALE_ = vec3(.030,.015,.009);
const vec3 DUST = vec3(.150,.134,.106);
const vec3 BARE = vec3(.205,.120,.067);		// Fir under its varnish.
// Cups, a pot with a plant and a tin of screws have stood on the window boards.
// Place, radius, and whether they left a white ring or a dark one.
const vec4 STOOD[8] = vec4[8](vec4(.620,-1.598,.041,.75),vec4(.661,-1.574,.041,.45),vec4(-.560,-1.590,.037,.65),vec4(-1.640,-1.578,.043,-.9),
		vec4(1.030,-1.592,.026,-.7),vec4(-3.556,.930,.042,.7),vec4(-3.578,.868,.042,.4),vec4(-3.548,-.630,.063,-.9));

// Where a hand has gone over the board to see out: the shoulder it swung from,
// along the board and out from the wall, its reach and half its angle.
const vec4 WIPED[3] = vec4[3](vec4(.18,.62,.505,.26),vec4(-1.38,.66,.548,.20),vec4(.70,.70,.560,.24));

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,1.,0.));
	vec3 p = room_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 px = dFdx(p), py = dFdy(p);
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec3 grain = COLOR.b<.25 ? vec3(1.,0.,0.) : COLOR.b<.75 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec3 across = room_unit(cross(g,grain),vec3(0.,1.,0.));
	float su = dot(px,grain)*dx.x+dot(py,grain)*dy.x<0. ? -1. : 1.;
	float sv = dot(px,across)*dx.y+dot(py,across)*dy.y<0. ? 1. : -1.;
	float shelter = COLOR.r, open = COLOR.g, tired = COLOR.a;
	vec4 pores = shell_grit(UV,dx,dy);
	vec4 paint = texture(surface,UV/sheet);
	vec4 shape = texture(relief,UV/sheet);
	vec2 slope = shape.rg*2.-1.;
	vec3 colour;
	float rough, metal = 0., pool = 0.;
	vec3 swell = vec3(0.);
	// Dust lies on what looks up and is left alone. It is thickest in the corners.
	float lies = UV2.y*smoothstep(.55,.93,g.y);
	if (enamelled) {
		int kind = int(UV2.x+.5);
		vec4 coat = COAT[kind];
		// Slats are dipped at the works. Everything else had a brush over it.
		float tone = (paint.r*2.-1.)*(kind==2 ? .25 : 1.);
		colour = coat.rgb*(1.+.24*tone);
		rough = coat.a+.16*(paint.a-.5);
		float rusts = kind==0 ? 1. : kind==3 ? 1.15 : kind==1 ? .35 : 0.;
		// Flakes go where the film is thin: on the arrises, and where water stands.
		float weak = .66*paint.g+.30*(1.-open)*(kind==2 ? .35 : 1.)+.40*tired+.15*tone-.03-.16*lies;
		float off = smoothstep(.80,.815+.02*fwidth(weak),weak+.05*pores.z)*(kind>3 ? 0. : 1.);
		float deep = smoothstep(.93,.96,weak+.07*pores.z);
		// Scales come off a moth's wing in a drawing of bands and one pale spot.
		if (kind==5) colour = coat.rgb*mix(.28,1.95,tired)*(1.+.22*pores.w);
		float bloom = smoothstep(.62,1.05,.62*paint.b+.62*tired*rusts+.12*(1.-open))*rusts;
		colour = mix(colour,UNDER[kind]*(1.+.2*tone),off);
		rough = mix(rough,.80,off);
		if (kind==2) metal = .55*off;
		// Rust starts under the flakes, lifts their edges and runs out over the paint.
		vec3 red = mix(RUST,SCALE_,smoothstep(.35,.75,paint.b+.25*pores.z));
		float eaten = clamp(max(deep*rusts*.9,off*smoothstep(.40,.75,bloom)),0.,1.);
		colour = mix(colour,colour*vec3(.78,.55,.36),.75*clamp(bloom,0.,1.)*(1.-eaten));
		colour = mix(colour,red,eaten);
		rough = mix(rough,.92,eaten);
		slope *= 1.+.8*eaten;
		// Putty dries out and cracks across, and smoke gets into everything.
		colour *= mix(.72,1.,smoothstep(.15,.75,shelter));
		// No duster goes in where one slat lies over the next.
		if (kind==2) colour *= mix(vec3(.26,.23,.19),vec3(1.),smoothstep(.12,.62,shelter))*(.93+.14*paint.b);
		if (kind==4) slope *= .3;
		if (kind==2) slope *= .25;
	} else {
		// Old varnish is lighter in here than under the drips of the hall.
		colour = room_linear(paint.rgb)*vec3(1.75,1.62,1.45);
		rough = paint.a;
		// Sleeves and chair backs have gone through the varnish on the arrises.
		// It goes in tongues along the grain, and hands have browned what is bare.
		vec2 along = vec2(.9,13.);
		vec4 rub = textureGrad(grit,UV*along,dx*along,dy*along)*2.-1.;
		float bared = (1.-open)*(.92+.50*tired)+.46*rub.z+.20*(shape.b-.5)+.05*pores.z;
		float worn = smoothstep(.62,.90,bared), thin = smoothstep(.25,.90,bared);
		colour *= 1.+.35*thin*(1.-worn);
		colour = mix(colour,BARE*(.52+.34*shape.b*2.+.16*rub.w),.74*worn);
		rough = mix(rough,.74,.8*worn);
		// Where water stood the varnish has gone white and the wood black.
		float grey = smoothstep(.45,.95,tired+.35*(shape.b-.5)+.10*pores.z);
		colour = mix(colour,vec3(.046,.036,.027),.70*grey);
		rough = mix(rough,.86,.8*grey);
		// Sleeves keep the front of a window board clean.
		if (UV2.x>.5) lies *= mix(.12,1.,smoothstep(.80,.97,g.y));
		if (UV2.x>.5 && g.y>.8) {
			float fine = length(vec2(length(dx),length(dy)))+.0004;
			bool west = p.x<-3.4 && p.z>-1.45;
			// Along the board, and out from the wall.
			vec2 at = west ? vec2(p.z,p.x+3.7) : vec2(p.x,p.z+1.7);
			float deep = west ? .228 : .170;
			for (int i=0; i<8; i++) {
				vec2 to = p.xz-STOOD[i].xy;
				float line = abs(length(to)-STOOD[i].z+.0010*pores.z)-.0011;
				float ring = (1.-smoothstep(0.,.0009+fine,line))*(.45+.55*smoothstep(-.6,.5,sin(atan(to.y,to.x)*2.+float(i))+.8*pores.z));
				float how = abs(STOOD[i].w)*ring;
				colour = STOOD[i].w>0. ? mix(colour,vec3(.120,.098,.074),.55*how) : colour*(1.-.72*how);
				lies *= 1.-.55*how;
			}
			// What settles here is even and grey. A cloth has been along it now and
			// then, sleeves keep the front edge clean, and there is grit in it.
			vec2 ax = west ? vec2(px.z,px.x) : vec2(px.x,px.z), ay = west ? vec2(py.z,py.x) : vec2(py.x,py.z);
			vec2 swept = vec2(1.3,11.);
			vec4 cloth = textureGrad(grit,at*swept,ax*swept,ay*swept)*2.-1.;
			vec4 bits = textureGrad(grit,at*24.,ax*24.,ay*24.)*2.-1.;
			lies *= .92+.30*cloth.z-.62*smoothstep(deep-.050,deep-.012,at.y+.020*cloth.z+.006*sin(at.x*9.));
			for (int i=0; i<3; i++) {
				vec2 to = at-WIPED[i].xy;
				float around = atan(to.x,-to.y), off = (length(to)-WIPED[i].z)/.034;
				float hand = exp(-off*off*off*off)*smoothstep(WIPED[i].w+.24,WIPED[i].w+.12,abs(around));
				lies *= 1.-.55*hand*(.75+.25*sin(length(to)*2600.+3.*cloth.w)*(1.-smoothstep(.0006,.0014,fine)));
			}
			lies *= 1.+.85*smoothstep(.45,.80,bits.w)-.55*smoothstep(.35,.75,-bits.w);
			// Rain gets in under the bead and stands there, and drips from the sash.
			float dry = at.y-(west ? .088 : .070)-.014-.012*sin(3.1*at.x+.6)*sin(7.7*at.x)-.0032*sin(37.*at.x+2.2*sin(16.3*at.x))-.0014*sin(131.*at.x+1.9*sin(53.*at.x))-.0010*cloth.z;
			pool = 1.-smoothstep(-.0010,.0010+fine,dry);
			vec2 cell = floor(at/.013);
			vec4 any = fract(sin(vec4(dot(cell,vec2(127.1,311.7)),dot(cell,vec2(269.5,183.3)),dot(cell,vec2(419.2,371.9)),dot(cell,vec2(97.3,157.9))))*43758.5453);
			vec2 to = (fract(at/.013)-.5-.5*(any.xy-.5))*.013;
			float size = .0009+.0026*any.z*any.z*any.z, there = step(any.w,.30*exp(-max(dry,0.)/.016))*(1.-smoothstep(.0009,.0020,fine));
			float drop = there*(1.-smoothstep(size-.3*fine,size+.3*fine,length(to)))*(1.-pool);
			// Water stands up to its edge with a round lip.
			float brink = (dry+.0014)/.0011;
			vec2 lip = vec2(0.,.95*exp(-brink*brink)*(1.-smoothstep(.0010,.0030,fine))*(.25+.75*smoothstep(-.5,.5,cloth.w+pores.z)));
			vec2 dome = .93*to/size;
			lip += drop*dome/sqrt(max(1.-dot(dome,dome),.10));
			swell = west ? vec3(lip.y,0.,lip.x) : vec3(lip.x,0.,lip.y);
			// A drop is clear. The dust it fell on has gone to its rim.
			lies *= 1.-.75*drop;
			colour *= mix(1.,1.45,drop);
			pool = max(pool,drop);
		}
	}
	if (!enamelled || UV2.x<1.5) {
		// Wood goes black where it has stood in water. In a groove no brush gets at the silt.
		vec3 tide = room_tide(p,length(vec2(px.y,py.y)));
		colour *= mix(vec3(1.),vec3(.70,.70,.72),tide.y);
		colour = mix(colour,SILT*(.92+.2*pores.z),min(tide.x*(.62+.5*(1.-shelter)),.85));
		rough = mix(rough,.90,max(.35*tide.y,.8*tide.x));
	}
	lies *= .86+.14*smoothstep(-.6,.7,pores.z)+.30*(1.-shelter);
	colour = mix(colour,DUST,clamp(.62*lies,0.,.85));
	rough = mix(rough,.97,clamp(1.2*lies,0.,1.));
	metal *= 1.-clamp(lies,0.,1.);
	slope *= 1.-.6*clamp(lies,0.,1.);
	if (enamelled && UV2.x<1.5) {
		// The panes sweat, and it gathers on what is under them.
		pool = smoothstep(.62,.80,tired+.22*pores.z+.20*(paint.a-.5))*smoothstep(.35,.8,g.y+.25);
	}
	if (enamelled && (p.z<-1.703 || p.x<-3.703)) pool = max(pool,g.y);
	colour *= 1.-.45*pool;
	slope *= 1.-.85*pool;
	pores.xy *= 1.-.85*pool;
	pores.w *= 1.-pool;
	rough = mix(rough,.11,pool);
	colour *= 1.+.08*pores.z;
	rough = clamp(rough+.07*pores.w,.05,1.);
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(shell_lean(g,grain*su,across*sv,slope+pores.xy*close_up,v)+swell));
	ROOM_SURFACE(colour,rough,metal,shape.a*shelter,vec3(0.))
}
