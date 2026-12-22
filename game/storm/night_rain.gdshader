shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Falling drops. Each one is a small lens: it is as bright as whatever lights
// it from behind, and invisible against anything as bright as itself.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
varying vec3 lit;
varying float body;

void vertex() {
	vec3 p = VERTEX;
	float seed = COLOR.r;
	float water = storm_state.w;
	if (COLOR.a<.5) {
		// Drops that strike the flood too far off to see their rings.
		float age = fract(seed+TIME*(1.07+.49*COLOR.g))*4.33;
		p.y = water+.007+p.y*max(0.,4.*age*(1.-age));
		p.x += (UV.x-.5)*.061*min(1.,age);
		body = COLOR.b*smoothstep(0.,.081,age)*(1.-smoothstep(.12,1.,age))*(.481+.719*storm_state.z)*.6;
	} else {
		float drop = fract(seed-TIME*(.91+.48*COLOR.g));
		// Each streak remembers the front that carried it over the roof.
		// Keep a quad's tip and tail together, even in a sharp crosswind.
		float wind = squall(TIME+(drop-.5)*.51,p.xz);
		float tilt = (.061+.257*wind)*(.72+.34*storm_state.z);
		p.x += (1.-drop)*7.5*tilt-.967-p.y*(tilt-.133);
		p.z += (1.-drop)*(.246*wind-.067);
		p.y += 7.5*drop-.73;
		body = COLOR.b*(.35+storm_state.z*.75)*step(COLOR.r*.82,.2+storm_state.z)*smoothstep(water-.1,water+.2,p.y);
		body *= .81+.434*wind;
		// The column round the lamp is only there because the lamp is.
		if (p.z<-26.) body *= .12+.88*storm_state.y*exp(-2.6*storm_state.x)*smoothstep(7.,1.2,distance(p,NIGHT_AT[0]));
	}
	// A drop passes on light from every side, most of it straight ahead.
	vec3 look = normalize(p-CAMERA_POSITION_WORLD);
	vec3 sum = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		float ahead = max(0.,dot(look,l));
		sum += NIGHT_LAMP[i]*share*(.10+.9*pow(ahead,6.));
	}
	lit = min(sum*.5,vec3(6.))+night_deck(vec3(look.x,.55,look.z))*.9;
	VERTEX = p;
}

void fragment() {
	// With smoothed edges a thin drop is shaded a little past its rim.
	float x = min(1.,abs(UV.x*2.-1.));
	float y = min(1.,abs(UV.y*2.-1.));
	ALBEDO = night_film(lit);
	ALPHA = clamp(body*(1.-x*x)*(1.-y*y)*.55,0.,1.);
}
