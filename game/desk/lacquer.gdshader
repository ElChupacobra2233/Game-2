shader_type spatial;
#define ROOM_OWN_VERTEX
// The window lies along a handset in one long streak. The dull sides of a set
// show less of it, and the hundred rims of a coil next to nothing, or it would
// have a pale outline drawn round it.
uniform bool lead = false;
varying float panes;
#define DESK_PANES panes
#define DESK_VEIL (lead ? 0. : .45)
#define DESK_HAZE .9
#define DESK_WET
#define DESK_SATIN .32
#include "res://desk/desk_light.gdshaderinc"
#include "res://desk/tap_shade.gdshaderinc"
#include "res://desk/hand_shade.gdshaderinc"
#include "res://desk/lamp_beside.gdshaderinc"

// Moulded shells: both telephones, the terminal, their leads and the cast
// trim of the radio. The vertex carries contact in red, exposed curvature in
// green and depth in a seam in blue (inverted).
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool red = true;
uniform bool computer = false;
uniform bool brown = false;
uniform bool bed = false;
uniform bool iron = false;
uniform bool rim = false;
uniform vec3 pull = vec3(.0);
uniform float clasp = 0.;
// 1 while the receiver is up in the hand. What the cradle hid from the room at
// rest, the caps and the hollow side of the handle, lies open then.
uniform float aloft : hint_range(0.,1.) = 0.;
// How wet somebody's fingers have left the grip: 1 for all five, and at a third
// of it there is one print that has not dried.
uniform float wet : hint_range(0.,1.) = 0.;
varying vec3 fingers;
varying vec3 p;
varying vec3 wt;

void vertex() {
	p = VERTEX*4.85;
	// During the impossible lift the plug pulls only the free coils. UV.x is
	// the way along the cord, so every turn moves as a whole and stays round.
	// Wear coordinates remain attached to each turn of rubber.
	if (lead && red) VERTEX += pull*smoothstep(.55,1.,UV.x);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	fingers = vec3(1.);
	if (clasp>0.) { fingers=(hand_space*vec4(room_position,1.)).xyz; }
	wt = pow(abs(NORMAL),vec3(6.));
	wt /= max(.001,dot(wt,vec3(1.)));
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	return normalize(max(abs(det),.000000001)*n-gradient);
}

float switch_shadow(vec2 point) {
	vec2 pitch = red ? vec2(.024,.0242) : vec2(.034,.026);
	vec2 cell = round(point/pitch+vec2(.0,.5))-vec2(.0,.5);
	vec2 key = point - pitch*clamp(cell,vec2(-1.,-1.5),vec2(1.,1.5));
	vec2 extent = red ? vec2(.0099,.00965) : vec2(.01495,.01148);
	vec2 inner = abs(key)-extent+vec2(.0012);
	float d = length(max(inner,vec2(.0)))+min(max(inner.x,inner.y),.0)-.0012;
	// A slit as wide as a thumb nail is thick, then the plate opens up as it
	// gets away from the wall of the cap, which stands a centimetre high.
	float slit = smoothstep(.0001,.0007+fwidth(d),d);
	float open = max(d,0.)*inversesqrt(d*d+.00003);
	return mix(.16,1.,slit)*mix(.62,1.,open);
}

// The hand came from the far side: its fingers went over the crown and closed on
// the near face. x runs along the grip, y round it from the crown, in metres.
// Middle and half size of the pads, then of what the joint above them touched.
const vec4 PADS[5] = vec4[5](vec4(-.0228,.0236,.0061,.0112),vec4(-.0030,.0288,.0065,.0122),
	vec4(.0160,.0270,.0063,.0118),vec4(.0338,.0204,.0054,.0097),vec4(-.0545,.0040,.0120,.0074));
const vec4 JOINTS[5] = vec4[5](vec4(-.0252,.0022,.0050,.0074),vec4(-.0052,.0046,.0054,.0086),
	vec4(.0150,.0040,.0052,.0080),vec4(.0338,.0008,.0042,.0060),vec4(-.0740,.0066,.0066,.0052));
// Where it has run together. Place, radius, and the finger it belongs to.
const vec4 BEADS[10] = vec4[10](vec4(-.0030,.0428,.0021,1.),vec4(-.0052,.0412,.0015,1.),vec4(-.0011,.0407,.0012,1.),
	vec4(-.0034,.0396,.0018,1.),vec4(.0174,.0392,.0018,2.),vec4(.0149,.0383,.0013,2.),vec4(.0177,.0466,.0015,2.),
	vec4(-.0238,.0352,.0014,0.),vec4(.0352,.0300,.0012,3.),vec4(-.0432,.0092,.0013,4.));

float speck(vec2 at) {
	at = fract(at*vec2(.1031,.1130));
	at += dot(at,at.yx+33.33);
	return fract((at.x+at.y)*at.x*13.17);
}

float blot(vec2 at) {
	vec2 cell = floor(at);
	vec2 k = at-cell;
	k = k*k*(3.-2.*k);
	return mix(mix(speck(cell),speck(cell+vec2(1.,0.)),k.x),mix(speck(cell+vec2(0.,1.)),speck(cell+1.),k.x),k.y);
}

float left_wet(int finger) {
	return smoothstep(finger==1 ? .02 : .5,finger==1 ? .2 : .9,wet);
}

// How much of a place the hand had wetted.
float touched(vec2 at) {
	float most = 0.;
	for (int i=0; i<5; i++) {
		float pad = 1.-smoothstep(.78,1.12,length((at-PADS[i].xy)/PADS[i].zw));
		float joint = .62*(1.-smoothstep(.55,1.10,length((at-JOINTS[i].xy)/JOINTS[i].zw)));
		most = max(most,left_wet(i)*max(pad,joint));
	}
	return most;
}

// Skin leaves a broken film that draws itself together into drops. xy is the
// lean of the water, z how much of the pixel it covers.
vec3 fingermarks(vec2 at, float pixel) {
	vec2 lean = vec2(0.);
	float water = 0.;
	float rag = blot(at*460.);
	float fine = blot(at*1150.+7.);
	for (int i=0; i<5; i++) {
		vec2 q = (at-PADS[i].xy)/PADS[i].zw;
		q.y -= .10;
		float out_here = length(q)+.46*(rag-.5)+.16*(fine-.5);
		float edge = .02+pixel*.8/PADS[i].z;
		float film = left_wet(i)*(1.-smoothstep(.90-edge,.90+edge,out_here));
		// It stands up a little where it ends.
		float brink = (out_here-.81)/(.075+edge);
		lean += q/max(length(q),.05)*film*exp(-brink*brink)*.40;
		water = max(water,film);
	}
	lean += (vec2(blot(at*520.+3.),blot(at*520.+19.))-.5)*.16*water;
	float skin = water;
	float size = .0034;
	for (int i=0; i<2; i++) {
		vec2 cell = floor(at/size);
		float a = speck(cell+float(i)*31.);
		float b = speck(cell+float(i)*31.+5.7);
		float c = speck(cell+float(i)*31.+11.3);
		float radius = size*mix(.16,.46,a*a);
		vec2 middle = (cell+.5+(vec2(b,c)-.5)*(1.-2.*radius/size))*size;
		float here = step(fract(a*7.31+b*3.17),touched(middle)*.62)*(1.-skin);
		vec2 q = (at-middle)/radius;
		q.y *= q.y<0. ? .86 : 1.10;	// Heavier below.
		float edge = pixel*.7/radius;
		here *= 1.-smoothstep(1.-edge,1.+edge,length(q));
		lean = mix(lean,q,here);
		water = max(water,here);
		size *= .60;
	}
	// The big ones have run into each other and share one skin.
	float swell = 0.;
	vec2 slope = vec2(0.);
	for (int i=0; i<10; i++) {
		vec2 q = (at-BEADS[i].xy)/BEADS[i].z;
		q.y *= q.y<0. ? .74 : 1.10;
		float dome = left_wet(int(BEADS[i].w+.5))*max(0.,1.-dot(q,q)*.72);
		swell += dome;
		slope += q*step(.0001,dome);
	}
	float bead = smoothstep(.18,.40,swell);
	lean = mix(lean,slope*.95,bead);
	return vec3(lean,max(water,bead));
}

void fragment() {
	vec4 finish = texture(wear,p.xy)*wt.z+texture(wear,p.xz)*wt.y+texture(wear,p.zy)*wt.x;
	bool enamel = !(iron || computer || lead);
	bool grip = enamel && UV.y>.99;
	float worn = grip ? UV.x : .0;
	vec3 at = p*.20618557;
	mat3 frame = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	// Marks ride with the telephone. On a coil they would only shimmer.
	DeskTouch marks = desk_handled(at,wt,frame);
	vec4 form = clamp(COLOR,0.,1.);		// Past a rim it runs on beyond that.
	if (grip) form.r = mix(form.r,max(form.r,.92),aloft);
	float curve = form.g;
	float ring = 0.;
	if (bed) {
		// The broad cap is triangulated from the return. Work out the bevel
		// here, or the whole plate would come out as polished as its edge.
		vec2 span = red ? vec2(.066,.0665) : vec2(.0625,.0615);
		vec2 point = UV+vec2(.0,red?.0115:.013);
		float arc = length(max(vec2(.0),abs(point)-span))-(red?.008:.006);
		curve = mix(.138,curve,smoothstep(-.0036,-.00061,arc));
		// No cloth gets between the switches, so a grey film stays there.
		vec2 key = abs(UV)-(red ? vec2(.0355,.0480) : vec2(.0500,.0520));
		ring = 1.-smoothstep(-.004,.010,max(key.x,key.y)+.006*(finish.g-.5));
	}
	float recess = 1.-form.b;
	float well = bed ? switch_shadow(UV) : 1.;
	float cavity = mix(1.,form.r,.55)*well*mix(1.,.62,smoothstep(.1,.8,recess));
	if (clasp>0. && dot(fingers,fingers)<.011) {
		mat3 turn = mat3(hand_space);
		vec3 n = normalize(turn*room_normal);
		vec2 hand = hand_cover(fingers,n,normalize(turn*reflect(-(INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz,normalize(room_normal))));
		cavity *= mix(1.,hand.x*(1.-.62*hand.y),clasp*(1.-smoothstep(.0085,.011,dot(fingers,fingers))));
	}
	cavity *= tap_shade(room_position);

	vec3 coat = red ? vec3(.136,.0172,.0117) : vec3(.455,.365,.235);
	if (computer) coat = brown ? vec3(.125,.085,.045) : vec3(.36,.285,.175);
	if (lead) coat = red ? vec3(.116,.0146,.0102) : vec3(.36,.245,.125);
	if (iron) coat = rim ? vec3(.36,.30,.20) : vec3(.055,.047,.038);
	// Moulded colour is even. Ageing, not paint, gives it slow drifts.
	coat *= (enamel && red) ? .90+.20*finish.g : .80+.42*finish.g;

	// The skin wears through first on outer edges and at the foot.
	float foot = grip ? .0 : 1.-smoothstep(.765,.79,room_position.y);
	float exposure = finish.r+.12*curve+(red?.06:.03)*foot-.09*worn;
	float chips = lead ? 0. : smoothstep(.57,.67,exposure);
	float rub = lead ? 0. : smoothstep(.42,.62,exposure);
	vec3 bare = red ? vec3(.26,.105,.075) : vec3(.30,.215,.125);
	if (iron) bare = vec3(.34,.27,.17);
	coat = mix(coat,bare,(red ? .28 : .50)*chips+.06*rub);
	// Dirt stays in the seams, lint and skin settle on what faces up.
	float seam = smoothstep(.12,.9,recess);
	coat *= mix(vec3(1.),vec3(.40,.32,.25),seam*.80);
	vec3 up = grip ? normalize(MODEL_MATRIX[1].xyz) : vec3(0.,1.,0.);
	float shelf = clamp(dot(room_normal,up)*1.3-.25,0.,1.);
	float nook = clamp(1.-form.r,0.,1.);
	// Palms keep the handle clean and greasy. Nobody wipes behind the hook.
	float grease = marks.grease*(grip ? .55+.65*worn : .85);
	float film = clamp(.50*ring*(.45+.55*finish.b)+.30*seam+.38*nook*shelf,0.,.7);
	coat = mix(coat,red?vec3(.095,.040,.028):vec3(.235,.185,.125),film*(enamel?.45:.30));

	float rough = lead ? .27 : (red ? .175 : .235);
	if (computer) rough = brown ? .48 : .43;
	if (iron) rough = rim ? .28 : .40;
	rough += (enamel ? .05 : .13)*(finish.b-.42)+(red ? .10 : .24)*chips+.07*rub+.13*recess+.30*film;
	// Grease has no colour of its own. It only takes the edge off a reflection.
	rough += grease*((computer || iron) ? -.10 : .10)-.045*worn;
	// Nobody has ever wiped the upright sides. They went dull with the dust.
	// The slope has been wiped so often that it shows a light, but not its edge.
	if (enamel && !grip) rough += mix(red ? .10 : .04,red ? .32 : .22,smoothstep(.45,.85,length(room_normal.xz)));
	float dust = lead ? .010*(.4+marks.dust) : marks.dust*(.012+(red ? .055 : .085)*shelf*(.40+.85*nook))*(1.-.80*worn)+.05*film*marks.dust;
	// Under the receiver the slope is never wiped. Its dust lies evenly and
	// thins out down to where the wrist rubs over the edge.
	if (enamel && red && !grip) dust += .050*smoothstep(.030,.092,at.y)*smoothstep(.15,.6,shelf)*(.75+.5*finish.b)*(1.-.6*ring);

	float height = (finish.a-.5)*(lead ? .000024 : (computer ? .00020 : (grip ? .000040 : .000018)));
	vec3 n = relief(NORMAL,VERTEX,height);
	if (enamel) n = normalize(n+frame*desk_wave(at,.0085));
	desk_wet = 0.;
	panes = lead ? .45 : (grip ? 2.2 : 1.);
	if (grip) {
		// The mesh lies turned the way the telephone does.
		vec2 turn = red ? vec2(.8069,.5907) : vec2(.6593,-.7519);
		vec3 own = vec3(at.x*turn.x+at.z*turn.y,at.y,at.z*turn.x-at.x*turn.y);
		vec3 along = frame*vec3(turn.x,0.,turn.y);
		vec3 near = frame*vec3(-turn.y,0.,turn.x);
		float bend = smoothstep(.018,.091,abs(own.x));
		float rise = own.y-.024+.030*own.x*own.x*74.316+.012*bend*bend;
		// The two halves of the mould met at the widest place, and the flash was
		// scraped off by hand.
		float wide = .00022+.7*length(vec2(dFdx(rise),dFdy(rise)));
		float off = rise/wide;
		n = normalize(n+frame[1]*off*exp(-off*off)*.13*(.65+.35*sin(own.x*71.+2.*sin(own.x*190.)))*min(1.,.0005/wide)*step(abs(own.x),.09));
		if (wet>0. && red) {
			float round_it = atan(own.z/.022,rise/.016)*.0197;
			float pixel = length(vec2(length(dFdx(at)),length(dFdy(at))))*.7071;
			vec3 water = fingermarks(vec2(own.x,round_it),pixel);
			vec3 down = normalize(cross(along,n));
			n = normalize(n+along*water.x+down*water.y);
			// Under water the plastic is clean, darker and as bright as glass.
			desk_wet = water.z;
			coat *= 1.-.30*water.z;
			rough = mix(rough,.055,water.z);
			dust *= 1.-water.z;
			marks.grease *= 1.-water.z;
			marks.lines *= 1.-water.z;
		}
	}
	// The sides look down on lit wood all night. The dye lies deep enough to
	// give even that back in red.
	// A bevel shows the lamp in the lamp's own colour.
	float dye = red && enamel && !grip ? smoothstep(.45,.85,length(room_normal.xz))*(1.-smoothstep(.12,.40,curve)) : 0.;
	coat *= mix(vec3(1.),vec3(1.05,.45,1.6),dye);
	// In the hand it hangs beside the lamp: a soft sheen where that would be seen in it.
	vec3 lamplit = vec3(0.);
	if (beside>0. && aloft>0. && enamel) {
		mat3 out_ = mat3(INV_VIEW_MATRIX);
		vec3 way = out_*n, eye = out_*VIEW, right = INV_VIEW_MATRIX[0].xyz;
		vec3 lamp = normalize(normalize(BESIDE_SHADE-room_position)-.55*right);
		float seen = max(dot(reflect(-eye,way),lamp),0.);
		float slant = .04+.96*pow(1.-clamp(dot(way,eye),0.,1.),5.);
		lamplit = aloft*cavity*(coat*beside_light(room_position,way,way,right)
				+beside_on(room_position)*BESIDE_GLOW*slant*(1.1*pow(seen,7.)+3.*pow(seen,40.)));
	}
	NORMAL = n;
	DESK_SURFACE(coat,clamp(rough,desk_wet>.5 ? .055 : .10,.95),iron?(rim?.72:.25):.75*dye,cavity,lamplit,marks,dust,(lead ? 0. : (computer ? .35 : .85)),(grip ? .16 : .11))
}
