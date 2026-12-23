shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Chain link of number eleven wire, two inches from strand to strand. From the
// door a wire is a quarter of a pixel wide, so it is worked out how much of the
// pixel it covers. Drops hang in the knots and the flood has combed its litter
// into the lower rows. UV counts metres along the bay and up from its foot.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
const float PITCH = .0508;
const float WIRE = .0019;	// Half of it, with the water on it.
varying vec3 east_;
varying vec3 high_;

void vertex() {
	NIGHT_VERTEX
	east_ = normalize(mat3(MODEL_MATRIX)*TANGENT);
	high_ = normalize(cross(night_face,east_));
	if (high_.y<0.) high_ = -high_;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Light off a wire, averaged over its width.
vec3 strand(vec3 came, vec3 l, vec3 along, vec3 v) {
	vec3 vp = v-along*dot(v,along);
	vec3 lp = l-along*dot(l,along);
	float vl = max(length(vp),.05);
	float ll = max(length(lp),.05);
	float turn = clamp(dot(lp,vp)/(ll*vl),-1.,1.);
	float phi = acos(turn);
	vec3 h = normalize(l+v*.9999);
	float off = dot(along,h);
	float line = exp(-off*off*17.)*2.33;
	float f = .22+.78*pow(clamp(1.-dot(h,v),0.,1.),5.);
	float matt = (sin(phi)+(NIGHT_PI-phi)*turn)*.25/NIGHT_PI;
	return came*(ll*(.11*matt+f*line*.25*sqrt(max(0.,.5+.5*turn))));
}

vec3 lamps(vec3 p, vec3 along, vec3 v) {
	vec3 came;
	vec3 l = porch_toward(p,came);
	vec3 sum = strand(came,l,along,v);
	for (int i=1; i<4; i++) {
		float share;
		l = night_toward(i,p,share);
		if (share>.0002) sum += strand(NIGHT_LAMP[i]*share,l,along,v);
	}
	if (night_hand()>0.) {
		l = night_carried(p,came);
		sum += strand(came,l,along,v);
	}
	return sum;
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec2 g = vec2(UV.x+UV.y,UV.x-UV.y)*.70711;
	vec2 wide = max(vec2(length(vec2(dFdx(g.x),dFdy(g.x))),length(vec2(dFdx(g.y),dFdy(g.y)))),vec2(.0004));
	vec2 d = abs(fract(g/PITCH)-.5)*PITCH;
	vec2 over = max(vec2(0.),min(d+wide*.5,vec2(WIRE))-max(d-wide*.5,vec2(-WIRE)))/wide;
	over = mix(over,vec2(2.*WIRE/PITCH),smoothstep(.5,1.,wide/PITCH));
	vec3 one = strand(vec3(0.),v,east_,v);
	vec3 a = normalize(east_-high_);
	vec3 b = normalize(east_+high_);
	vec3 dome = night_dome(normalize(v+vec3(0.,.4,0.)))*.11+night_deck(vec3(v.x,.4,v.z))*.09;
	float cover = 1.-(1.-over.x)*(1.-over.y);
	vec3 seen = (lamps(p,a,v)*over.x+lamps(p,b,v)*over.y)/max(over.x+over.y,1e-4)+dome+one;
	// Rust starts where they rub.
	float knot = (1.-smoothstep(.004,.012,max(d.x,d.y)));
	seen *= mix(vec3(1.),vec3(.62,.42,.30),knot*smoothstep(.45,.7,texture(weather,UV*.37).r));

	// A drop is a lens with the lamp behind the fence in it.
	vec2 cell = floor(g/PITCH+.5);
	float luck = hash(cell);
	float beads = 0.;
	if (luck>.42 && storm_state.z>.05) {
		vec2 at = (g/PITCH-cell+.5-.5)*PITCH;
		vec2 off = vec2(at.x+at.y,at.x-at.y)*.70711+vec2(0.,.0045);
		float size = .0016+.0012*fract(luck*7.3);
		float pixel = max(wide.x,wide.y);
		beads = min(1.,size*size/(pixel*pixel+size*size)*2.2)*exp(-dot(off,off)/(size*size+pixel*pixel*.45));
	}
	if (beads>.003) {
		vec3 bead = night_deck(vec3(-v.x,.25,-v.z))*.8;
		for (int i=1; i<4; i++) {
			float share;
			vec3 l = night_toward(i,p,share);
			bead += NIGHT_LAMP[i]*(share*(.06+(3.+70.*pow(fract(luck*13.7),5.))*pow(max(0.,dot(l,-v)),6.)));
		}
		vec3 came;
		vec3 l = porch_toward(p,came);
		bead += came*(.10+.5*pow(fract(luck*29.1),8.));
		night_carried(p,came);
		bead += came*(.05+.4*pow(fract(luck*17.3),8.));
		seen = mix(seen,bead,beads/max(beads+cover*(1.-beads),1e-3));
		cover = 1.-(1.-cover)*(1.-beads);
	}

	// Reeds, needles and bags, as high as the water has been tonight.
	float above = p.y-storm_state.w;
	float reach = .10+.30*texture(weather,vec2(UV.x*.31,.37)).r;
	if (above<reach) {
		float rows = texture(weather,vec2(UV.x*1.9+UV.y*.6,UV.y*9.)).r;
		float clumps = texture(weather,vec2(UV.x*.83,UV.y*1.7)).g;
		float litter = smoothstep(.62,.80,rows*.62+clumps*.52+.42*(1.-above/reach)-.10);
		vec3 n = normalize(cross(east_,high_)*sign(dot(cross(east_,high_),v))+vec3(0.,.35,0.));
		vec3 dirt = mix(vec3(.020,.014,.008),vec3(.052,.040,.024),rows);
		vec3 came;
		vec3 l = porch_toward(p,came);
		vec3 on = night_dome(n)*.7+came*max(0.,dot(n,l))/NIGHT_PI;
		float share;
		l = night_toward(3,p,share);
		on += NIGHT_LAMP[3]*(share*(max(0.,dot(n,l))+.22*max(0.,-dot(n,l)))/NIGHT_PI);
		l = night_carried(p,came);
		on += came*max(0.,dot(n,l))/NIGHT_PI;
		seen = mix(seen,dirt*on,litter/max(litter+cover*(1.-litter),1e-3));
		cover = 1.-(1.-cover)*(1.-litter);
	}
	if (cover<.004) discard;
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
	ALPHA = clamp(cover,0.,1.);
}
