shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The gap under the front door. A rubber lip hangs down to the saddle, chewed by
// thirty-six years of mops and torn where boots kick it. The step behind it is
// under water and has the sky in it. What gets in hangs in drops along the lip,
// creeps up the plate and runs down again, and is only seen against that light.
#include "res://world/hall_light.gdshaderinc"
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float water_time = 0.;

const float SADDLE = .0056;

float chance(float n) {
	return fract(sin(n*12.9898+4.1414)*43758.5453);
}

float ragged(float x) {
	float i = floor(x), f = fract(x);
	return mix(chance(i),chance(i+1.),f*f*(3.-2.*f));
}

// Share of a pixel between two heights.
float between(float y, float low, float high, float pixel) {
	return clamp(min(high,y+.5*pixel)-max(low,y-.5*pixel),0.,pixel)/pixel;
}

void fragment() {
	vec2 p = hall_position.xy;
	// From the far end of the hall a pixel is wider than any of this. Things get
	// broader then and keep the sum of their light.
	vec2 pixel = max(abs(dFdx(p))+abs(dFdy(p)),vec2(.0002));
	float torn = exp(-pow((p.x-.050)/.090,2.));
	float lip = .0128+.0014*sin(p.x*13.+.9)+.0030*(ragged(p.x*61.+40.)-.5)+.0016*(ragged(p.x*310.)-.5)+.0050*torn;
	lip -= .0090*smoothstep(.60,.90,ragged(p.x*17.+90.))*(1.-torn);
	lip = max(lip,SADDLE+.0004);

	// The step is never still.
	float rises = .25+2.1*ragged(p.x*46.+water_time*.9)*ragged(p.x*88.-water_time*.7+31.);
	float edges = 1.-.75*smoothstep(.16,.42,abs(p.x-.02));
	float behind = (.012+.036*ragged(p.x*7.+3.)*edges+.62*torn+.10*exp(-pow((p.x+.115)/.045,2.)))*rises*(.72+.5*storm.y);
	float light = behind*between(p.y,SADDLE,lip,pixel.y);
	float rubber = between(p.y,lip,.0225,pixel.y);
	light += .08*behind*between(p.y,lip,lip+.0016,pixel.y);

	// Drops, large and small, between the lip and the saddle.
	for (int k=0; k<2; k++) {
		float size = k==0 ? .0170 : .0061;
		float cell = floor(p.x/size)+float(k)*211.;
		float luck = chance(cell*1.7);
		vec2 at = vec2((fract(p.x/size)-.25-.5*chance(cell*2.3))*size,p.y-mix(SADDLE+.0012,lip+.0008,chance(cell*3.1)));
		float r = size*(.075+.09*luck);
		vec2 wide = vec2(r)+.45*pixel;
		light += step(k==0 ? .52 : .70,luck)*(.05*edges+.8*behind+.75*pow(luck,8.))*exp(-dot(at/wide,at/wide))*r*r/(wide.x*wide.y);
	}
	// Runs on the plate. Some have come a long way up with the wind.
	float cell = floor(p.x/.0430);
	float luck = chance(cell*5.3+2.);
	float tall = .0065+.0110*chance(cell*7.9)+.030*pow(luck,9.);
	float sway = .0009*sin(p.y*170.+cell)+.0005*sin(p.y*410.+cell*3.);
	float across = (fract(p.x/.0430)-.2-.6*chance(cell*3.7))*.0430+sway;
	float thin = .00045+.0006*luck;
	float wide = thin+.45*pixel.x;
	float up = max(p.y-SADDLE,0.);
	float broken = .25+1.5*ragged(p.y*330.+cell*19.)*ragged(p.y*140.+cell*7.);
	// Now and then one of them lets a drop go.
	float fall = fract(water_time*(.05+.05*luck)+chance(cell));
	float drop = exp(-pow((p.y-SADDLE-.055*(1.-fall*9.))/(.0016+.4*pixel.y),2.))*step(fall,.111);
	light += step(.28,luck)*(.18+.5*luck+.5*behind)*(1.3*broken*exp(-up/tall)+1.2*drop)*exp(-across*across/(wide*wide))*thin/wide;

	float ends = smoothstep(.4655,.4600,abs(p.x));
	vec3 seen = HALL_SKY*hall_power.x*light*ends*vec3(1.12,1.04,1.);
	seen += vec3(.0016,.0017,.0018)*rubber;
	ALBEDO = hall_encode(seen);
	ALPHA = clamp(rubber+between(p.y,SADDLE,lip,pixel.y),0.,1.)*ends;
}
