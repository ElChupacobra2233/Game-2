shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;
// What lies behind the open south door: a wet step, and rain that is only there
// where the red lamp of the hall reaches it. Behind that is nothing.
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.;		// 0 the ground and the dark, else a sheet of rain and its distance.
uniform float seconds = 0.;
uniform float mains = 1.;
uniform float flash = 0.;
uniform float wet = 1.;		// 0 when it has stopped
varying vec3 p;
varying vec3 g;
const vec3 LAMP = vec3(.70,1.70,6.60);

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	g = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

vec3 display(vec3 l) { return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-.055,vec3(0.)); }

// The lamp through the doorway: a box of light with a soft edge.
float through_door(vec3 q) {
	float k = clamp((8.-LAMP.z)/max(q.z-LAMP.z,.01),0.,1.);
	vec2 at = mix(LAMP.xy,q.xy,k);
	float soft = .03+.10*(1.-k);
	return smoothstep(.50+soft,.50-soft,abs(at.x))*smoothstep(2.14+soft,2.14-soft,at.y);
}

float ring(vec2 x, float t) {
	vec2 cell = floor(x);
	vec3 luck = fract(sin(vec3(dot(cell,vec2(127.1,311.7)),dot(cell,vec2(269.5,183.3)),dot(cell,vec2(419.2,371.9))))*43758.5453);
	float age = fract(t*(1.1+luck.z)+luck.x*7.);
	float d = length(fract(x)-.25-.5*luck.xy);
	return sin((d-age*.42)*62.)*exp(-pow((d-age*.42)/.045,2.))*(1.-age)*(1.-age);
}

void fragment() {
	vec3 red = vec3(.50,.205,.150)*mains;	// Wet concrete gives back less of it than paint.
	vec3 to = LAMP-p;
	float far = length(to);
	float reach = through_door(p)/(far*far);
	vec3 view = normalize(CAMERA_POSITION_WORLD-p);
	vec3 colour = vec3(0.);
	ALPHA = 1.;
	if (layer<.5) {
		if (g.y>.5) {
			bool step_ = p.z<9.02;
			vec4 dirt = texture(grit,p.xz*3.1), wide = texture(grit,p.xz*.47+.31);
			float hits = 0.;
			vec2 slope = vec2(0.);
			for (int i=0; i<3; i++) {
				vec2 x = p.xz*(9.+3.7*float(i))+float(i)*17.3;
				float h = ring(x,seconds*1.3+float(i)*.37)*wet;
				slope += vec2(dFdx(h),dFdy(h))*.55;
				hits += h;
			}
			float pool = step_ ? smoothstep(.30,.75,wide.z+.10*dirt.z) : 1.;
			vec3 n = normalize(vec3(slope.x*pool+(dirt.x-.5)*.10*(1.-pool),1.,slope.y*pool+(dirt.y-.5)*.10*(1.-pool)));
			vec3 stone = step_ ? vec3(.085,.083,.078)*(.75+.5*dirt.z)*mix(1.,.72,pool) : vec3(.004);
			colour = stone*red*reach*max(dot(n,to/far),0.)*2.6;
			vec3 half_ = normalize(view+to/far);
			float facing = pow(1.-max(dot(view,n),0.),5.);
			colour += red*reach*(.04+.9*facing)*pow(max(dot(n,half_),0.),step_ ? mix(40.,420.,pool) : 300.)*mix(1.0,4.5,pool);
			// The hall behind and the sky: enough to see that it is concrete.
			colour += stone*vec3(.060,.056,.046)*through_door(p)*(1.-.45*smoothstep(8.1,9.,p.z));
			colour += vec3(.0060,.0074,.0088)*(.2+facing*pool)*(1.+30.*flash);
			// The nosing is worn round and stands out against the water.
			if (step_) colour *= 1.-.7*smoothstep(8.95,9.02,p.z);
		}
		colour += vec3(.0010,.0014,.0018)*(1.+24.*flash)*(g.y>.5 ? 0. : .8);
	} else {
		float lean = .045+.02*sin(seconds*.7);
		vec2 at = vec2(p.x+p.y*lean,p.y);
		vec3 a = texture(rain,vec2(at.x*(1.1+.25*layer)+layer*.37,at.y*.42-0.+fract(seconds*(2.7-.2*layer)+layer*.31))).rgb;
		float drop = smoothstep(.10,.75,a.r)*.6+smoothstep(.16,.80,a.b)*.8;
		// Forward of the lamp a drop throws most of the light on towards the eye.
		vec3 light = red*reach*3.4+vec3(.010,.013,.016)*(1.+22.*flash);
		colour = light;
		ALPHA = clamp(drop*.55,0.,1.)*wet;
	}
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALBEDO = max(display(colour)+(noise-.5)*.0045,vec3(0.));
}
