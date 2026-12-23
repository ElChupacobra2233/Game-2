shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
// A pane with rain on it. It is laid over whatever stands behind it: the sky,
// lamps and the flashlight in its face, drops that hang and run, dirt.
#include "res://town/night_air.gdshaderinc"
uniform sampler2D runs : repeat_enable, filter_linear_mipmap;	// storm/pane_runs.png or weather.png
uniform float rain = 1.;		// 0 under a roof.
uniform float dirt = .10;		// Share that dust and scum hide.
uniform vec3 tint = vec3(.030,.036,.034);
uniform float bend = .004;		// Old panes are not flat.

void vertex() { AIR_VERTEX }

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = air_point;
	vec3 flat_ = AIR_NORMAL;
	vec3 v = normalize(eye-p);
	vec3 side = normalize(cross(vec3(0.,1.,.001),flat_));
	vec3 up = cross(flat_,side);
	vec2 at = vec2(dot(p,side),p.y);
	vec4 wave = texture(runs,at*.37);
	vec4 fall = texture(runs,vec2(at.x*2.3,at.y*.34+TIME*.045));
	vec4 bead = texture(runs,at*3.1);
	float drops = smoothstep(.56,.70,bead.r*.6+fall.g*.5)*rain*smoothstep(.02,.4,storm_state.z);
	vec2 slope = (wave.rg-.5)*bend+(bead.gb-.5)*(1.1*drops);
	vec3 n = normalize(flat_+side*slope.x+up*slope.y);
	AirLit lit = air_lamps(p,n,v,mix(.045,.16,drops),vec3(.04),vec4(1.));
	float c = clamp(abs(dot(n,v)),0.,1.);
	float f = .06+.94*pow(1.-c,5.);
	vec3 ray = reflect(-v,n);
	vec3 seen = air_deck(p,ray)*f+min(lit.gloss,vec3(6.));
	float film = dirt*(.55+.9*wave.b)+.30*drops;
	seen += (tint*film+.02*drops)*(night_dome(flat_)+lit.matt+lit.back*.6);
	float a = clamp(f+film*(1.-f),0.,1.);
	// What is mirrored lies on top of what shows through.
	ALBEDO = night_film(air_grain(air_through(eye,p,seen/max(a,.02)),FRAGCOORD.xy));
	ALPHA = a;
}
