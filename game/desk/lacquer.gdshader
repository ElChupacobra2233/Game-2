shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://desk/tap_shade.gdshaderinc"

// Moulded shells: both telephones, the terminal, their leads and the cast
// trim of the radio. The vertex carries contact in red, exposed curvature in
// green and depth in a seam in blue (inverted).
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D polish : filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 extent = red ? vec2(.0097,.00945) : vec2(.01495,.01148);
	vec2 offset = key+vec2(.00104,-.00093);
	vec2 inner = abs(offset)-extent+vec2(.00132);
	float d = length(max(inner,vec2(.0)))+min(max(inner.x,inner.y),.0)-.00132;
	if (red) { return .326+.674*smoothstep(-.00053,.0053,d); }
	return .597+.403*smoothstep(-.001,.0042,d);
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
	// A cloth runs obliquely across the receiver, so short threads continue
	// from the bezel over its rounded edge. The film rides with the telephone.
	vec2 cloth = vec2(p.x+.569*p.y,p.z-.611*p.y)*1.1085;
	vec4 marks = enamel ? texture(polish,cloth) : vec4(.0,.0,.4,.55);
	vec4 form = clamp(COLOR,0.,1.);		// Past a rim it runs on beyond that.
	float curve = form.g;
	if (bed) {
		// The broad cap is triangulated from the return. Work out the bevel
		// here, or the whole plate would come out as polished as its edge.
		vec2 span = red ? vec2(.066,.0665) : vec2(.0625,.0615);
		vec2 point = UV+vec2(.0,red?.0115:.013);
		float arc = length(max(vec2(.0),abs(point)-span))-(red?.008:.006);
		curve = mix(.138,curve,smoothstep(-.0036,-.00061,arc));
	}
	float recess = 1.-form.b;
	float well = bed ? switch_shadow(UV) : 1.;
	float cavity = mix(1.,form.r,.55)*well*mix(1.,.62,smoothstep(.1,.8,recess));
	if (clasp>0. && dot(fingers,fingers)<.005) cavity *= 1.-clasp*coverage(fingers);
	cavity *= tap_shade(room_position);

	vec3 coat = red ? vec3(.235,.0165,.0105) : vec3(.455,.365,.235);
	if (computer) coat = brown ? vec3(.125,.085,.045) : vec3(.36,.285,.175);
	if (lead) coat = red ? vec3(.165,.0095,.0075) : vec3(.36,.245,.125);
	if (iron) coat = rim ? vec3(.36,.30,.20) : vec3(.055,.047,.038);
	// Moulded colour is even. Ageing, not paint, gives it slow drifts.
	coat *= .80+.42*finish.g;

	// The clear skin wears through first on outer edges and at the foot.
	float foot = grip ? .0 : 1.-smoothstep(.765,.79,room_position.y);
	float exposure = finish.r+.12*curve+(red?.06:.03)*foot+marks.g*.12-.09*worn;
	float chips = lead ? 0. : smoothstep(.55,.66,exposure);
	float rub = lead ? 0. : smoothstep(.42,.62,exposure);
	vec3 bare = red ? vec3(.30,.105,.065) : vec3(.30,.215,.125);
	if (iron) bare = vec3(.34,.27,.17);
	coat = mix(coat,bare,.62*chips+.10*rub);
	// Dirt stays in the seams, lint and skin settle on what faces up.
	coat *= mix(vec3(1.),vec3(.42,.34,.27),smoothstep(.12,.9,recess)*.75);
	float shelf = clamp((grip ? dot(room_normal,normalize(MODEL_MATRIX[1].xyz)) : room_normal.y)*1.3-.1,0.,1.);
	float film = clamp(marks.r*(.10+.52*shelf)*(1.-.75*worn)*(1.+.8*recess),.0,.5);
	coat = mix(coat,red?vec3(.30,.215,.155):vec3(.25,.195,.13),film*.42);

	float rough = lead ? .30 : (red ? .235 : .29);
	if (computer) rough = brown ? .50 : .46;
	if (iron) rough = rim ? .30 : .42;
	rough += .13*(finish.b-.42)+.24*chips+.07*rub+.16*recess+.22*film;
	if (enamel) rough += .16*marks.g+.15*(marks.b-.375)-.05*worn;
	float height = (finish.a-.5)*(lead ? .000024 : (computer ? .00020 : .000085));
	if (enamel) height += (marks.a-.55)*.00007;
	NORMAL = relief(NORMAL,VERTEX,height);
	ROOM_SURFACE(coat,clamp(rough,.12,.95),iron?(rim?.72:.25):.0,cavity,vec3(0.))
}
