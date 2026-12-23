shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// The three high windows at night. Behind them is nothing but black, so the pane
// is a solid thing: rain that hangs on it and runs down it, dirt in the corners,
// the lamp of the room in it, and up to six small lights far off, which every
// drop bends and breaks. The lights themselves never move.
#include "res://storm/night.gdshaderinc"
uniform sampler2D pane : filter_linear_mipmap_anisotropic, repeat_enable;	// tools/town/exchange/valley.py
uniform float now = -1.;		// Seconds since the brass key was turned, below 0 before it
uniform float clock = 0.;		// Seconds that the rain has been running
uniform float burning = 1.;		// The lamp over the board
uniform vec3 pendant = vec3(6.24,2.05,-4.45);
uniform vec3 base = vec3(-700.,0.,-100.);	// Where the exchange stands
uniform vec4 light_at[6];		// place, and the second its siren starts
uniform vec4 light_of[6];		// colour times strength, and how wide it looks in radians

const float GLASS = -6.3;
const vec3 WARM = vec3(1.,.60,.27);

void vertex() {
	NIGHT_VERTEX
}

float dice(float x) { return fract(sin(x*91.73)*4375.5453); }

// Water on its way down: slope of it, and how much there is.
vec3 runs(vec2 p) {
	vec3 sum = vec3(0.);
	for (int i=0; i<3; i++) {
		float wide = i==0 ? .137 : (i==1 ? .083 : .051);
		float x = p.x/wide+float(i)*.37;
		float lane = floor(x)+float(i)*57.;
		float a = dice(lane);
		float b = dice(lane+.5);
		float c = dice(lane+.25);
		// It feels its way: down, a little aside, down.
		float path = .5+.20*sin(p.y*(8.+7.*a)+a*40.)+.09*sin(p.y*(27.+9.*b)+b*17.)+.03*sin(p.y*83.+c*9.);
		float off = (fract(x)-path)*wide;
		// A bead waits until it is heavy enough, and goes on.
		float t = clock*(.045+.06*a)+b*7.;
		float fall = fract(t+.055*sin(t*17.)+.02*sin(t*41.))*3.6-.4;
		float above = p.y-(2.95-fall);
		float size = mix(.0034,.0068,c*c);
		vec2 q = vec2(off,above*(above>0. ? .55 : 1.))/size;
		float bead = clamp(1.-dot(q,q),0.,1.);
		// The track behind it thins out, breaks into beads and dries.
		float track = step(0.,above)*exp(-above*(1.1+1.5*b));
		float thin = size*(.62+.25*sin(p.y*61.+a*20.))*mix(.55,1.,track);
		float h = clamp(1.-off*off/(thin*thin),0.,1.)*track;
		float broken = smoothstep(.12,.62,track+(texture(pane,vec2(a*7.+off*2.,p.y*.9+b*5.)).a-.5)*1.5*(1.-track));
		h *= broken;
		vec2 slope = vec2(off/thin,.20*sin(p.y*37.+4.*sin(p.y*23.)+a*9.))*step(.001,h)*.95;
		slope = mix(slope,q*1.1,step(.001,bead));
		float much = max(smoothstep(0.,.25,bead),smoothstep(0.,.3,h));
		sum = mix(sum,vec3(slope,1.),much);
	}
	return sum;
}

// What one light leaves on the glass at this place. off is how far the eye looks
// past it, bend how far the water here turns the eye.
float seen_light(vec2 off, vec2 bend, float wide, float cover, float film, float pixel) {
	float s = max(wide,.60*pixel);
	float same = wide*wide/(s*s);
	// Straight through the film that covers even the bare glass.
	vec2 a = off+vec2(film-.5,0.)*wide*1.3;
	float core = exp(-dot(a,a)/(2.*s*s))*same;
	// Down the way the water runs, the film draws it out.
	float y = off.y/wide;
	float smear = .15*exp(-abs(a.x+off.y*.05)/(wide*2.2+abs(off.y)*.10+pixel*.5))*(y<0. ? exp(y*.085) : exp(-y*.17))*film*film*2.;
	float mist = .030/(1.+dot(off,off)/(wide*wide*22.));
	// In a drop there is a small one of its own.
	vec2 d = off+bend;
	float w = max(wide*1.35,pixel*.8);
	float held = exp(-dot(d,d)/(2.*w*w))*.85+.10/(1.+dot(d,d)/(wide*wide*9.));
	return mix(core+smear,held,cover)+mist*(1.-.5*cover);
}

void fragment() {
	vec3 p = night_point-base;
	vec3 eye = night_eye-base;
	vec3 ray = normalize(p-eye);
	float inside = step(GLASS,eye.z);
	// Pixels as an angle, for lights that are smaller than one.
	float pixel = 2./(PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y);
	vec4 still = texture(pane,vec2(p.x,-p.y)/.60);
	vec4 fine = texture(pane,vec2(p.x,-p.y)/.37+vec2(.37,.61));
	vec3 run = runs(p.xy);
	// Red and green point right and down in the picture.
	vec2 hung = (still.rg*2.-1.)*vec2(1.,-1.);
	float cover = mix(still.b,1.,run.z);
	vec2 slope = mix(hung,run.xy,run.z);
	float film = fine.a;

	// Dirt, thick at the putty and where the water dries.
	vec2 edge = max(vec2(1.05-abs(mod(p.x-2.79,2.4)-1.05),min(p.y-1.25,2.90-p.y)),vec2(0.));
	float corner = exp(-edge.x*13.)+exp(-edge.y*11.)*(p.y<2. ? 1.25 : .7)+1.2*exp(-(edge.x+edge.y)*6.);
	float dirt = clamp(corner*(.10+1.05*still.a*still.a)*.55+.040*fine.a*still.a,0.,.7)*(1.-.75*run.z);

	// The lamp over the board stands on the inner side and lights what lies on the glass.
	vec3 to = pendant-p;
	float d2 = dot(to,to)+.05;
	vec3 room = WARM*(burning*max(0.,to.z)/(d2*sqrt(d2)));
	vec3 seen = vec3(.60,.54,.42)*room*dirt*.11;

	// It shines back from the inner side of every drop. Where the drop is steep the
	// room comes back whole, most of all from the side of the lamp.
	vec3 n = normalize(vec3(slope*.62,1.));
	vec3 back = reflect(ray,n);
	float glint = max(0.,dot(back,to/sqrt(d2)));
	float g2 = glint*glint;
	float g8 = g2*g2*g2*g2;
	float steep = smoothstep(.30,1.05,length(slope));
	float turned = clamp(.5-.5*dot(slope,normalize(to.xy+vec2(0.,1e-3))),0.,1.);
	float near = burning*(.25+1.1/(1.+.55*d2));
	seen += WARM*vec3(1.,1.08,1.25)*near*cover*((.0070+.085*steep*(.12+.88*turned*turned))*mix(.62,3.6,run.z)
			+pow(g8,14.)*.42+g8*.020)*mix(.25,1.,inside)*(1.-.6*dirt);

	// The lamp itself, in both faces of the pane. The shade is open below.
	if (inside>.5 && ray.z<-.01) {
		vec3 image = vec3(pendant.xy,2.*GLASS-pendant.z);
		vec2 wave = vec2(sin(p.y*8.+p.x*3.),sin(p.x*6.+1.))*.003+slope*cover*.035;
		for (int i=0; i<2; i++) {
			vec3 way = image+vec3(.004,.020,-.026)*float(i)-eye;
			vec2 off = (ray*(way.z/ray.z)-way).xy+wave;
			float open = clamp(way.y/length(way),.03,1.);
			// The film on the glass takes its edges away.
			vec2 lost = vec2(film-.5,fine.r+fine.g-1.)*vec2(.030,.020);
			float x = off.x+lost.x;
			float up = off.y+.055+lost.y;
			vec2 q = vec2(x,up)/vec2(.168,.168*open+.010);
			float r = length(q);
			float mouth = (1.-smoothstep(.62,1.22,r))*(.45+.85*exp(-dot(q,q)*3.));
			// The back of the shade above it, and the cord it hangs on.
			float dome = (1.-smoothstep(.75,1.1,abs(x)/mix(.160,.026,smoothstep(0.,.115,up))))*smoothstep(-.01,.02,up)*(1.-smoothstep(.15,.20,up));
			dome *= 1.-mouth;
			vec2 b = vec2(x,off.y+.052+lost.y)/vec2(.034,.030);
			float bulb = exp(-dot(b,b)*dot(b,b));
			// The wet glass draws it down, and the haze on it glows.
			float drawn = exp(-x*x/(.060*.060))*exp(-abs(off.y+.05)/(off.y<-.05 ? .19 : .10))*(.15+1.7*film*film);
			float veil = 1./(1.+dot(off,off)*26.);
			seen += WARM*vec3(1.,1.05,1.15)*burning*(mouth*.085+bulb*.70+drawn*.070+dome*.030+veil*.0075)*(i==0 ? 1. : .38);
		}
	}

	// One light for every siren that has answered.
	vec2 look = ray.xy/max(-ray.z,.02);
	if (ray.z<-.02) for (int i=0; i<6; i++) {
		float on = now<0. ? 0. : smoothstep(0.,.18,now-light_at[i].w);
		if (on<=0.) continue;
		vec3 way = light_at[i].xyz-eye;
		vec2 off = look-way.xy/-way.z;
		vec2 bend = slope*.085;
		float much = seen_light(off,bend,light_of[i].w,cover,film,pixel);
		// Dust near it takes a little of it.
		much += dirt*.05/(1.+dot(off,off)*900.);
		seen += light_of[i].rgb*(much*on);
	}
	ALBEDO = night_film_grain(seen,FRAGCOORD.xy);
}
