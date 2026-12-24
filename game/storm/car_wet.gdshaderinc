// Lacquer, chrome, rubber and glass that have stood in the rain all night. What
// this knows beyond woods_surface():
//	a lamp reaches a point or it does not. The generators in tools/storm look
//		that up for the sodium lamp on the road, the mercury lamp by the tank
//		and the one over the panes, and leave it in CUSTOM0
//	lacquer mirrors what stands round the lot: the deck over the firs, the mist
//		in front of them, the light the lamps leave in it, the flood
//	the water on it lies in drops, and they throw a wide weak highlight round
//		the narrow one of the lacquer itself
#include "res://storm/woods.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap_anisotropic;	// car_rain.py
varying vec4 car_lit;
varying vec3 car_right;
varying vec3 car_up;
varying vec3 car_still;		// The point in the car's own metres.
varying vec3 car_side;		// The normal there.
varying vec3 car_ax;		// Its axes in the yard.
varying vec3 car_az;

#define CAR_VERTEX car_still = VERTEX; car_side = NORMAL; car_lit = car_lot>0 ? vec4(smoothstep(-.25,.45,VERTEX.y+.25*NORMAL.y)) : CUSTOM0; NIGHT_VERTEX \
	{ \
		float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.; \
		car_right = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.); \
		car_up = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.); \
		car_ax = MODEL_MATRIX[0].xyz; \
		car_az = MODEL_MATRIX[2].xyz; \
	}

const int CAR_LAMPS[6] = {0,2,4,1,3,4};
// Which three of the lamps reach it: 0 where the generators have looked them up,
// 3 in the west lot. There car_lit is all ones, and what it shades itself is guessed.
uniform int car_lot = 0;
uniform float parked = 0.;	// Its parking lights are on.
const float CAR_RAIN = 2.;	// One over the width of the drops' picture.

// What a ray that leaves the car at p meets.
vec3 car_round(vec3 p, vec3 ray) {
	float low = max(.05,p.y-storm_state.w);
	if (ray.y<0.) {
		// The flood, and in it the same view again.
		vec3 up = vec3(ray.x,-ray.y,ray.z);
		float f = .02+.98*pow(1.-min(1.,up.y),5.);
		float far = min(34.,low/max(up.y,.001));
		return night_air(p,p+ray*far,night_deck(up)*woods_open(p,up)*f+NIGHT_LOW*.05);
	}
	return night_air(p,p+ray*42.,night_deck(ray)*woods_open(p,ray));
}

// Light on a matt white face.
vec3 car_matt(vec3 p, vec3 n, float open, vec4 lit) {
	vec3 sum = night_dome(n)*open;
	for (int i=0; i<3; i++) {
		float share;
		vec3 l = night_toward(CAR_LAMPS[i+car_lot],p,share);
		sum += NIGHT_LAMP[CAR_LAMPS[i+car_lot]]*(share*lit[i]*max(0.,dot(n,l))/NIGHT_PI);
	}
	if (night_hand()>0.) {
		vec3 came;
		vec3 l = night_carried(p,came);
		sum += came*(max(0.,dot(n,l))/NIGHT_PI);
	}
	return sum;
}

// The lamps in a surface of this roughness.
vec3 car_gloss(vec3 p, vec3 n, vec3 v, float rough, vec3 f0, vec4 lit) {
	float a = max(rough*rough,.0022);
	float a2 = a*a;
	float ndv = max(abs(dot(n,v)),.04);
	vec3 sum = vec3(0.);
	for (int i=0; i<3; i++) {
		float share;
		vec3 l = night_toward(CAR_LAMPS[i+car_lot],p,share);
		float ndl = dot(n,l);
		if (ndl<=0. || share*lit[i]<=0.) continue;
		vec3 h = normalize(l+v);
		float ndh = min(max(0.,dot(n,h)),.99999);
		float d = ndh*ndh*(a2-1.)+1.;
		float k = a*.5;
		float shape = a2/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
		vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
		sum += NIGHT_LAMP[CAR_LAMPS[i+car_lot]]*f*(shape*share*lit[i]*ndl);
	}
	return min(sum,vec3(18.))+night_held(p,n,v,vec3(0.),rough,f0);
}

// Everything at once. Paint is linear and dry, beads is how much water stands
// on the finish in drops, mud how far the flood has been at it.
vec3 car_finish(vec3 p, vec3 flat_, vec3 n, vec3 v, vec3 paint, float rough, float metal, float open, vec4 lit, float beads, float mud) {
	float lacquer = 1.-smoothstep(.24,.50,rough);
	// Drops, from whichever side the face can be seen. Far off they are too small
	// to see one by one, and only their wide highlight is left.
	vec3 side = abs(car_side);
	bool lies = side.y>max(side.x,side.z);
	vec2 q = lies ? car_still.xz : (side.x>side.z ? car_still.zy : car_still.xy);
	vec3 along = normalize(!lies && side.x>side.z ? car_az : car_ax);
	vec4 rain = texture(drops,q*CAR_RAIN);
	// It never stands evenly: wax is left here and gone there.
	vec3 broad = texture(weather,q*vec2(.61,.83)).rgb;
	beads *= mix(.45,1.30,smoothstep(.30,.72,broad.r));
	float near = 1.-smoothstep(.9,2.6,length(fwidth(q))*CAR_RAIN*512.);
	float upright = 1.-abs(flat_.y);
	float strings = rain.a*smoothstep(.25,.7,upright)*mix(.35,1.,storm_state.z);
	float cover = clamp(rain.b,0.,1.)*beads*(1.-strings);
	vec3 rise = lies ? normalize(car_az) : vec3(0.,1.,0.);
	vec2 tilt = (rain.rg*2.-1.)*near*beads*(1.-.85*(1.-lacquer));
	vec3 wet = normalize(n+along*tilt.x+rise*tilt.y);
	// Whatever is rough drinks the rain and goes dark.
	float thirst = smoothstep(.40,.80,rough);
	float film = clamp(.55+.45*strings+.4*smoothstep(.5,.95,flat_.y),0.,1.);
	paint *= mix(1.,.60,thirst*film);
	rough = mix(rough,mix(.12,.36,thirst),film*.8);
	// Silt on the last hand's breadth over the flood, and wet up to a hand more.
	float above = p.y-storm_state.w;
	float silt = mud*(1.-smoothstep(.01,.16,above+.10*(broad.r-.55)));
	float wash = 1.-smoothstep(.0,.04,above+.02*(broad.g-.5));
	paint = mix(paint,vec3(.017,.0135,.0092),silt*.75*(1.-metal));
	rough = mix(mix(rough,.34,silt*.6),.08,wash);
	// An edge narrower than a pixel spreads what it mirrors.
	vec3 dx = dFdx(wet);
	vec3 dy = dFdy(wet);
	rough = pow(min(1.,pow(rough,4.)+min(.20,.35*(dot(dx,dx)+dot(dy,dy)))),.25);
	vec3 f0 = mix(vec3(.04),paint,metal);
	vec3 seen = paint*(1.-metal)*car_matt(p,n,open,lit);
	float ndv = max(abs(dot(wet,v)),.05);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(max(0.,1.-ndv),5.);
	// Only as much of the round can be mirrored as can be seen from there.
	float clear = mix(open,smoothstep(.0,.55,open),lacquer);
	float far = beads*(1.-near)*(1.-strings);
	vec3 mirrored = car_round(p,reflect(-v,wet));
	// Unresolved drops turn part of the mirror into a look at the whole sky.
	vec3 haze = night_dome(n)*.72;
	seen += mix(mirrored*f,haze*(f0+.055),far*.42)*clear;
	seen += car_gloss(p,wet,v,rough,f0,lit)*mix(1.,.62,far);
	seen += car_gloss(p,n,v,.46,f0+.012,lit)*(far*.62+cover*near*.25);
	return seen;
}

// Lets go of the colour where hardly any light falls, as film does.
vec3 car_dim(vec3 seen) {
	float light = dot(seen,vec3(.27,.63,.10));
	return mix(vec3(light),seen,mix(.18,1.,smoothstep(.0012,.018,light)));
}
