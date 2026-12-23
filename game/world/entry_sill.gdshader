shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The gap under the front door. A rubber lip hangs down to the saddle, chewed by
// thirty-six years of mops and torn where boots kick it. The step behind it is
// under water and has the sky in it. Rain that gets round the glass runs down
// the plate, crosses the gap and ends on the saddle. All of it is only seen
// against that light, and most of the light is where the lip is torn.
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_runs.gdshaderinc"
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float water_time = -1.;
uniform float stood = 0.;	// Boots on the step.

const float SADDLE = .0056;
const vec2 BOOTS = vec2(.075,-.155);

// Share of a pixel between two heights.
float between(float y, float low, float high, float pixel) {
	return clamp(min(high,y+.5*pixel)-max(low,y-.5*pixel),0.,pixel)/pixel;
}

void fragment() {
	float seconds = water_time<0. ? TIME : water_time;
	vec2 p = hall_position.xy;
	// From the far end of the hall a pixel is wider than any of this. Things get
	// broader then and keep the sum of their light.
	vec2 pixel = max(abs(dFdx(p))+abs(dFdy(p)),vec2(.0002));
	float torn = exp(-pow((p.x-.045)/.095,2.));
	// The other foot has kicked it as well, though less.
	float worn = exp(-pow((p.x+.160)/.105,2.));
	float lip = .0116+.0010*sin(p.x*13.+.9)+.0020*(hall_ragged(p.x*61.+40.)-.5)+.0009*(hall_ragged(p.x*310.)-.5)+.0052*torn+.0024*worn;
	lip -= .0060*smoothstep(.55,.90,hall_ragged(p.x*17.+90.))*(1.-torn)*(1.-worn);
	lip = max(lip,SADDLE+.0004);

	// The step is never still, and towards the jambs the lip is whole.
	float waves = hall_ragged(p.x*46.+seconds*.9)*hall_ragged(p.x*88.-seconds*.7+31.);
	float rises = mix(.20+2.8*waves*waves,.55+1.2*waves,torn)+.03*sin(seconds*1.7+p.x*9.);
	float jambs = exp(-pow((p.x-.005)/.225,2.));
	// They stand a hand's breadth behind the leaf, so the light comes round them.
	float feet = max(smoothstep(.078,.040,abs(p.x-BOOTS.x)),smoothstep(.074,.037,abs(p.x-BOOTS.y)));
	float open = (1.-.995*stood*feet)*smoothstep(.4655,.40,abs(p.x));
	float behind = (.0026+.085*exp(-pow((p.x-.01)/.29,2.))+.150*jambs*pow(hall_ragged(p.x*9.+99.5),1.5)+.32*torn*torn+.13*worn)*rises*(.72+.5*storm.y)*open;
	float light = behind*between(p.y,SADDLE,lip,pixel.y);
	float rubber = between(p.y,lip,.0225,pixel.y);
	light += .08*behind*between(p.y,lip,lip+.0016,pixel.y);

	// Drops, large and small, between the lip and the saddle.
	for (int k=0; k<2; k++) {
		float size = k==0 ? .0170 : .0061;
		float cell = floor(p.x/size)+float(k)*211.;
		float luck = hall_chance(cell*1.7);
		vec2 at = vec2((fract(p.x/size)-.25-.5*hall_chance(cell*2.3))*size,p.y-mix(SADDLE+.0012,lip+.0008,hall_chance(cell*3.1)));
		float r = size*(.075+.09*luck);
		vec2 wide = vec2(r)+.45*pixel;
		light += step(k==0 ? .40 : .55,luck)*(.03*jambs+1.1*behind+.35*open*pow(luck,8.))*exp(-dot(at/wide,at/wide))*r*r/(wide.x*wide.y);
	}
	// Runs. They start wherever the water found its way out of the frame, waver
	// down the plate, break into beads, and hang across the gap like threads.
	float glow = hall_glow(p.x)*(1.-.75*stood*feet)*(.75+.35*storm.x);
	float up = p.y-SADDLE;
	for (int k=0; k<2; k++) {
		HallRun run = hall_run(k,p);
		float wide = run.thin+.45*pixel.x;
		float thread = exp(-run.off*run.off/(wide*wide))*run.thin/wide;
		light += glow*thread*step(0.,up+.4*pixel.y)*hall_climb(run,up,p.y);
		// Now and then one of them lets a drop go.
		float fall = fract(seconds*(.05+.05*run.luck)+hall_chance(run.cell));
		float drop = exp(-pow((up-run.top*(1.-fall*9.))/(.0016+.4*pixel.y),2.))*step(fall,.111);
		light += .22*glow*thread*drop*step(0.,up)*step(.27,run.luck)*smoothstep(.004,.03,fall);
		// What lands on the saddle spreads and jumps.
		float splash = .0050+.0035*run.luck;
		vec2 flat_ = vec2(splash,.0011)+.45*pixel;
		vec2 foot = vec2(run.off,up+.0006)/flat_;
		light += 1.5*glow*step(.27,run.luck)*exp(-dot(foot,foot))*splash*.0011/(flat_.x*flat_.y)*(.5+.5*hall_ragged(p.x*900.+seconds*3.));
	}

	// Spray stands on the plate in beads, thick above the gap and thin a hand higher.
	for (int k=0; k<2; k++) {
		float size = k==0 ? .0083 : .0047;
		vec2 grid = vec2(p.x+.31*size*floor(up/size),up)/size;
		float cell = dot(floor(grid),vec2(17.3,59.7))+float(k)*733.;
		vec2 at = (fract(grid)-.22-.56*vec2(hall_chance(cell),hall_chance(cell+.37)))*size;
		float r = size*(.05+.11*pow(hall_chance(cell+.71),3.));
		vec2 wide = vec2(r)+.45*pixel;
		light += step(.0235,p.y)*step(.80,hall_chance(cell+.19)+.52*exp(-up/.040)*glow)*glow*(.03+.80*exp(-up/.026))*exp(-dot(at/wide,at/wide))*r*r/(wide.x*wide.y);
	}

	float ends = smoothstep(.4655,.4600,abs(p.x));
	vec3 seen = HALL_SKY*hall_power.x*light*ends*vec3(1.12,1.04,1.);
	seen += vec3(.0016,.0017,.0018)*rubber;
	ALBEDO = hall_encode(seen);
	ALPHA = clamp(rubber+between(p.y,SADDLE,lip,pixel.y),0.,1.)*ends;
}
