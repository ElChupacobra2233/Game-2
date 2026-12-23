shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Four small sources, given as directions from the eye: the window at the
// end of the hall, the lantern, the desk lamp and the ceiling. The picture
// is blurred afterwards, so a highlight keeps its full strength here.
uniform vec3 coat = vec3(.200,.054,.045);
uniform float grit = .2;
uniform vec3 toward[4];
uniform vec4 power = vec4(1.);	// 1 for each at its usual strength.
uniform vec4 shine = vec4(.085,.05,.10,.05);
uniform float haze = 1.;	// How much of the grey veil this piece wears.
uniform vec3 tint = vec3(1.);	// Thin red rubber lets its colour into every glint.
uniform float wound = 0.;	// A coil: UV.x says how far a face looks out of it.
const vec3 COLOUR[4] = vec3[4](vec3(.62,.78,1.),vec3(1.,.46,.27),vec3(1.,.68,.48),vec3(1.,.62,.49));
const vec4 FALL = vec4(.50,.22,.12,.05);

float encode(float v) { return v<.0031308 ? v*12.92 : 1.055*pow(v,.4166667)-.055; }

void fragment() {
	vec3 v = normalize(VIEW);
	vec3 n = normalize(NORMAL);
	float a = grit*grit;
	// Thirty-six years of hands have taken the gloss off in fine scratches. They
	// lay a grey veil round every light.
	float worn = .19+a;
	// Whatever stands round the hall lights the side that no lamp sees.
	vec3 seen = coat*(.034+.020*n.y)+vec3(.0040,.0056,.0050);
	// Hardly any light finds its way between the turns.
	float outside = mix(1.,smoothstep(-.25,.55,UV.x),wound);
	seen *= mix(.5,1.,outside);
	for (int i=0;i<4;i++) {
		vec3 l = toward[i];
		vec3 h = normalize(l+v);
		float wrap = max(0.,(dot(n,l)+.25)/1.25);
		float nh = max(0.,dot(n,h));
		float d = nh*nh*(a*a-1.)+1.;
		float lobe = a*a/(d*d);
		float fresnel = .04+.96*pow(1.-max(0.,dot(l,h)),5.);
		float open = smoothstep(-.02,.2,dot(n,l));
		float e = nh*nh*(worn*worn-1.)+1.;
		float veil = worn*worn/(e*e);
		if (i==2) {	// Greasy fingers draw the lamp out along the grip.
			vec3 k = normalize(vec3(n.x,n.y*.30,n.z));
			float kh = max(0.,dot(k,normalize(h*vec3(1.,.30,1.))));
			float g = kh*kh*(.0036-1.)+1.;
			veil += .30*.0036/(g*g);
		}
		// Lightning is far away behind wet glass. It strikes a spark on the gloss
		// and hardly lifts the red.
		float lit = i==0 ? .82+.18*power[i] : power[i];
		float struck = i==0 ? min(power[i],2.4) : power[i];
		seen += mix(.3,1.,outside)*lit*mix(COLOUR[i],vec3(.86),.7)*coat*wrap*FALL[i]*.7;
		seen += outside*struck*COLOUR[i]*tint*fresnel*open*(.72*lobe+(i==0 ? .07 : .22)*haze*veil)*shine[i];
	}
	ALBEDO = vec3(encode(seen.r),encode(seen.g),encode(seen.b));
}
