shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// What stands behind the south door: landing and awning, the gate, the fuel, the
// shed of the generator, the poles. tools/storm/box_south.py has looked up what
// each place sees of the lamp overhead, of the one at the gate and of the sky,
// and what the walls throw back (UV2). Rain, silt and the shine are added here.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D light : repeat_disable, filter_linear;
varying vec3 right_;
varying vec3 up_;
varying flat float kind;	// 0 plain, 1 the jar of the lamp, 2 the jewel of the battery
varying float metal_;
const float THROWN = .06;
// Station and shed stand between the lamps on either side and most of this.
const vec3 HOUSE_LOW = vec3(-3.7,-1.,-1.7);
const vec3 HOUSE_HIGH = vec3(3.7,3.05,8.06);
const vec3 SHED_LOW = vec3(-6.0,-1.,11.3);
const vec3 SHED_HIGH = vec3(-2.62,2.9,14.9);

void vertex() {
	kind = floor(CUSTOM0.x*4.+.5);
	metal_ = CUSTOM0.y;
	NIGHT_VERTEX
	float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.;
	right_ = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.);
	up_ = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.);
}

float past(vec3 p, vec3 at, vec3 low, vec3 high) {
	vec3 way = at-p;
	vec3 a = (low-p)/way;
	vec3 b = (high-p)/way;
	vec3 near = min(a,b);
	vec3 far = max(a,b);
	float enter = max(max(near.x,near.y),max(near.z,.01));
	float leave = min(min(far.x,far.y),min(far.z,1.));
	return 1.-smoothstep(0.,.02,leave-enter);
}

// One lamp on a wet face. Came is the light that arrives square on.
vec3 lit(vec3 came, vec3 l, vec3 n, vec3 v, vec3 matt, float rough, vec3 f0) {
	float ndl = dot(n,l);
	if (ndl<=0.) return vec3(0.);
	float a = max(rough*rough,.004);
	float ndv = max(abs(dot(n,v)),.04);
	vec3 h = normalize(l+v*.9999);
	float ndh = max(0.,dot(n,h));
	float d = ndh*ndh*(a*a-1.)+1.;
	float k = a*.5;
	float shape = a*a/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
	vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
	return min(came*ndl*(matt/NIGHT_PI+f*shape),vec3(14.));
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = NIGHT_NORMAL;
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float rough = coat.a;
	float metal = metal_*(1.-smoothstep(.45,.80,rough));
	vec4 traced = texture(light,UV2);
	vec3 thrown = PORCH_LAMP*(traced.b*traced.b*THROWN*storm_state.y);
	float open = traced.a*mix(.4,1.,form.b);

	// Under the awning the wind brings it in, less the nearer the door.
	float under = step(abs(p.x),1.52)*step(p.y,2.72)*(1.-smoothstep(8.6,10.6,p.z));
	float rain = mix(.6,1.,storm_state.z)*(1.-.75*under);
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.55,.95,flat_.y);
	vec2 q = vec2(p.x+p.z*.77,p.y+p.x*.21);
	vec3 broad = texture(weather,q*.61).rgb;
	float beside = (p.x*.83+p.z*1.09)*1.9;
	float run = texture(weather,vec2(beside*1.3+.03*broad.r,p.y*.07)).r;
	float bead = texture(weather,vec2(beside*2.7,p.y*.42+TIME*.11)).r;
	float string_ = smoothstep(.56,.76,run)*upright*(1.-under);
	float wet = clamp(.35+.5*string_+.55*level,0.,1.)*rain;
	float thirst = smoothstep(.30,.78,rough);
	paint *= mix(1.,.58,wet*thirst);
	rough = mix(rough,mix(.13,.34,thirst),wet*.85);
	rough = mix(mix(rough,.17,string_*smoothstep(.45,.62,bead)*.8*(1.-.7*thirst)),.07,level*form.a);
	paint *= mix(1.,.82,level*form.a);
	vec2 slope = (form.xy*2.-1.)*mix(1.,.12,level*form.a);
	slope += vec2(broad.g-.5,(bead-.5)*.6)*.16*string_;
	// Boots of the wind on what stands in the hollows.
	vec2 stir = texture(weather,p.xz*2.1+TIME*vec2(.21,.13)).rg-texture(weather,p.xz*2.1-TIME*vec2(.17,.19)).gr;
	slope += stir*(.05*level*form.a);
	vec3 n = normalize(flat_+right_*slope.x+up_*slope.y);
	float side = 1.-abs(dot(n,v));
	rough = mix(rough,.85,thirst*side*side*.9*(1.-level*form.a));
	// Silt where the flood has stood, black where it stands now.
	float above = p.y-storm_state.w;
	float silt = 1.-smoothstep(.015,.21,above+.11*(broad.r-.55)+.05*(run-.5));
	// A hand's breadth above the water it is soaked, black and glossy. Where that
	// ends is a matter of the last few waves.
	float soak = 1.-smoothstep(-.012,.014,above-(.085+.10*(broad.r-.5)+.07*(run-.5)+.05*(broad.g-.5)));
	paint = mix(paint,vec3(.034,.027,.0185),silt*.80)*mix(1.,.34,soak);
	metal *= 1.-.8*silt;
	rough = mix(mix(rough,.30,silt*.6),.17,soak);
	open *= mix(1.,.62,1.-smoothstep(.0,.35,above));
	// A pipe thinner than a pixel spreads what it mirrors.
	vec3 dx = dFdx(n);
	vec3 dy = dFdy(n);
	rough = pow(min(1.,pow(rough,4.)+min(.20,.35*(dot(dx,dx)+dot(dy,dy)))),.25);

	vec3 f0 = mix(vec3(.04),paint,metal);
	vec3 matt = paint*(1.-metal);
	// What light there is without the lamps comes from behind all this, over the
	// flats. It finds what lies on top of things, and their edges.
	vec3 flats = NIGHT_FLATS*((CAMERA_POSITION_WORLD.z>8.3 && n.y>.7 ? .16 : .45)*max(0.,.20+.45*n.y+.55*n.z));
	vec3 seen = matt*((night_dome(n)+flats)*open+thrown*form.b);
	// The sides of landing and steps have the lit water before them.
	float cheek = step(p.y,-.05)*step(8.1,p.z)*step(p.z,10.9)*step(abs(p.x),1.2)*smoothstep(.7,.95,abs(flat_.x));
	seen += matt*PORCH_LAMP*(.030*cheek*storm_state.y*form.b);
	vec3 came;
	vec3 l = porch_toward(p,came);
	seen += lit(came*traced.r,l,n,v,matt,rough,f0);
	l = porch_jewel(p,came);
	seen += lit(came,l,n,v,matt,rough,f0);
	float share;
	l = night_toward(3,p,share);
	seen += lit(NIGHT_LAMP[3]*(share*traced.g),l,n,v,matt,rough,f0);
	seen += night_held(p,n,v,matt,rough,f0);
	for (int i=1; i<3; i++) {
		l = night_toward(i,p,share);
		if (share*max(0.,dot(n,l))<.0004) continue;
		share *= past(p,NIGHT_AT[i],HOUSE_LOW,HOUSE_HIGH)*past(p,NIGHT_AT[i],SHED_LOW,SHED_HIGH);
		seen += lit(NIGHT_LAMP[i]*(share*smoothstep(0.,.3,open)),l,n,v,matt,rough,f0);
	}
	float ndv = max(abs(dot(n,v)),.04);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,n);
	float off;
	vec3 deck = porch_deck(p,ray,rough,off);
	float sky = max(woods_open(p,ray),.36*smoothstep(0.,.7,ray.z))*smoothstep(0.,.6,traced.a);
	// Seen from the lot, wet concrete mirrors the wall behind it and no sky.
	if (ray.z<0.) sky *= past(p,p+ray*24.,HOUSE_LOW,HOUSE_HIGH);
	seen += (night_deck(ray)*(sky*(1.-off))+deck+thrown*.35)*f*form.b;
	// The light over the flats stands behind everything here, low between the
	// trunks, and runs along whatever is wet and turned a little away.
	float edge = pow(max(0.,1.-ndv),3.);
	seen += NIGHT_FLATS*(1.5*edge*max(0.,.72*n.y+.22*n.z-.04)*(1.-.65*rough)*form.b*smoothstep(.12,.7,traced.a)*(1.-off));
	if (kind==1.) {
		// The bulb behind wet glass, and what is left of it when it is out.
		float core = pow(ndv,2.5);
		seen = vec3(15.,9.4,4.7)*(storm_state.y*(.16+.95*core))+night_deck(ray)*f*.5+vec3(.0007,.0007,.0006);
	} else if (kind==2.) {
		seen *= vec3(.55,.12,.09);
		seen += vec3(1.,.022,.006)*(mix(1.,.02,storm_state.y)*(.10+2.2*pow(ndv,9.)));
	}
	float grey = dot(seen,vec3(.27,.63,.10));
	seen = mix(vec3(grey),seen,mix(.25,1.,smoothstep(.001,.014,grey)));
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
