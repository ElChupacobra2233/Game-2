shader_type spatial;
render_mode unshaded, fog_disabled;
// The outside of the station. tools/town/yard/station.py paints its stuff and
// has looked up what every place sees of the lamps, the sky and the lit windows:
// the walls keep it on two maps (UV2), all else by the corner. Rain, silt and
// the shine are added here, and the flashlight comes from storm/night.gdshaderinc.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D clap : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D clap_relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D block : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D block_relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D board : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D board_relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D light : repeat_disable, filter_linear;
uniform sampler2D sky : repeat_disable, filter_linear;
uniform sampler2D age : repeat_disable, filter_linear;
uniform float gleam = 0.;	// The loose pipe: grey paint like the handrail, rust where it has gone, and water runs down it.
uniform vec3 hangs = vec3(0.,-1.,0.);	// Which way the loose pipe hangs from its screw.

// The loose pipe before a lamp: 0 in its shadow.
float past_pipe(vec3 p, vec3 l) {
	const vec3 TOP = vec3(-1.78,2.86,8.25);
	vec3 w = p-TOP;
	vec3 c = cross(l,hangs);
	float c2 = max(dot(c,c),1e-5);
	float on_ray = dot(cross(-w,hangs),c)/c2;
	float down = dot(cross(-w,l),c)/c2;
	if (on_ray<.004 || down<0. || down>3.6) return 1.;
	float soft = .003+.012*clamp(on_ray,0.,1.);
	return smoothstep(.040-soft,.040+soft,abs(dot(w,c))/sqrt(c2));
}
varying vec3 right_;
varying vec3 up_;
varying vec4 seen_a;	// Lamps 1, 3, 4 and the one in the porch.
varying vec4 seen_b;	// Sky, lamps 0 and 2, the lit windows.
varying flat float kind;	// 0 sheet, 1 siding, 2 blocks, 3 trim, 4 pale trim, 5 glass
varying flat float mapped;
varying float metal_;
const vec3 GREEN = vec3(.118,.152,.128);	// Trim, and the lighter paint on the rest of it.
const vec3 CREAM = vec3(.72,.69,.60);
const vec3 ROOM = vec3(.210,.150,.084);		// The rooms as the panes show them (night_water.gdshader).

void vertex() {
	mapped = step(0.,UV2.x);
	kind = mapped>.5 ? floor(CUSTOM0.x*8.+.5) : floor(-UV2.x-.5);
	metal_ = mapped>.5 ? 0. : UV2.y;
	seen_a = COLOR;
	seen_b = CUSTOM0;
	NIGHT_VERTEX
	float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.;
	right_ = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.);
	up_ = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.);
	// Nobody in the rooms sees any of this: it stands outside of their windows.
	vec3 eye = CAMERA_POSITION_WORLD;
	if (abs(eye.x)<3.71 && eye.z>-1.71 && eye.z<8.02 && eye.y>-.05 && eye.y<3.) VERTEX = vec3(0.);	// One point, no faces.
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = normalize(night_face);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 coat;
	vec4 form;
	vec4 a = seen_a;
	vec4 b = seen_b;
	vec4 old = vec4(.25,.34,0.,.25);	// Dirt, wear, rust, and water that comes down tonight.
	if (mapped>.5) {
		a = textureLod(light,UV2,0.);
		b = textureLod(sky,UV2,0.);
		b.a *= b.a;
		old = textureLod(age,UV2,0.);
	}
	bool wood = kind>.5 && kind<4.5;
	if (kind<.5 || kind>4.5) { coat = textureGrad(sheet,UV,dx,dy); form = textureGrad(relief,UV,dx,dy); }
	else if (kind<1.5) { coat = textureGrad(clap,UV,dx,dy); form = textureGrad(clap_relief,UV,dx,dy); }
	else if (kind<2.5) { coat = textureGrad(block,UV,dx,dy); form = textureGrad(block_relief,UV,dx,dy); }
	else { coat = textureGrad(board,UV,dx,dy); form = textureGrad(board_relief,UV,dx,dy); }
	float open = b.r;
	float hollow = form.b;
	float rough = wood ? form.a : coat.a;
	vec3 paint = night_linear(coat.rgb);
	float metal = metal_*(1.-smoothstep(.45,.80,rough));
	float glass = step(4.5,kind);

	vec2 q = vec2(p.x+p.z*.77,p.y+p.x*.21);
	vec3 broad = texture(weather,q*.31).rgb;
	vec3 close = texture(weather,q*2.3).rgb;
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.55,.95,flat_.y);
	float beside = abs(flat_.x)>abs(flat_.z) ? p.z : p.x;
	float above = p.y-storm_state.w;

	// Paint, and what shows where it has gone.
	float bare = 0.;
	if (wood) {
		if (kind>2.5) paint *= kind>3.5 ? CREAM*2.15 : GREEN*2.1;
		if (mapped<.5) old = vec4(.16+.45*smoothstep(.45,.75,broad.g),.30+.40*(broad.r-.3)+.16*(1.-smoothstep(-.3,.9,p.y)),0.,.25+.3*close.g);
		float gone = coat.a+.95*(old.g-.5)-.74;
		bare = smoothstep(-.012,.012,gone);
		float rim = smoothstep(-.10,-.012,gone)*(1.-bare);
		vec3 under = kind>1.5 && kind<2.5 ? vec3(.225,.212,.188) : mix(vec3(.205,.180,.146),vec3(.330,.302,.256),smoothstep(.2,.9,close.r*.5+hollow*.5));
		paint = mix(paint*(1.-.12*rim),under*(.55+.5*hollow),bare);
		// The coat before the last one stands round the bare places.
		paint = mix(paint,mix(vec3(.23,.26,.235),paint,.45),smoothstep(-.055,-.030,gone)*(1.-bare)*.8);
		rough = mix(rough,.86,bare);
	}
	float runs = texture(weather,vec2(beside*2.3+p.y*.02,p.y*.09)).g*.58+texture(weather,vec2(beside*7.9,p.y*.21+.4)).r*.42;
	paint *= mix(1.,.36,clamp(old.r*(.55+.9*close.g),0.,1.))*mix(vec3(1.),vec3(1.,.95,.84),old.r);
	paint = mix(paint,vec3(.118,.058,.026),clamp(old.b*(.5+.8*close.r),0.,.85));
	paint *= mix(.82,1.10,broad.g);

	// The last high water has left its mark, in steps, and the silt below it.
	float tide = p.y-.155-.030*(broad.b-.5)-.016*(close.b-.5);
	float marks = exp(-pow(tide/.006,2.))*.8+exp(-pow((tide+.055)/.004,2.))*.5+exp(-pow((tide+.135)/.007,2.))*.65;
	float mud = (1.-smoothstep(-.10,.01,tide))*(.42+.40*close.g)+marks*(.4+.6*close.r);
	mud = max(mud,1.-smoothstep(.02,.16,above+.10*(broad.r-.5)));
	mud *= 1.-.55*glass;
	paint = mix(paint,vec3(.058,.045,.030)*(.6+.7*close.r),clamp(mud,0.,1.)*.74);
	rough = mix(rough,.80,clamp(mud,0.,1.)*.6);
	metal *= 1.-.8*clamp(mud,0.,1.);

	// Tonight's rain. Under the eaves it blows in, under the awning hardly.
	float under = step(abs(p.x),1.50)*step(p.y,2.72)*step(8.,p.z);
	float hide = smoothstep(.0,.55,(3.69-abs(p.x)/6.)-p.y);
	float rain = mix(.55,1.,storm_state.z)*(1.-.72*under)*mix(.45,1.,hide)*step(-.3,flat_.y);
	float bead = texture(weather,vec2(beside*2.7,p.y*.42+TIME*.11)).r;
	float gush = smoothstep(.18,.62,old.a*(.55+.9*runs));
	float string_ = max(smoothstep(.56,.70,runs)*.8,gush)*upright*rain*(1.-.9*under);
	float wet = clamp((.42+.45*string_+.5*level)*rain+.25*old.a,0.,1.);
	float thirst = smoothstep(.34,.80,rough)*(1.-metal);
	paint *= mix(1.,.52,wet*thirst)*mix(1.,.86,wet);
	rough = mix(rough,mix(.15,.36,thirst),wet*.85);

	// Beads where the paint still sheds water. They run together in the streams.
	float far = length(night_eye-p);
	vec2 wall = abs(flat_.y)>.8 ? p.xz : vec2(beside,p.y);
	vec4 drop = texture(drops,wall*4.+vec2(.37*floor(kind),0.));
	float beads = drop.b*(1.-thirst*.75)*(1.-.8*string_)*rain*smoothstep(-.35,.1,flat_.y)*(1.-smoothstep(2.5,7.,far))*(1.-.75*clamp(mud,0.,1.));
	beads *= smoothstep(.30,.62,close.b*.5+broad.g*.6);
	vec2 slope = form.xy*2.-1.;
	slope *= mix(1.,.55,wet*level);
	slope += vec2(broad.g-.5,(bead-.5)*.7)*.17*string_*(1.-.7*thirst);
	slope += (drop.a-.5)*vec2(.05,.04)*(1.-smoothstep(1.5,5.,far));
	vec3 n = normalize(flat_+right_*slope.x+up_*slope.y);
	vec3 side_ = abs(flat_.x)>abs(flat_.z) ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	vec3 over_ = abs(flat_.y)>.8 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 lens = (drop.rg*2.-1.)*smoothstep(.04,.22,beads);
	n = normalize(n+(side_*lens.x+over_*lens.y)*1.15);
	rough = mix(rough,.09,smoothstep(.04,.22,beads));
	rough = mix(rough,.11,string_*smoothstep(.40,.62,bead)*(1.-.6*thirst));
	paint *= 1.-.16*smoothstep(.04,.2,beads);

	// Where it stands in the flood it is soaked, black and glossy.
	float soak = 1.-smoothstep(-.012,.014,above-(.075+.09*(broad.r-.5)+.06*(runs-.5)+.05*(broad.g-.5)));
	paint *= mix(1.,.36,soak);
	rough = mix(rough,.17,soak);
	open *= mix(1.,.62,1.-smoothstep(0.,.35,above));
	// Relief thinner than a pixel spreads what it mirrors.
	vec3 nx = dFdx(n);
	vec3 ny = dFdy(n);
	rough = pow(min(1.,pow(rough,4.)+min(.22,.35*(dot(nx,nx)+dot(ny,ny)))),.25);

	float run_down = smoothstep(.46,.66,texture(weather,vec2(p.x*7.+p.z*5.,p.y*.55+TIME*.42)).r);
	if (gleam>0.) {
		vec2 skin = vec2(p.x*4.1,p.y*2.3);
		float flake = texture(weather,skin).r*.6+texture(weather,skin*3.7).b*.4;
		float rust = smoothstep(.54,.60,flake+.05*exp(-pow((p.y-1.02)/.16,2.)));
		paint = mix(vec3(.088,.090,.080)*(.7+.6*broad.g),vec3(.044,.021,.011)*(.6+.9*close.r),rust);
		metal = 0.;
		rough = mix(mix(.46,.30,run_down*wet),.80,rust);
	}
	// It stands before the boards and keeps the light off them.
	float shut = 1.;
	if (gleam<.5 && flat_.z>.5 && abs(p.x+1.78)<1.5) {
		vec3 w = p-vec3(-1.78,2.86,8.25);
		float near_ = length(w-hangs*max(0.,dot(w,hangs)));
		open *= 1.-.65*exp(-max(0.,near_-.035)/.035);
	} else shut = 0.;
	vec3 f0 = mix(vec3(.04),paint,metal);
	vec3 matt = paint*(1.-metal);
	float dent = mix(.35,1.,hollow);
	float ndv = max(abs(dot(n,v)),.04);
	vec3 flats = NIGHT_FLATS*(.40*max(0.,.15+.35*n.y+.60*n.z));
	vec3 seen = matt*((night_dome(n)+flats)*open+ROOM*(b.a*storm_state.y))*dent;
	float all[5] = {b.g,a.r,b.b,a.g,a.b};
	for (int i=0; i<5; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		share *= all[i];
		if (share*max(0.,dot(flat_,l)+.2)<.0003) continue;
		seen += night_lit(NIGHT_LAMP[i]*share,l,n,v,matt*dent,rough,f0);
	}
	vec3 came;
	vec3 l = porch_toward(p,came);
	if (shut>0.) came *= past_pipe(p,l);
	seen += night_lit(came*a.a,l,n,v,matt*dent,rough,f0);
	l = porch_jewel(p,came);
	seen += night_lit(came*a.a,l,n,v,matt*dent,rough,f0);
	seen += night_held(p,n,v,matt*dent,rough,f0)*(shut>0. ? past_pipe(p,normalize(torch_at.xyz-p)) : 1.);
	// The bulb under the awning, drawn out long on the wet tin.
	l = porch_toward(p,came);
	vec3 half_ = normalize(l+v);
	float across = dot(normalize(vec3(n.x,0.,n.z)+1e-4),normalize(vec3(half_.x,0.,half_.z)));
	seen += came*(gleam*a.a*(.03+.10*run_down)*pow(max(0.,across),20.));
	float reach;
	l = night_toward(1,p,reach);
	half_ = normalize(l+v);
	across = dot(normalize(vec3(n.x,0.,n.z)+1e-4),normalize(vec3(half_.x,0.,half_.z)));
	seen += NIGHT_LAMP[1]*(gleam*reach*(.02+.10*run_down*run_down)*pow(max(0.,across),14.));
	// What a wet face mirrors.
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,n);
	float off;
	vec3 deck = porch_deck(p,ray,rough,off);
	seen += (night_deck(ray)*(woods_open(p,ray)*open*(1.-off))+deck*step(8.,p.z))*f*dent;
	float grey = dot(seen,vec3(.27,.63,.10));
	seen = mix(vec3(grey),seen,mix(.30,1.,smoothstep(.001,.014,grey)));
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
