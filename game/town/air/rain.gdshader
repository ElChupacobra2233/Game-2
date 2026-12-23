shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Rain round whoever looks, and what it throws up where it lands. The drops
// belong to the world, not to the eye: walk, and you walk through them. Each
// falls once from the top to the bottom of a box that is laid round the eye
// again and again, and comes down somewhere else the next time.
//
// cover holds how high the ground or a roof stands at every place, so nothing
// falls through a roof and splashes lie on whatever is on top.
//	CUSTOM0	two numbers of its own, size in millimetres, kind: 0 near drop, 1 far
//			drop, 2 splash, 3 a drop that only shows in a beam
#include "res://town/night_air.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D burst : repeat_disable, filter_linear_mipmap;
uniform sampler2D cover : repeat_disable, filter_nearest;
uniform vec4 cover_at = vec4(0.,0.,1.,1.);	// West and north edge, one over its size, in the world.
varying vec3 lit;
varying float body;
varying flat float frame;
varying flat float blur;
varying flat float spark;

const float RAIN_SHUTTER = .025;
const float RAIN_IRIS = .013;
const vec2 RAIN_WIND = vec2(.8689,.4949);
// Width of the box, its height, and the share of it that is under the eye.
const vec3 RAIN_BOX[4] = {vec3(11.,7.,.45),vec3(38.,15.,.30),vec3(1.),vec3(6.,4.4,.45)};

float rain_sheet(vec2 p, float now) {
	float along = dot(p,RAIN_WIND);
	float across = dot(p,vec2(-RAIN_WIND.y,RAIN_WIND.x));
	float a = sin(along*.71-now*5.1+1.3*sin(across*.43+now*.37));
	float b = sin(along*.29-now*2.3+.8*sin(across*.21-now*.23)+2.1);
	float c = sin(along*1.63-now*10.7+across*.52+1.9*sin(now*.61));
	return clamp(.95+.36*a+.34*b+.18*c,.12,1.9)*(.62+.62*squall(now,p));
}

// What a drop sends to the eye. It is a small lens: nearly all of the light goes
// on within forty degrees, a little comes back off its far side.
float drop_lens(float ahead) {
	float a2 = ahead*ahead;
	return .8+15.*a2*a2*a2*ahead;
}

vec3 drop_light(vec3 p, vec3 look) {
	vec3 sum = vec3(0.);
	vec3 l;
	vec3 light;
	float wide;
	for (int i=0; i<AIR_LAMPS; i++) {
		if (air_lamp(i,p,vec4(1.),l,light,wide)) sum += light*drop_lens(max(0.,dot(look,l)));
	}
	if (town_head_at.w>0.) for (int i=0; i<2; i++) {
		if (air_head(i,p,l,light)) sum += light*drop_lens(max(0.,dot(look,l)));
	}
	if (torch_at.w>0.) sum += air_torch(p)*(3.0*NIGHT_PI*smoothstep(.7,2.6,distance(p,torch_at.xyz)));
	return sum/(4.*NIGHT_PI);
}

float covered(vec2 p) {
	return textureLod(cover,(p-cover_at.xy)*cover_at.zw,0.).r;
}

void vertex() {
	int kind = int(CUSTOM0.w+.5);
	vec3 eye = CAMERA_POSITION_WORLD;
	float rain = storm_state.z;
	float flash = smoothstep(.10,.36,storm_state.x);
	float focal = abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5;
	float size = CUSTOM0.z;
	float speed = 9.65-10.3*exp(-.6*size);
	float strength = 0.;
	vec3 p = eye;
	vec3 fall = vec3(0.,-1.,0.);
	frame = -1.;
	blur = 0.;
	spark = flash;
	if (kind!=2) {
		vec3 box = RAIN_BOX[kind];
		float s = TIME*speed/box.y+CUSTOM0.x*17.;
		float k = floor(s+eye.y/box.y+1.-box.z);
		p.y = (k-s)*box.y;
		vec4 h = air_hash(vec3(CUSTOM0.x*937.,CUSTOM0.y*619.,mod(k,4096.)));
		vec2 at = h.xy*box.x;
		at += floor((eye.xz-at)/box.x+.5)*box.x;
		float lean = (.07+.25*squall(TIME,at))*(.55+.45*rain)*(.88+.24*h.z);
		fall = vec3(RAIN_WIND.x*lean,-1.,RAIN_WIND.y*lean);
		// At the height of the eye it is where the box has it.
		p.xz = at+fall.xz*(eye.y-p.y);
		strength = smoothstep(-.12,.12,rain*rain_sheet(p.xz,TIME)*.92-CUSTOM0.y);
		vec2 off = abs(p.xz-eye.xz)/(.5*box.x);
		strength *= 1.-smoothstep(.80,1.,max(off.x,off.y));
		strength *= smoothstep(0.,.10,p.y-eye.y+box.y*box.z)*smoothstep(0.,.10,eye.y+box.y*(1.-box.z)-p.y);
		// The far box leaves out what the near one has.
		if (kind==1) strength *= smoothstep(4.,6.,distance(p,eye));
		if (covered(p.xz)>p.y+.02) strength = 0.;
		if (kind==3 && torch_at.w<=0. && town_head_at.w<=0.) strength = 0.;
	} else {
		float box = CUSTOM0.z<2.5 ? 7. : 17.;
		float period = .22+.30*CUSTOM0.x;
		float count = TIME/period+CUSTOM0.y*37.7;
		vec4 h = air_hash(vec3(CUSTOM0.x*577.,CUSTOM0.y*911.,mod(floor(count),4096.)));
		float age = fract(count)*period;
		size = (.052+.055*h.w*h.w);
		vec2 at = h.xy*box;
		at += floor((eye.xz-at)/box+.5)*box;
		float ground = covered(at);
		vec2 off = abs(at-eye.xz)/(.5*box);
		if (age<.120 && h.z<rain*1.05 && ground>-900. && max(off.x,off.y)<.98) {
			float ages[8] = {.007,.014,.023,.035,.051,.071,.096,.120};
			int column = 0;
			while (column<7 && age>ages[column]) column++;
			frame = float(column)+8.*(flash>.5 ? 7. : 3.);
			strength = 1.;
		}
		p = vec3(at.x,ground,at.y);
	}
	vec3 mid = p;
	vec3 way = p-eye;
	float far = max(length(way),.05);
	vec3 look = way/far;
	float pixel = far/focal;
	vec2 corner = UV-.5;
	if (frame<-.5) {
		fall = normalize(fall);
		float wide = size*.001;
		// Close to the eye a drop goes soft.
		float soft = RAIN_IRIS*max(0.,1.-far/9.)*mix(1.,.5,flash);
		float width = sqrt(wide*wide+1.7*pixel*pixel+soft*soft);
		// In a beam that moves with the eye a drop is a short bright dash.
		float open = speed*(kind==3 ? RAIN_SHUTTER*.45 : RAIN_SHUTTER);
		float dash = .065+.070*fract(CUSTOM0.x*71.7);
		float long_ = mix(open,min(open,dash),flash)+soft+pixel;
		vec3 side = normalize(cross(fall,look));
		p += side*(corner.x*width)-fall*(corner.y*long_);
		float smear = min(.75,.785*wide/open*24.);
		body = strength*wide/width*mix(smear,1.15,flash)*smoothstep(.35,1.6,far);
	} else {
		float width = max(size,2.2*pixel);
		blur = log2(1.+.5*RAIN_IRIS*max(0.,1.-far/9.)/size*96.);
		vec3 side = normalize(vec3(-look.z,0.,look.x));
		p += side*(corner.x*width)+vec3(0.,(.5-corner.y)*width,0.);
		body = strength*min(1.,size/width)*smoothstep(.3,.8,far)*(1.-smoothstep(6.,8.6,far)*.5);
	}
	float clear = air_clear(eye,mid);
	vec3 low = vec3(look.x,.10,look.z);
	vec3 sky = .8*night_deck(normalize(vec3(look.x,.42,look.z)))+.4*night_deck(normalize(low));
	lit = min((drop_light(mid,look)+sky*mix(.45,1.,town_wood_way.w))*clear,vec3(9.));
	if (frame>-.5) {
		AirLit all = air_lamps(mid+vec3(0.,.03,0.),vec3(0.,1.,0.),-look,1.,vec3(0.),vec4(1.));
		vec3 torch = torch_at.w>0. ? air_torch(mid)*.8 : vec3(0.);
		lit += (all.matt+torch+night_dome(vec3(0.,1.,0.)))*(.40*clear);
	}
	if (body*max(lit.r,lit.b)<.00025) p = eye+vec3(0.,40.,0.);
	// The node goes with the eye, the drops do not.
	VERTEX = p-MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 uv = clamp(UV,vec2(0.),vec2(1.));
	float shape;
	if (frame<-.5) {
		vec2 off = uv*2.-1.;
		float x = 1.-off.x*off.x;
		shape = x*x*1.6*(1.-smoothstep(mix(.62,.70,spark),1.,abs(off.y)));
		shape *= mix(1.,exp2(-3.3*(1.-uv.y)),spark);
	} else {
		vec2 at = vec2(mod(frame,8.),floor(frame/8.));
		shape = textureLod(burst,(at+clamp(uv,vec2(.02),vec2(.98)))/8.,max(blur,log2(max(1.,length(dFdx(uv))*128.)))).r;
	}
	ALBEDO = night_film(air_eyes(lit));
	ALPHA = clamp(body*shape,0.,1.);
}
