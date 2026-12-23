shader_type spatial;
#define ROOM_OWN_VERTEX
#define DESK_PANES 2.2
#define DESK_HAZE .9
#include "res://desk/desk_light.gdshaderinc"
#include "res://desk/tap_shade.gdshaderinc"

// Moulded shells: both telephones, the terminal, their leads and the cast
// trim of the radio. The vertex carries contact in red, exposed curvature in
// green and depth in a seam in blue (inverted).
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool red = true;
uniform bool lead = false;
uniform bool computer = false;
uniform bool brown = false;
uniform bool bed = false;
uniform bool iron = false;
uniform bool rim = false;
uniform vec3 pull = vec3(.0);
uniform mat4 hand_space;
uniform float clasp = 0.;
varying vec3 fingers;
varying vec3 p;
varying vec3 wt;

void vertex() {
	p = VERTEX*4.85;
	// During the impossible lift the plug pulls only the free coils.
	// Wear coordinates remain attached to each turn of rubber.
	if (lead && red) {
		float turn = clamp((VERTEX.y-.026)/.05,0.,1.);
		VERTEX += pull*turn*turn*(3.-2.*turn);
	}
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

// Light fades where the pads of the fingers touch the handle. Distances in
// local hand space prevent a transported shadow on the cradle.
float coverage(vec3 point) {
	vec4 x = vec4(-.0271,-.0076,.0082,.0229);
	vec4 z = vec4(-.0108,-.0034,-.0071,-.0135);
	vec4 dx = point.x-x;
	vec4 dz = max(vec4(.0),point.z-z);
	vec4 gap = sqrt(dx*dx+dz*dz);
	float finger = min(min(gap.x,gap.y),min(gap.z,gap.w));
	float thumb = max(.0,length(point.xz-vec2(-.023,.007))-.0035);
	float proximity = 1.-smoothstep(.003,.018,min(thumb,finger));
	float web = 1.-smoothstep(.023,.053,abs(point.x));
	float behind = smoothstep(-.012,.012,point.y);
	float fade = 1.-smoothstep(.026,.046,length(point.yz));
	return mix(max(.588*proximity,.284*web),.687*web,behind)*fade;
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
	if (clasp>0. && dot(fingers,fingers)<.005) cavity *= 1.-clasp*coverage(fingers);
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
	rough += (enamel ? .05 : .13)*(finish.b-.42)+.24*chips+.07*rub+.13*recess+.30*film;
	// Grease has no colour of its own. It only takes the edge off a reflection.
	rough += grease*((computer || iron) ? -.10 : .10)-.045*worn;
	// Nobody has ever wiped the upright sides. They went dull with the dust.
	if (enamel && !grip) rough += .22*smoothstep(.45,.85,length(room_normal.xz));
	float dust = lead ? .010*(.4+marks.dust) : marks.dust*(.012+.085*shelf*(.40+.85*nook))*(1.-.80*worn)+.05*film*marks.dust;
	// Under the receiver the slope is never wiped. Its dust lies evenly and
	// thins out down to where the wrist rubs over the edge.
	if (enamel && red && !grip) dust += .050*smoothstep(.030,.092,at.y)*smoothstep(.15,.6,shelf)*(.75+.5*finish.b)*(1.-.6*ring);

	float height = (finish.a-.5)*(lead ? .000024 : (computer ? .00020 : .000050));
	vec3 n = relief(NORMAL,VERTEX,height);
	if (enamel) n = normalize(n+frame*desk_wave(at,.0085));
	if (grip) {
		// The two halves of the mould met here, and the flash was scraped off
		// by hand.
		float wide = .00022+.7*length(vec2(dFdx(at.z),dFdy(at.z)));
		float off = at.z/wide;
		n = normalize(n+frame[2]*off*exp(-off*off)*.13*(.65+.35*sin(at.x*71.+2.*sin(at.x*190.)))*min(1.,.0005/wide));
	}
	NORMAL = n;
	DESK_SURFACE(coat,clamp(rough,.10,.95),iron?(rim?.72:.25):.0,cavity,vec3(0.),marks,dust,(lead ? 0. : (computer ? .35 : .85)),(grip ? .16 : .11))
}
