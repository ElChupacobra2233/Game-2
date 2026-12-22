// The wood that stands about the lot, for anything wet enough to mirror the
// sky over it. The clearing is 42 m wide and opens to the river in the north.
// Without this every wet edge gets the light of a horizon that is not there.
#include "res://storm/night.gdshaderinc"

// How much of the deck a ray from p finds, .08 where it ends among the firs.
float woods_open(vec3 p, vec3 ray) {
	float side = ray.x<0. ? -1. : 1.;
	vec2 from = vec2(p.x*side,p.z);
	vec2 d = vec2(abs(ray.x),ray.z)/max(.001,length(ray.xz));
	float far = (21.-from.x)/max(d.x,.001);
	// Past z=-15 the edge of the wood draws back as fast as one walks on.
	if (from.y+d.y*far<-15.) far = d.x+1.05*d.y>.01 ? (5.25-1.05*from.y-from.x)/(d.x+1.05*d.y) : 300.;
	if (d.y>.001) far = min(far,(22.-from.y)/d.y);
	far = clamp(far,2.5,300.);
	float high = max(1.,12.5-abs(p.y));
	float crest = max(high/length(vec2(far,high)),.17);
	return mix(mix(.08,.50,smoothstep(38.,80.,far)),1.,smoothstep(crest*.74,crest*1.12+.03,abs(ray.y)));
}

// night_surface() for a thing that stands among them.
vec3 woods_surface(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float metal, float open) {
	vec3 f0 = mix(vec3(.04),colour,metal);
	vec3 seen = colour*(1.-metal)*(night_dome(n)+night_lamps(p,n))*open;
	float ndv = max(abs(dot(n,v)),.04);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,n);
	seen += night_deck(ray)*f*(open*woods_open(p,ray));
	// With a lamp right behind the eye the angle between them rounds to more than
	// one, and the pixel turns white. A look a hair shorter keeps it below.
	return seen+night_gloss(p,n,v*.9999,rough,f0)*mix(open,1.,.35);
}
