shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The gap under the front door. A rubber lip hangs down to the saddle, chewed by
// thirty-six years of mops and torn where boots kick it. The step behind it is
// under water and has the sky in it. Rain that gets round the glass runs down
// the plate, crosses the gap and ends on the saddle. All of it is only seen
// against that light, and most of the light is where the lip is torn.
#include "res://world/hall_light.gdshaderinc"
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float water_time = 0.;
uniform float stood = 0.;	// Boots on the step.

const float SADDLE = .0056;
const vec2 BOOTS = vec2(.075,-.155);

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
	float torn = exp(-pow((p.x-.045)/.088,2.));
	float lip = .0118+.0012*sin(p.x*13.+.9)+.0030*(ragged(p.x*61.+40.)-.5)+.0016*(ragged(p.x*310.)-.5)+.0056*torn;
	lip -= .0090*smoothstep(.55,.90,ragged(p.x*17.+90.))*(1.-torn);
	lip = max(lip,SADDLE+.0004);

	// The step is never still, and towards the jambs the lip is whole.
	float rises = .45+1.5*ragged(p.x*46.+water_time*.9)*ragged(p.x*88.-water_time*.7+31.)+.10*sin(water_time*1.7+p.x*9.);
	float jambs = exp(-pow((p.x-.005)/.225,2.));
	float feet = max(smoothstep(.057,.046,abs(p.x-BOOTS.x)),smoothstep(.054,.043,abs(p.x-BOOTS.y)));
	float open = (1.-.995*stood*feet)*smoothstep(.4655,.40,abs(p.x));
	float behind = (.0026+.150*jambs*pow(ragged(p.x*9.+3.),1.5)+.66*torn)*rises*(.72+.5*storm.y)*open;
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
		light += step(k==0 ? .52 : .70,luck)*(.03*jambs+.8*behind+.35*open*pow(luck,8.))*exp(-dot(at/wide,at/wide))*r*r/(wide.x*wide.y);
	}
	// Runs. They start wherever the water found its way out of the frame, waver
	// down the plate, break into beads, and hang across the gap like threads.
	float glow = (.10+.66*exp(-pow((p.x-.045)/.150,2.)))*(1.-.75*stood*feet)*(.75+.35*storm.x);
	float up = p.y-SADDLE;
	for (int k=0; k<2; k++) {
		float pitch = k==0 ? .0730 : .1270;
		float cell = floor(p.x/pitch+float(k)*.37)+float(k)*57.;
		float luck = chance(cell*5.3+2.);
		float along = (fract(p.x/pitch+float(k)*.37)-.14-.72*chance(cell*3.7+9.))*pitch;
		float sway = .0015*sin(p.y*43.+cell*3.1)+.0006*sin(p.y*151.+cell*1.7);
		float thin = .00055+.0007*chance(cell*2.9);
		float wide = thin+.45*pixel.x;
		float thread = exp(-(along+sway)*(along+sway)/(wide*wide))*thin/wide;
		float top = .026+.175*pow(chance(cell*7.9),1.8);
		// The light climbs up in the water and is lost on the way.
		float climb = 1.1*exp(-max(up,0.)/.0085)+.30*exp(-max(up,0.)/(.022+.055*luck))+.022;
		float broken = .30+.9*ragged(p.y*74.+cell*19.)*ragged(p.y*190.+cell*3.)+2.2*smoothstep(.84,.98,ragged(p.y*150.+cell*7.));
		broken = mix(1.1,broken,smoothstep(.003,.012,up));
		// Now and then one of them lets a drop go.
		float fall = fract(water_time*(.05+.05*luck)+chance(cell));
		float drop = exp(-pow((up-top*(1.-fall*9.))/(.0016+.4*pixel.y),2.))*step(fall,.111);
		float runs = step(.40,luck)*glow;
		light += runs*thread*step(0.,up+.4*pixel.y)*smoothstep(top,top*.55,up)*(climb*broken+.5*drop);
		// What lands on the saddle spreads and jumps.
		vec2 foot = vec2(along+.0015*sin(SADDLE*43.+cell*3.1),up+.0006);
		vec2 flat_ = vec2(.0050+.0035*luck,.0011)+.45*pixel;
		light += .9*runs*exp(-dot(foot/flat_,foot/flat_))*(.0050+.0035*luck)*.0011/(flat_.x*flat_.y)*(.5+.5*ragged(p.x*900.+water_time*3.));
	}

	float ends = smoothstep(.4655,.4600,abs(p.x));
	vec3 seen = HALL_SKY*hall_power.x*light*ends*vec3(1.12,1.04,1.);
	seen += vec3(.0016,.0017,.0018)*rubber;
	ALBEDO = hall_encode(seen);
	ALPHA = clamp(rubber+between(p.y,SADDLE,lip,pixel.y),0.,1.)*ends;
}
