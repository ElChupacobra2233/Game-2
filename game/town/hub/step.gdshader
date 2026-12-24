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
uniform float day = 0.;		// The gray morning stands outside as well.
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
		// Drops are short and lean with the wind; no two sheets fall alike.
		float lean = .10+.02*layer+.03*sin(seconds*.7+layer);
		vec2 at = vec2(p.x+p.y*lean,p.y);
		float fall = 5.2-.45*layer;
		float drop = 0.;
		for (int i=0; i<2; i++) {
			float k = float(i);
			vec2 grid = vec2(30.+10.*layer+11.*k,1.15+.22*layer+.4*k);
			vec2 q = vec2(at.x*grid.x+layer*7.3+k*3.1,(at.y+seconds*fall)*grid.y);
			float row = fract(sin(floor(q.x)*127.1+layer*31.7+k*11.)*43758.5453);
			q.y += row*17.;
			vec2 luck = fract(sin(vec2(dot(floor(q),vec2(269.5,183.3)),dot(floor(q),vec2(419.2,371.9)))+layer)*43758.5453);
			float across = 1.-smoothstep(.02,.02+.07+fwidth(q.x),abs(fract(q.x)-.25-.5*luck.x));
			float along = smoothstep(0.,.10,fract(q.y))*(1.-smoothstep(.12,.18+.34*luck.y,fract(q.y)));
			drop += across*along*step(.60,luck.x)*(.15+.85*luck.y*luck.y);
		}
		// The red of the lamp only near the sill, the rest is cold.
		vec3 light = mix(red,vec3(dot(red,vec3(.33))),.60)*reach*2.2+vec3(.012,.016,.020)*(1.+22.*flash);
		colour = light;
		ALPHA = clamp(drop*mix(.40,.62,day),0.,1.)*wet*(1.-.75*day);
	}
	if (layer<.5) {
		// Fog: the farther, the more there is of it, and nothing in it.
		float thick = day*(g.y>.5 ? smoothstep(8.2,11.,p.z) : 1.);
		// The same gray as behind the panes (fog.gdshader), by the height of her gaze.
		float up = -view.y/max(length(view.xz),.1);
		vec3 fog = pow((mix(vec3(.215,.232,.240),vec3(.120,.136,.150),smoothstep(-.10,.55,up))+.055)/1.055,vec3(2.4));
		colour = mix(colour+(p.z<9.02 && g.y>.5 ? vec3(.012,.0135,.0145)*day : vec3(0.)),fog,thick);
	}
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALBEDO = max(display(colour)+(noise-.5)*.0045,vec3(0.));
}
