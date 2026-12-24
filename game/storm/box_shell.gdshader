shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The coin telephone on the west lot. tools/storm/box_0188.py has traced its tube
// and the sodium lamp behind it into a picture (UV2); this adds what depends on
// the eye: the panel in wet aluminium and in the floor, rain on the outside, the
// amber lamp on the roof.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_light.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D light : repeat_disable, filter_linear;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap_anisotropic;	// car_rain.py
uniform float ringing = 0.;
uniform float answer = 0.;	// The two white lamps of the line test.
uniform float ajar = 0.;	// The door leaves the place it was traced in.
uniform bool cleared = false;	// In the new night nobody has left a cup here.
uniform bool loose = false;	// The handset was never traced.
const float MOST = .60;
const float FAR = .012;
varying vec3 right_;
varying vec3 up_;
varying flat float kind;	// 0 plain, 1 sign, 2 panel, 3 amber, 4 lamp
varying float metal_;
varying flat float twin;	// The box on its head, for the flood to break up.

void vertex() {
	kind = floor(CUSTOM0.x*4.+.5);
	metal_ = CUSTOM0.y;
	NIGHT_VERTEX
	float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.;
	twin = step(over,0.);
	right_ = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.);
	up_ = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.);
}

// One lamp of the yard in a wet face.
vec3 street(int i, vec3 p, vec3 n, vec3 v, float rough, vec3 f0) {
	float share;
	vec3 l = night_toward(i,p,share);
	float ndl = dot(n,l);
	if (ndl<=0. || share<=0.) return vec3(0.);
	float a = max(rough*rough,.004);
	float ndv = max(abs(dot(n,v)),.04);
	vec3 h = normalize(l+v);
	float ndh = max(0.,dot(n,h));
	float d = ndh*ndh*(a*a-1.)+1.;
	float k = a*.5;
	float shape = a*a/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
	return min(NIGHT_LAMP[i]*(f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.))*(shape*share*ndl),vec3(14.));
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	if (cleared && length(p.xz-vec2(-8.065,1.488))<.044 && p.y>.4405 && p.y<.53) discard;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = NIGHT_NORMAL;
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float rough = coat.a;
	float metal = metal_;
	vec2 slope = form.xy*2.-1.;
	vec3 n = normalize(flat_+right_*slope.x+up_*slope.y);
	float open = COLOR.a*form.b;
	// Between the panes it is dry, but for the floor and the breath on things.
	vec3 middle = (BOX_LOW+BOX_HIGH)*.5;
	vec3 past = abs(p-middle)-(BOX_HIGH-BOX_LOW)*.5;
	float into = max(past.x,max(past.y,past.z));
	bool inside = into<-.03 || into<.035 && dot(flat_,middle-p)>0.;
	float under = p.y-storm_state.w;

	vec4 traced = loose ? vec4(0.) : texture(light,UV2);
	vec3 tube = traced.rgb*traced.rgb*MOST*BOX_COLD*box_deep(p.y);
	float street_ = traced.a*traced.a*FAR;
	vec3 bounce = BOX_COLD*.012*smoothstep(-.6,1.6,p.y);
	// Her eyes get used to it once she stands in there. No window looks from here.
	float hers = 1.+2.6*smoothstep(3.2,1.2,distance(CAMERA_POSITION_WORLD,vec3(-7.6,1.1,1.22)));
	tube *= hers;
	bounce *= hers;
	if (loose) {
		tube = box_matt(p,n)+bounce;
	} else {
		tube *= clamp(1.+1.5*dot(n-flat_,normalize(BOX_PANEL-p)),.35,1.8);
		if (ajar>0.) {
			vec3 turned = (box_matt(p,n)+bounce*.5)*form.b;
			tube = mix(tube,turned,ajar);
			street_ *= 1.-ajar;
		}
	}
	// The ringer stands behind the edge of the roof: only its own foot and cage see
	// it. A wire thinner than a pixel shows all its sides at once.
	vec3 across = dFdx(night_face);
	vec3 down = dFdy(night_face);
	float slight = smoothstep(.3,1.5,.5*(dot(across,across)+dot(down,down)));
	vec3 way = normalize(BOX_RINGER-p);
	float along = dot(v,way);
	float struck = mix(max(0.,dot(n,way)),max(0.,.25+along*(.39+.145*along)),slight);
	vec3 ring = min(box_ring(p,way),vec3(5.,2.1,.29))*(struck*ringing*smoothstep(1.862,1.880,p.y));

	// The two lamps for the line test lie on either side of that foot and burn upwards.
	if (answer>0. && p.y>1.862) {
		for (int i=0; i<2; i++) {
			vec3 to = vec3(-7.39,1.875,i==0 ? .842 : 1.598)-p;
			float d = length(to);
			float side_ = mix(max(0.,dot(n,to)/d),.35,slight);
			ring += vec3(.93,.97,1.)*(answer*.30*side_*clamp(.04-to.y/d,0.,1.)/(d*d));
		}
	}

	// Rain on the outside: drops up close, a film where it runs.
	float wet = inside ? .10 : 1.;
	bool lies = abs(flat_.y)>.7;
	vec2 q = lies ? p.xz : (abs(flat_.x)>abs(flat_.z) ? p.zy : p.xy);
	vec4 rain = texture(drops,q*2.);
	float near = 1.-smoothstep(.9,2.6,length(fwidth(q))*1024.);
	float strings = rain.a*(lies ? 0. : 1.)*mix(.35,1.,storm_state.z);
	float cover = clamp(rain.b+strings,0.,1.)*wet;
	vec2 tilt = (rain.rg*2.-1.)*near*wet;
	vec3 side = lies ? vec3(1.,0.,0.) : (abs(flat_.x)>abs(flat_.z) ? vec3(0.,0.,1.) : vec3(1.,0.,0.));
	vec3 skin = normalize(n+side*tilt.x+(lies ? vec3(0.,0.,1.) : vec3(0.,1.,0.))*tilt.y);
	if (lies && flat_.y>0. && !inside) rough = mix(rough,.10,.85);
	rough = mix(rough,.12,max(cover*.8,form.a*.8));
	paint *= mix(1.,.72,(1.-metal)*smoothstep(.45,.75,coat.a)*wet);
	// Silt where the flood has stood, black where it stands now.
	vec3 broad = texture(weather,(p.xz+p.yy*vec2(.3,1.7))*.53).rgb;
	float silt = 1.-smoothstep(.02,.20,under+.16*(broad.r-.55));
	float soak = 1.-smoothstep(-.012,.014,under-(.075+.10*(broad.r-.5)+.05*(broad.g-.5)));
	paint = mix(paint,vec3(.034,.027,.0185),silt*.72)*mix(1.,.38,soak);
	metal *= 1.-.7*silt;
	rough = mix(mix(rough,.36,silt*.6),.17,soak);

	// An edge narrower than a pixel spreads what it mirrors.
	vec3 dx = dFdx(skin);
	vec3 dy = dFdy(skin);
	rough = pow(min(1.,pow(rough,4.)+min(.20,.35*(dot(dx,dx)+dot(dy,dy)))),.25);

	// Aluminium that has stood out in the rain since 1961 is half chalk.
	float chalk = inside || loose ? 0. : metal;
	vec3 f0 = mix(vec3(.04),paint*(1.+1.1*chalk),metal);
	vec3 matt = paint*(1.-metal*.86+chalk*.86);
	vec3 seen = matt*(tube+ring+NIGHT_LAMP[1]*(street_*storm_state.y)+night_dome(n)*(open*(inside ? .55 : 1.)));
	float ndv = max(abs(dot(skin,v)),.05);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,skin);
	if (inside || loose) {
		// The panel, the lit wall behind the telephone, and three dark panes.
		float back = smoothstep(-.1,.5,-ray.x);
		vec3 around = mix(night_deck(ray)*woods_open(p,ray)*.7,BOX_COLD*.0125,back)*(1.-.4*max(0.,-ray.y));
		seen += (box_mirror(p,ray,rough)+around)*f*form.b;
	} else {
		seen += (night_deck(ray)*woods_open(p,ray)*smoothstep(0.,.5,open)+box_mirror(p,ray,rough)*box_open(p))*f;
		float lit = loose ? 1. : clamp(street_*400.,0.,1.);
		seen += street(1,p,skin,v,rough,f0)*lit;
		seen += ring*f*3.;
		float room = .15+.85*storm_state.y;
		seen += (matt*box_room(p,n)+box_window(p,ray,rough)*f)*(room*mix(.4,1.,open));
		// The lamps by the tank and at the gate reach the front from far off.
		for (int i=2; i<4; i++) {
			float share;
			vec3 l = night_toward(i,p,share);
			seen += matt*NIGHT_LAMP[i]*(share*open*max(0.,dot(n,l))/NIGHT_PI)+street(i,p,skin,v,rough,f0)*open;
		}
	}
	seen += night_held(p,skin,v,matt,rough,f0);
	if (kind==1.) {
		// Print on opal acrylic with the tube behind it, and the rain in front.
		// The flood has the light of the number among its lamps.
		vec3 through = paint*BOX_COLD*(BOX_SIGN*box_behind(p,abs(flat_.x)>.7)*(1.-.8*twin));
		through *= 1.+.55*tilt.y*rain.b-.18*strings;
		seen = through+(night_deck(ray)*woods_open(p,ray)*open+street(1,p,skin,v,.2,vec3(.04))*clamp(street_*400.,0.,1.))*f;
		seen += paint*(night_dome(n)*open*.6+box_room(p,n)*storm_state.y)+night_held(p,n,v,paint*.6,.2,vec3(.04));
	} else if (kind==2.) {
		seen = paint*BOX_COLD*(1.-.88*twin);
	} else if (kind==3.) {
		// Amber acrylic. The lamp in the lot shows through it a little from behind,
		// and when the line rings there is a bulb in it.
		float share;
		vec3 l = night_toward(1,p,share);
		vec3 glow = NIGHT_LAMP[1]*(share*.030*(.4+.6*max(0.,dot(-v,l))));
		seen += paint*glow;
		float core = pow(max(0.,dot(flat_,v)),3.);
		seen += vec3(9.,3.6,.42)*(ringing*(.16+1.25*core)*(.55+.45*form.b)*(1.+.6*slope.x));
	} else if (kind==4.) {
		seen = vec3(.55)*night_deck(reflect(-v,normalize(n+vec3(.6,0.,0.))))*.8+street(1,p,n,v,.2,vec3(.5))*.4+vec3(9.)*answer;
	}
	float grey = dot(seen,vec3(.27,.63,.10));
	seen = mix(vec3(grey),seen,mix(.25,1.,smoothstep(.001,.014,grey)));
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
