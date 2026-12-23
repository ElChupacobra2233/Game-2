shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;
// What a beam leaves in wet air on its way: the flashlight in the hand, and the
// lamps of a car. The mesh is a cone that the beam stays inside. Each pixel adds
// up what the haze sends back along its line of sight, as far as something solid
// stands in it. The steps lie denser where the line passes close to the lamp, and
// at the same places for all pixels: scattered by pixel they make a grid of dots.
//	which	-1 the flashlight, -2 and -3 the lamps of the car on the move, 0 to 7
//			a lamp of the place
#include "res://town/night_air.gdshaderinc"
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform int which = -1;
uniform float gain = 1.;
uniform float reach = 15.;
uniform float wide = .62;	// Radius of the cone at one metre.
varying flat vec4 lens;		// Where the lamp is, and how bright.
varying flat vec3 aim;
varying flat vec3 tint;

void vertex() {
	lens = vec4(0.);
	aim = vec3(0.,0.,-1.);
	tint = vec3(1.);
	if (which==-1) {
		lens = torch_at;
		aim = torch_along.xyz;
		tint = TORCH_COLOUR;
	} else if (which<0) {
		vec3 beside = normalize(vec3(-town_head_way.z,0.,town_head_way.x));
		lens = vec4(town_head_at.xyz+beside*(which==-2 ? -town_head_way.w : town_head_way.w),town_head_at.w);
		aim = town_head_way.xyz;
		tint = AIR_HALOGEN;
		if (which==-3 && town_head_way.w<=0.) lens.w = 0.;
	} else {
		vec4 power = air_power(which);
		lens = vec4(texelFetch(town_lamps,ivec2(which,0),0).xyz,power.w>0. ? max(power.r,max(power.g,power.b)) : 0.);
		aim = texelFetch(town_lamps,ivec2(which,2),0).xyz;
		tint = power.rgb/max(.001,lens.w);
	}
	// The cone points along +z of the mesh, one metre long and one wide.
	vec3 side = normalize(vec3(-aim.z,.0001,aim.x));
	vec3 up = cross(side,aim);
	vec3 p = lens.xyz-aim*.15+(side*VERTEX.x+up*VERTEX.y+aim*VERTEX.z)*reach;
	VERTEX = lens.w>0. ? (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz : vec3(0.);
	air_point = p;
}

// Radiance of white paper at a point, without the square of the distance.
vec3 beam_at(vec3 to, float d) {
	if (which==-1) return torch_falling(lens.xyz+to)*(d+TORCH_NEAR)*(d+TORCH_NEAR);
	// The flutes and the edge of a head lamp are finer than the steps. In the air
	// they are washed out anyway.
	vec3 way = to/d;
	float ahead = max(.06,dot(way,aim));
	vec3 side = normalize(vec3(-aim.z,0.,aim.x));
	float x = dot(way,side)/ahead;
	float up = dot(way,cross(side,aim))/ahead;
	float knot = exp(-pow((x-.03)/.15,2.)-pow((up+.035)/.070,2.));
	float apron = exp(-pow(x/.40,2.)-pow((up+.10)/.13,2.));
	return tint*(lens.w*(knot*.60+apron*.25)/NIGHT_PI);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(air_point-eye);
	vec4 hit = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(deep,SCREEN_UV,0.).r*2.-1.,1.);
	float end = min(distance(eye,hit.xyz/hit.w),reach);
	// Foot of the lamp on the line of sight.
	vec3 from = eye-lens.xyz;
	float foot = -dot(from,look);
	float off = max(.05,length(from+look*foot));
	float a = atan((.35-foot)/off);
	float b = atan((end-foot)/off);
	if (b<=a) discard;
	vec3 sum = vec3(0.);
	for (int i=0; i<16; i++) {
		float t = foot+off*tan(mix(a,b,(float(i)+.5)/16.));
		vec3 p = eye+look*t;
		vec3 to = p-lens.xyz;
		float d = max(.02,length(to));
		float ahead = dot(to,aim);
		if (ahead<=0.) continue;
		float rim = 1.-smoothstep(wide*.55,wide*.92,length(to-aim*ahead)/ahead);
		// The hand's breadth in front of the glass would be a blot in the picture.
		float near = smoothstep(.12,1.5,d);
		// Rain hangs in the air in curtains.
		float wisp = textureLod(weather,p.xz*.10+vec2(TIME*.05,p.y*.13-TIME*.06),2.).r*textureLod(weather,p.zy*.23+vec2(TIME*.02,TIME*.17),2.).g;
		sum += beam_at(to,d)*(near*rim*(.35+2.6*wisp)*exp(-d*.06));
	}
	float mist = town_air.x+1.5*town_air.y*exp(-max(0.,eye.y-town_air.z)/town_air.w);
	vec3 glow = sum*((b-a)/(16.*off)*gain*.0060*mist*(.30+.95*storm_state.z));
	vec3 behind = min(night_linear(textureLod(below,SCREEN_UV,0.).rgb),vec3(3.));
	if (which==-1) glow *= AIR_TORCH;
	glow *= 1.+AIR_EYES*.5*exp(-behind.g*9.);
	ALBEDO = night_film(air_radiance(air_display(behind+glow)-air_display(behind)));
	ALPHA = 1.;
}
