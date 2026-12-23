shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The river in the cells: black, almost still, and it shows the room upside down.
// mirror.gd draws that room a second time from below the surface.
uniform sampler2D room : filter_linear, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform mat4 look;
uniform bool mirrored = false;
uniform float stir = 0.;		// It is rising, or somebody wades.
uniform vec3 walker = vec3(0.,-9.,0.);
uniform vec3 lamp = vec3(0.);	// In the world.
uniform vec3 lamp_colour = vec3(0.);
uniform vec3 torch = vec3(0.);
uniform vec3 beam = vec3(0.,-1.,0.);	// Its length is how strong the torch is.
varying vec3 at;

// Lamps are added after the picture has been encoded for display. This makes up for it.
const float GAIN = 3.4;

void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-at);
	float far = distance(CAMERA_POSITION_WORLD,at);
	vec2 q = at.xz;
	float t = TIME;
	vec2 slope = (texture(grain,q/1.9+vec2(t*.011,-t*.007)).rg-.5)*.030
			+(texture(grain,q/.83+vec2(-t*.017,t*.013)).gr-.5)*vec2(.012,.02);
	slope *= .45+1.8*stir;
	// Rings from the legs of whoever stands in it.
	vec2 off = q-walker.xz;
	float d = length(off)+.001;
	slope += off/d*sin(d*34.-t*7.)*.045*exp(-d*1.6)*walker.y;
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	// A skin of oil and dust returns more than clean water would.
	float fresnel = .075+.925*pow(1.-max(dot(n,v),0.),4.);
	vec4 c = look*vec4(at+vec3(slope.x,0.,slope.y)*min(far,2.5)*1.6*vec3(1.,0.,1.),1.);
	vec2 uv = .5+vec2(.5,-.5)*c.xy/max(c.w,.001);
	vec2 edge = smoothstep(vec2(-.03),vec2(.01),uv)*smoothstep(vec2(-.03),vec2(.01),1.-uv);
	vec3 seen = mirrored ? textureLod(room,clamp(uv,.001,.999),0.).rgb*edge.x*edge.y : vec3(0.);
	// Fine silt and a skin of dust, so that light which falls on it is not lost.
	vec4 dust = texture(grain,q/.61+vec2(t*.004,t*.003));
	vec4 rafts = texture(grain,q/2.9+vec2(-t*.003,t*.005));
	float film = smoothstep(.55,.75,rafts.r)*(.35+.65*dust.g);
	vec3 way = lamp-at;
	float d2 = dot(way,way);
	vec3 fall = lamp_colour*max(way.y,0.)/(d2*sqrt(d2));
	vec3 out_of = at-torch;
	float d3 = max(dot(out_of,out_of),.09);
	float power = length(beam);
	if (power>.001) {
		float c = dot(out_of,beam)/(sqrt(d3)*power);
		fall += vec3(1.,.90,.72)*power*(smoothstep(.90,.93,c)*.75+.25*smoothstep(.93,.995,c))*max(-out_of.y,0.)/(d3*sqrt(d3));
	}
	vec3 silt = mix(vec3(.10,.085,.052),vec3(.26,.235,.18),film);
	ALBEDO = seen*GAIN*fresnel*(1.-.35*film)+silt*(fall+vec3(.004,.0046,.0058));
}
