// The cloud deck that tools/storm/land/stratus.py marched, for the sky and for
// whatever fades into it. The panoramas hold only how uneven the light is.
// night_parts() says how much there is, so the glow of the town and the stroke
// stay where they are while the cloud drives past them.
//
// The deck is taken for a level sheet when it moves: a direction is carried to
// the sheet, pushed downwind and carried back, so scud grows as it comes over.
// Two such pictures, half a period apart, take turns, and no loop shows.
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D stroke : repeat_enable, filter_linear_mipmap;

const float CLOUD_TURN = 84.;				// Seconds for one of the two pictures.
const vec2 CLOUD_WIND = vec2(.0135,.0052);	// Heights of the deck per second.

vec2 cloud_at(vec3 ray) {
	return vec2(atan(ray.x,-ray.z)/6.28318531+.5,1.-clamp(sqrt(asin(clamp(ray.y,0.,1.))/1.57079633),.003,.997));
}

// The two pictures do not change over everywhere at once.
float cloud_ruffle(vec3 ray) {
	vec2 p = ray.xz/(.35+ray.y);
	return .25*(sin(1.7*p.x+.6*p.y)+sin(.9*p.x-1.9*p.y+2.));
}

struct Cloud {
	vec3 light;		// Radiance of the deck
	float clear;	// Share of it that no scud hides
	float far;		// 1 overhead, 0 at the horizon
};

// ray points up. pixel is the angle one pixel covers.
Cloud night_cloud(vec3 ray, float pixel, float ruffle) {
	ray.y = max(ray.y,.004);
	float phase = TIME/CLOUD_TURN+ruffle;
	float a = fract(phase);
	float b = fract(phase+.5);
	float turn = smoothstep(.12,.88,abs(2.*a-1.));	// share of the second picture
	vec2 sheet = ray.xz/ray.y;
	vec3 ra = normalize(vec3(sheet.x+CLOUD_WIND.x*CLOUD_TURN*(a-.5),1.,sheet.y+CLOUD_WIND.y*CLOUD_TURN*(a-.5)));
	vec3 rb = normalize(vec3(sheet.x+CLOUD_WIND.x*CLOUD_TURN*(b-.5),1.,sheet.y+CLOUD_WIND.y*CLOUD_TURN*(b-.5)));
	float lod = log2(max(1.,pixel*652.));
	vec2 ua = cloud_at(ra);
	vec2 ub = cloud_at(rb);
	vec4 s = mix(textureLod(cloud,ua,lod),textureLod(cloud,ub,lod),turn);
	vec3 calm;
	vec3 town;
	vec3 lit;
	night_parts(ray,calm,town,lit);
	vec3 sum = calm*(s.r*s.r*3.)+town*(s.g*s.g*3.);
	if (storm_state.x>.001) {
		vec4 k = mix(textureLod(stroke,ua,max(0.,lod-1.)),textureLod(stroke,ub,max(0.,lod-1.)),turn);
		// The strokes that were marched stand at -.33, -.02, .21 and -1.62.
		float at = atan(storm_bolt.x,-storm_bolt.z);
		vec4 w = vec4(1.-smoothstep(-.33,-.02,at),0.,smoothstep(-.02,.21,at),0.);
		w.y = 1.-w.x-w.z;
		w = mix(w,vec4(0.,0.,0.,1.),1.-smoothstep(-1.2,-.6,at));
		// The strokes were marched inside the deck. One that comes out below it
		// lights the underside from some way off.
		float near = max(0.,dot(ray,normalize(vec3(storm_bolt.x,.36,storm_bolt.z))));
		float uneven = dot(k*k,w)*(3.-1.9*storm_bolt.w*pow(near,20.));
		sum += lit*(uneven*storm_state.x);
	}
	Cloud c;
	c.light = sum;
	c.clear = s.b*s.b;
	c.far = s.a;
	return c;
}

// A stroke that leaves the cloud, as tools/storm/land/fork.py drew it: how
// bright the channel is along a ray, and the glow it has in the wet air.
uniform sampler2D fork : repeat_disable, filter_linear_mipmap;
// Its bearing, which of the two it is, -1 to turn that one round, its light now.
uniform vec4 channel = vec4(0.,0.,1.,0.);

vec2 cloud_fork(vec3 ray, float pixel) {
	float a = atan(ray.x,-ray.z)-channel.x;
	a -= 6.28318531*floor(a/6.28318531+.5);
	vec2 uv = vec2(.5+a*channel.z/.6,1.-(asin(clamp(ray.y,-1.,1.))+.02)/.6);
	if (abs(uv.x-.5)>.499 || abs(uv.y-.5)>.499) return vec2(0.);
	vec4 s = textureLod(fork,uv,max(0.,log2(pixel*1707.)));
	s *= s;
	return (channel.y<.5 ? s.rg : s.ba)*vec2(1.7,4.4);
}

// The channel itself. Its branches go out first. Higher up it is inside the
// deck, and scud hangs in front of it.
vec3 cloud_channel(vec3 ray, float pixel, float clear) {
	float v = cloud_fork(ray,pixel).x;
	float open = (1.-smoothstep(.33,.49,ray.y))*mix(.12,1.,clear);
	return vec3(.86,.94,1.)*(13.*v*pow(channel.w,1.+1.6*(1.-min(1.,v*1.5)))*open);
}
