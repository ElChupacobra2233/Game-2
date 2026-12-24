shader_type spatial;
render_mode fog_disabled;
// The inside of the medics' shed. tools/town/yard/shed.py has traced its one
// lantern (UV2): light thrown back, the lantern as each place sees it, the same
// without the full bottle, and how open the place is. The flashlight and its
// shadows come from light() in shed_hand.gdshaderinc.
#include "res://storm/night.gdshaderinc"
#include "res://town/yard/shed_hand.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D light_ : repeat_disable, filter_linear;
uniform float lantern = 1.;		// Its cells are not new.
uniform float taken = 0.;		// The full bottle has gone.
uniform float outside = 0.;		// How far this part has been swung out of the shed.
uniform float loose = 0.;		// 1 for what stands where it was not traced.
uniform vec4 ripple = vec4(0.,0.,9.,0.);	// Where a drop has fallen: x, z, age, strength.
varying vec3 still;
varying vec3 face_;
varying vec3 right_;
varying vec3 up_;
varying flat float kind;	// 0 plain, 1 the globe, 2 water that falls
varying float metal_;
const vec3 LAMP = vec3(-3.215,.690,14.080);
const vec3 WARM = vec3(1.,.735,.445)*.215;	// White paper a metre away.
const float GLOBE = .031;
const float THROWN = 1.2;

void vertex() {
	kind = floor(CUSTOM0.x*4.+.5);
	metal_ = CUSTOM0.y;
	still = VERTEX;
	face_ = NORMAL;
	NIGHT_VERTEX
	float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.;
	right_ = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.);
	up_ = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.);
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = normalize(night_face);
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*COLOR.rgb;
	float rough = coat.a;
	vec2 slope = form.xy*2.-1.;
	// Close up the sheet runs out of pixels. The grain carries on from there.
	vec3 a = abs(face_);
	vec2 at = (a.y>max(a.x,a.z) ? still.xz : (a.x>a.z ? still.zy : still.xy))*4.;
	float near = 1.-smoothstep(.8,2.6,length(fwidth(at))*512.);
	vec4 g = texture(grain,at);
	float dull = smoothstep(.15,.6,rough);
	slope += (g.xy*2.-1.)*(.55*near*dull);
	paint *= mix(1.,.62+.76*g.b,near*dull);
	rough = clamp(rough+(g.a-.5)*.34*near,.06,1.);
	float metal = metal_*(1.-smoothstep(.45,.80,rough));
	// Damp has come up from the floor, and more of it where the river stands.
	float above = p.y-storm_state.w;
	float soak = step(-.25,storm_state.w)*(1.-smoothstep(.02,.09,above+.05*(g.b-.5)));
	float film = form.a;
	paint *= mix(1.,.42,max(soak,film));
	rough = mix(rough,.16,max(soak*.9,film*.92));
	rough = mix(rough,.055,smoothstep(.55,.95,film));
	slope *= 1.-.90*smoothstep(.25,.9,film);
	if (film>.4 && ripple.w>0.) {
		vec2 off = p.xz-ripple.xy;
		float r = length(off);
		float wave = r*150.-ripple.z*48.;
		float ring = sin(wave)*exp(-pow((r-ripple.z*.32)/.035,2.))*exp(-ripple.z*3.2)*ripple.w;
		slope += vec2(off.x,-off.y)/max(r,.002)*(ring*.35);
	}
	vec3 n = normalize(flat_+right_*slope.x+up_*slope.y);
	vec3 dx = dFdx(n);
	vec3 dy = dFdy(n);
	rough = pow(min(1.,pow(rough,4.)+min(.20,.35*(dot(dx,dx)+dot(dy,dy)))),.25);

	vec4 traced = texture(light_,UV2);
	vec3 to = LAMP-p;
	float square = dot(to,to);
	float sees = mix(traced.g,traced.b,taken);
	float thrown = traced.r*traced.r*THROWN;
	float open = traced.a;
	if (loose>0.) {
		sees = 1.;
		thrown = .012+.020/(1.+square);
		open = .75;
	}
	sees *= 1.-outside;
	thrown *= 1.-outside;
	open *= mix(.35,1.,form.b);
	vec3 f0 = mix(vec3(.04),paint,metal);
	vec3 matt = paint*(1.-metal);
	vec3 burns = WARM*lantern;
	vec3 seen = (matt+f0*.5)*(burns*vec3(1.,.90,.78)*(1.9*thrown)*form.b+torch_return(p,n)*open+vec3(.00075,.00085,.00100)*open*(1.-outside));
	vec3 l = to*inversesqrt(square);
	float ndl = dot(n,l);
	float ndv = clamp(abs(dot(n,v)),.04,1.);
	if (ndl>0. && sees>.002) {
		// The globe is a few centimetres wide, and so is its picture in a polished thing.
		float wide = clamp(rough*rough+GLOBE*.5*inversesqrt(square),.002,1.);
		vec3 h = normalize(l+v*.9999);
		float nh = min(max(dot(n,h),0.),.99999);
		float d = nh*nh*(wide*wide-1.)+1.;
		float k = max(rough*rough,.01)*.5;
		float shape = min(rough*rough*rough*rough/(d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k)),60.);
		vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
		seen += burns*(sees*ndl/max(square,.0009))*(matt+f*shape);
	}
	// What a wet or polished thing mirrors is a dark room with one side lit.
	vec3 ray = reflect(-v,n);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-ndv,5.);
	seen += f*open*(1.-outside)*burns*(.020+.10*pow(max(0.,dot(ray,normalize(LAMP+vec3(0.,.3,0.)-p))),3.));
	seen += matt*(night_dome(n)*.55+night_lamps(p,n)*.35)*outside+night_deck(ray)*f*(.6*outside);
	if (kind==1.) seen = vec3(1.,.70,.38)*(5.2*lantern*(.42+.58*pow(ndv,1.4))*(.75+.25*smoothstep(.040,.010,abs(p.y-LAMP.y))));
	else if (kind==2.) seen = burns*(.25+2.4*pow(1.-ndv,2.));
	SHED_HAND(n,seen,matt,f0,rough)
}
