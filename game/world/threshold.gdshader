shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://storm/rain.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
// Wired glass in the south door, read from the room outwards: a dry face, the
// mesh, a wet face, somebody, the rain, the storm. Water and weather are drawn
// by tools/station/pane_plate.py, the figure by tools/station/visitor_plate.py.
// The visitor is only ever the absence of light. All of it is linear until
// the end.

uniform sampler2D beads : repeat_disable, filter_linear_mipmap;	// slope, light let through, open sky gathered
uniform sampler2D runs : repeat_disable, filter_linear_mipmap;	// offset from the track, lag, track. What mists over first
uniform sampler2D sky : repeat_enable, filter_linear_mipmap;	// cloud, cloud under lightning, two forks
uniform sampler2D rain : repeat_enable, filter_linear_mipmap;	// far, middle, near, ripple
uniform sampler2D drops : repeat_enable, filter_linear_mipmap;	// slope, height, order of drying. Shared with the floor
uniform sampler2D body : repeat_disable, filter_linear_mipmap;	// light past the figure: near, soft, far. Wet cloth
uniform sampler2D palm : repeat_disable, filter_linear_mipmap;	// light past the hand: pressed, held off. Skin, water held up
uniform sampler2D left : repeat_disable, filter_linear_mipmap;	// glass wiped clear, beads round it, drips. The arm once it hangs
uniform vec4 contact = vec4(0.);	// shape, pressure, water displaced, retreat
uniform vec4 storm = vec4(.85,.38,0.,1.);	// rain, flood, lightning, mains
uniform float water_time = -1.;
uniform float strike = 0.;	// Which channel the last flash took.
uniform float oilskin = 0.;	// 1 when the coat out there is the yellow one

const vec2 PANE = vec2(.782,.784);
const vec2 OPEN = vec2(.378,.378);	// half the daylight between the gaskets
const vec3 COLD = vec3(.350,.588,1.);
const vec3 PALE = vec3(.500,.715,1.);	// the break in the cloud, as a drop gathers it
const float LANES = 32.;
varying vec3 point;
varying vec3 wet;		// normal of the water, seen from inside
varying vec3 catches;	// wire, drops, falling rain
varying float cloth;	// wet oilskin behind it all, from the collar down

void vertex() {
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_position = point;
}

// Which way the outside is seen through a slope of the water. Up is positive.
vec2 bend(vec2 s) {
	vec3 d = refract(vec3(0.,0.,1.),normalize(vec3(s,-1.)),1.333);
	return d.xy/max(d.z,.25);
}

// The generator reads a standing bead the same way.
vec2 lens(vec2 s) {
	vec2 e = bend(s);
	float above = e.y>0. ? 1.+1.6*smoothstep(.02,.50,e.y) : exp(e.y*7.);
	above *= 1.-.70*smoothstep(.10,.60,abs(e.x));
	vec2 q = (e-vec2(.05,.36))/vec2(.21,.15);
	above += 13.*exp(-dot(q,q));
	float straight = exp(-dot(e,e)*34.6)*min(above,1.);
	return vec2(straight,max(above-straight,0.))*(1.-smoothstep(.95,1.14,length(s)));
}

// Fine drops, drawn larger the further away the pane is, so that they stay about
// two pixels wide. Slope, and whether there is one here.
vec3 spatter(vec2 m, float octave) {
	vec4 d = textureLod(drops,m/(.5*exp2(octave))+vec2(.37,.61)*octave,1.2);
	return vec3((d.rg*2.-1.)*vec2(1.,-1.),smoothstep(.03,-.03,d.a-.40-.30*storm.x));
}

void fragment() {
	vec2 m = (UV-.5)*PANE;
	vec3 ray = normalize(point-CAMERA_POSITION_WORLD);
	vec2 through = clamp(-ray.xy/max(.16,abs(ray.z)),vec2(-1.9),vec2(1.9));
	float px = max(length(dFdx(m)),length(dFdy(m)));
	float seconds = water_time<.0 ? TIME : water_time;
	float t = runoff_phase(seconds);

	// Standing water, and the film that never stops draining between it.
	vec4 bead = texture(beads,UV,-.3);
	vec2 slope = (bead.rg-.5)*3.;
	float straight = bead.b;
	float open = bead.a*8.;
	// From across the hall a bead is a point that glares, not a grey average.
	float across = smoothstep(.0009,.0034,px);
	open = max(0.,mix(open,.15+(open-.17)*1.9,across));
	straight = max(0.,1.-(1.-straight)*(1.+1.35*across));
	if (px<.004) slope.x += (textureLod(rain,vec2(m.x*1.9+.13,m.y*.55-t*.021),max(0.,log2(px*973.))).a-.5)*.16*(1.-smoothstep(.0008,.004,px));

	// Glass that skin has wiped, and what ran from under it.
	vec4 track = texture(runs,UV);
	vec4 mark = texture(left,vec2((m.x+.405)/.36,(m.y+.115)/.48));
	float gone = 1.-contact.z;
	float clear = mark.r*smoothstep(track.a*.72,track.a*.72+.28,contact.z);
	float ran = mark.b>.004 ? smoothstep(-.02,.02,gone*1.5-(1.-mark.b)) : 0.;
	ran *= smoothstep(.02,.25,contact.z)*smoothstep(0.,.12,contact.z-contact.y);	// only once the hand has gone
	float cleared = clamp(clear+ran*.85,0.,1.);
	open = mix(open,mark.g*2.6*smoothstep(0.,.3,contact.z)*mix(.22,1.,gone+1.-contact.y),max(cleared,mark.g*step(.001,contact.z)));
	straight = mix(straight,1.,cleared);
	slope *= 1.-cleared;

	// Heavy drops gather under the gasket, let go and run down a track.
	// Halfway between two tracks their numbers must not blend, or drops
	// flicker up there that belong to neither.
	vec3 way = texelFetch(runs,ivec2(UV*1024.),0).rgb;
	float lane = way.b*LANES;
	if (abs(track.b*LANES-lane)<.1) way = track.rgb;
	float dx = (way.r-.5)*.024;
	vec3 luck = fract(vec3(lane*.7391,lane*.4177,lane*.8713)+.137);
	// No two tracks bend alike.
	dx += (textureLod(rain,vec2(lane*.317,m.y*.62+luck.x),3.).a-.5)*.024*smoothstep(.40,.30,abs(m.x));
	float cycle = t*(.034+.050*luck.x)+luck.y;
	float turn = floor(cycle);
	vec2 start = fract(vec2(turn*.618+luck.z,turn*.381+luck.x*3.1));
	float go = clamp((cycle-turn-.40)/.60,0.,1.);
	// Two or three run at a time, the rest of the pane stands still. Each of them
	// stops where it hangs on, waits for a neighbour and goes on heavier.
	float runs_now = step(.83,fract(sin(lane*12.9898+turn*78.233)*43758.547));
	float hold = .30+.34*start.x;
	float waits = smoothstep(0.,hold,go)*.42+smoothstep(hold+.20,1.,go)*.58;
	float fall = mix(waits*waits*(1.6-.6*waits),waits,.35);
	float tip = -.40+.34*start.x*start.x+fall*1.03;
	float w = (.0022+.0012*start.y)*(1.+.35*smoothstep(hold+.10,hold+.24,go));
	float behind = tip+(way.g-.5)*.030-m.y;
	vec2 q = vec2(dx,-behind)/w;	// down is positive
	float egg = q.y>0. ? 1.08 : 1.75;
	float r = length(vec2(q.x,q.y/egg));
	float aa = clamp(px*.75/w,.05,4.);
	float ready = runs_now*smoothstep(0.,.03,go)*(1.-smoothstep(.985,1.,go));
	float head = (1.-smoothstep(1.-aa,1.+aa,r))/max(1.,aa*.8);
	float thin = .44-.20*smoothstep(0.,.05,behind);
	float tail = (1.-smoothstep(thin-aa,thin+aa,abs(q.x)))*smoothstep(0.,w,behind)*(1.-smoothstep(.004,.042+.024*start.y,behind))/max(1.,aa*1.6);
	vec2 dome = vec2(-q.x,q.y/(egg*egg))/sqrt(max(1.95-r*r,.85));
	vec2 ridge = vec2(-q.x/thin*.24,-.05);
	vec2 seen = mix(lens(dome),vec2(.45,1.9),smoothstep(w*.5,w*1.6,px));
	// It takes standing beads along and leaves fresh ones a hand's breadth back.
	float swept = (1.-smoothstep(w,w*1.7,abs(dx)))*smoothstep(-w,0.,behind)*(1.-smoothstep(.052,.066,behind))*ready;
	straight = mix(straight,1.,swept);
	open *= 1.-swept;
	slope = mix(slope*(1.-swept),ridge,tail*ready);
	open += .28*tail*ready;
	straight = mix(straight,seen.x,head*ready);
	open = mix(open,seen.y,head*ready);
	slope = mix(slope,dome,head*ready);

	// From across the hall no single bead can be made out. What is left of them
	// is a tremble in the light, a frayed outline, and tracks that the eye can
	// follow all the way down.
	if (across>0.) {
		float size = log2(max(px*420.,1.));
		float whole = floor(size);
		vec3 fine_drop = mix(spatter(m,whole),spatter(m,whole+1.),smoothstep(.3,.7,size-whole));
		vec2 optics = lens(fine_drop.xy);
		float k = across*fine_drop.z*(1.-cleared)*(1.-max(head,tail)*ready);
		straight *= mix(1.,.42+.58*optics.x,k);
		open += .34*optics.y*k;
		slope = mix(slope,fine_drop.xy*.45,.8*k);
		// Most of them are used up before they reach the sill.
		float broken = textureLod(rain,vec2(lane*.137,m.y*1.7+luck.x),2.).a;
		float ends = -.12+.50*luck.y+.10*broken;
		float trail = across*step(.88,luck.z)*smoothstep(ends,ends-.16,m.y)*(1.-cleared)*(1.-ready*max(head,tail));
		// Water hangs on in it as a string of drops, dark above and bright below.
		float pearl = fract(m.y/max(.0090,px*4.)+luck.x*7.+9.*broken+2.3*sin(m.y*31.+lane));
		vec2 side = vec2(dx+px*.30,dx-px*.20)/max(.0010,px*.50);
		straight *= 1.-trail*exp(-side.x*side.x)*mix(.30,.80,smoothstep(.55,.95,pearl)+smoothstep(.35,.05,pearl));
		open += .95*trail*exp(-side.y*side.y)*smoothstep(.18,.42,pearl)*smoothstep(.86,.56,pearl)*(.35+.9*broken);
	}

	vec2 bent = bend(slope)*vec2(1.,-1.);
	vec2 look = through+bent;

	// The storm. Its cloud hangs close enough to slide a little as you move.
	vec2 at = m+look*.42;
	float lod = log2(max(px,.0004)*640.);
	vec4 cloud = textureLod(sky,at/1.6+.5,lod);
	vec2 broad = textureLod(sky,at*.71+vec2(seconds*.0031,.31),lod+2.).rg;
	float calm = cloud.r*cloud.r*(.50+1.25*broad.r);
	float lit = cloud.g*cloud.g*2.2;
	float flash = storm.z;
	float bolt = 0.;
	if (flash>.06) {
		// The capped flash of the reduced setting never gets this far.
		vec3 chance = fract(strike*vec3(.61803,.38197,.75488)+vec3(.5,.5,.75));
		// The channel is far brighter than anything a drop could throw aside, so
		// it stays one line right across the wet glass.
		vec2 line = (m+mix(look,through,.82)*.42)/1.6+.5+(chance.xy-.5)*vec2(.060,.026);
		vec2 fork = textureLod(sky,line,max(0.,lod-1.5)).ba;
		bolt = -log(1.-.98*(chance.z<.5 ? fork.x : fork.y));
		bolt = (.32*bolt+1.15*bolt*bolt)*smoothstep(.06,.34,flash);
	}

	// Rain between the step and the cloud.
	float lean = .035+.05*squall(seconds-.63,point.xz);
	vec2 fast = m+through*.9;
	fast.x += fast.y*lean;
	vec3 fine = textureLod(rain,vec2(fast.x*2.9,fast.y*1.15-fract(seconds*4.7)),max(0.,log2(px*1500.))).rgb;
	vec2 near = m+through*.42;
	near.x += near.y*lean*1.4;
	vec3 close = textureLod(rain,vec2(near.x*1.27+.31,near.y*.61-fract(seconds*3.9)),max(0.,log2(px*700.))).rgb;
	float streaks = .55*fine.r+.50*close.g+.35*close.b-.42;

	// Somebody, seen past the glass and that much air. Lower down the sheet is
	// thicker and spreads what stands behind it further.
	float low = smoothstep(.06,.385,m.y);
	float away = 1.75*(1.-contact.x);
	float held = 1.-contact.y;
	float raised = smoothstep(.30,.72,contact.x)*(1.-smoothstep(.2,.95,contact.w)*held);
	vec2 p = m+look*(.25+away)+vec2(.055,.012)*contact.w;
	vec4 shape = textureLod(body,vec2(p.x/1.2+.5,(p.y+.42)/1.2),max(0.,log2(px*853.)));
	float edge = max(mix(.26,.10,smoothstep(.1,.6,flash)),smoothstep(0.,.55,low));
	float past = mix(mix(shape.r,shape.g,max(edge,smoothstep(0.,.28,away))),shape.b,max(.72*smoothstep(.40,1.,low),smoothstep(.2,1.1,away)));
	if (raised<.999) past *= mix(textureLod(left,vec2((p.x+.405)/.36,(p.y+.115)/.48),max(0.,log2(px*2667.))).a,1.,raised);
	float there = smoothstep(0.,.42,contact.x)*exp(-away*.5);
	float shade = 1.-(1.-past)*there;
	float around = 1.-(1.-shape.b)*there;

	// One hand on the glass. The little finger lands first, the heel last. The
	// arm leads away from it and is gone within a hand's length.
	vec2 hand = m-vec2(-.226,.0995);
	float order = clamp(.42+hand.x*3.6+max(0.,hand.y+.01)*4.2,0.,1.);
	float touch = smoothstep(order*.55,order*.55+.45,contact.y);
	float gap = 1.-touch;
	float sunk = smoothstep(.060,.215,hand.y);
	vec2 g = m+look*(.004+.055*gap+max(0.,hand.y-.070)*.85)+vec2(.012,-.018)*held;
	g.y -= .19*smoothstep(.40,1.,held);
	vec4 skin = textureLod(palm,vec2((g.x+.405)/.36,(g.y+.115)/.48),max(0.,log2(px*2667.)));
	float block = 1.-(1.-mix(skin.g,skin.r,touch*(1.-.45*sunk)))*raised;
	float press = skin.b*touch*raised;

	float weather = .72+.40*storm.x;
	// Thick cloud. No part of it is much brighter than the next.
	float sky_glow = calm*1.30/(1.+2.6*calm);
	float beyond = sky_glow*weather*(1.+.55*streaks)+lit*flash*.17+bolt*2.7;
	float overhead = .22*weather+.40*flash;
	// The film is not quite clear, and warm skin leaves breath on cold glass.
	vec2 warm = (m-vec2(-.223,.064))/vec2(.118,.128);
	float mist = .50*exp(-dot(warm,warm)*(1.25-.7*track.a))*contact.z*smoothstep(.15,.90,1.-contact.y);
	float milk = 1.-(1.-(.070+.115*track.a+.05*low)*(1.-.80*flash))*(1.-mist);
	milk *= 1.-.94*cleared;
	float grease = 1.-.30*clear*(1.-.35*track.a);	// what skin leaves on it turns light aside
	float uneven = .74+.52*track.a;	// the film draws the light together and apart
	float light = (1.-milk)*straight*grease*uneven*beyond*shade*block;
	light += milk*(.80*overhead+.25*beyond)*mix(.40,1.,around)*mix(mix(.18-.08*skin.b*touch,.30,sunk),1.,block);
	// Light creeps round the fingers. The palm is too broad for that.
	light += (1.-block)*(1.-smoothstep(-.085,.005,hand.y))*(.022+.020*track.a)*overhead;
	light += shape.a*there*1.35*overhead*block;
	light += (.052*close.g+.030*close.b)*overhead*mix(.42,1.,around)*block;	// rain on this side of the coat

	// What the drops gather comes from the whole sky and is paler than the
	// cloud right behind them. Water on the sill sees past whoever is there.
	// It stands there in drops, with dry gasket between them.
	float sill = .32*smoothstep(.364,.372,m.y)*smoothstep(.42,.60,textureLod(rain,vec2(m.x*3.1+.17,.31),2.).a);
	float spark = open*1.36*mix(.050+.10*smoothstep(.9,2.2,open)+sill,.76,around)*mix(mix(.07,.55,sunk)+sill,1.,block)*(1.-press);
	spark += skin.a*touch*raised*3.2*(1.-sunk);
	// Each finds the brightest cloud near where it hangs, and lightning
	// blows out what is behind the coat before the drops in front of it.
	float nearby = smoothstep(.02,.42,calm);
	float glare = smoothstep(.1,.5,flash);
	// What has crept under the gasket hardly shows.
	vec2 rim = smoothstep(vec2(.362),vec2(.374),abs(m));
	spark *= 1.-.75*max(rim.x,m.y<0. ? rim.y : 0.);
	spark *= overhead*mix(1.-.36*glare,mix(.66-.10*glare,2.35,nearby),around);
	if (!FRONT_FACING) {	// from the step there is only a dark hall
		light = .55*milk*overhead;
		spark = .22*open*overhead;
	}
	vec3 colour = COLD*light+mix(PALE,vec3(.71,.84,.96),1.-around)*spark;

	// Wire cast into the glass, never quite straight. The eye rests on the
	// water behind it, so it is soft, and a drop at its back throws it aside.
	vec2 mesh = m+through*.0030+bent*.0034;
	mesh += .00070*vec2(sin(m.y*47.+m.x*19.)+.6*sin(m.y*113.-m.x*31.),sin(m.x*53.-m.y*23.)+.6*sin(m.x*97.+m.y*41.));
	mesh = vec2(mesh.x+mesh.y,mesh.x-mesh.y)*32.;	// inch diamonds
	float mp = px*45.3;
	vec2 d = abs(fract(mesh)-.5);
	vec2 half_wide = .0105+.0060*(1.-smoothstep(vec2(.0),vec2(.045),d.yx));	// welded where two cross
	float soft = .00062+mp*mp*.15;
	vec2 line = min(vec2(1.),half_wide*.80/sqrt(soft))*exp(-d*d/(2.*soft));
	float plain = 1.-smoothstep(.3,.6,mp);
	// Here and there the water behind a wire hides it. The sheet is never flat
	// over one, which shows from further off than the wire does.
	vec2 worn = .52+.30*sin(mesh.yx*vec2(.71,.93)+mesh*vec2(1.93,2.31))+.24*sin(mesh.yx*vec2(1.47,1.21)-mesh*vec2(.83,1.27)+track.a*2.);
	line *= (.10+1.02*worn)*(1.+1.5*across);
	float wire = max(line.x,line.y)*plain;
	vec2 dent = (1.-smoothstep(vec2(.01),vec2(.055+mp*.62),d))*worn;
	float bump = max(dent.x,dent.y)*plain;
	vec3 lamp = HALL_LAMP-point;
	float far_off = length(lamp);
	float reach = max(-lamp.z,0.)/(far_off*far_off*far_off)*storm.w;
	colour *= (1.-.86*wire)*(1.-mix(.03,.22,smoothstep(.0004,.0024,px))*bump);
	colour += HALL_CAGE*reach*(.030*wire+.0022);
	colour += vec3(.0094,.0095,.0096)+vec3(.0012,.0009,.0007)*press;
	// Skin so close to the glass takes some of the lantern.
	colour += HALL_CAGE*reach*.0013*(1.-block)*(1.-smoothstep(.02,.115,hand.y))*(.55+.45*skin.b+.35*track.a);
	// Every drop is a small mirror too, and somewhere in it the lantern stands.
	vec2 facing = (vec2(ray.x,ray.y)+vec2(-lamp.x,-lamp.y)/far_off)/1.333;
	facing /= sqrt(1.-dot(ray.xy,ray.xy)*.5627)+sqrt(1.-dot(lamp.xy,lamp.xy)/(far_off*far_off)*.5627);
	vec2 miss = vec2(slope.x,-slope.y)-facing;
	float ember = mix(.34*exp(-dot(miss,miss)*24.),.10*open*smoothstep(.45,.95,reach),smoothstep(.0005,.0018,px))*(1.-straight);
	if (FRONT_FACING) colour += HALL_CAGE*reach*ember;

	// The lantern again, standing in the dry face.
	vec3 back = vec3(ray.xy,-ray.z);
	float along = dot(lamp,back);
	vec3 off = lamp-back*along;
	float polish = .045+.55*pow(1.-min(1.,abs(ray.z)),5.);
	float bars = .30+.70*smoothstep(.10,.32,abs(fract(off.x*41.+.5)-.5));
	colour += HALL_CAGE*storm.w*step(0.,along)*polish*(9.*bars*exp(-dot(off,off)*640.)+.55*exp(-dot(off,off)*46.));

	vec3 shown = hall_encode(colour);
	// The mirrored eye below the wet floor needs the real strength of the
	// sky, not what the film can show of it.
	if (CAMERA_POSITION_WORLD.y<0.) shown *= 1.+3.*smoothstep(.08,.6,shown.b);
	EMISSION = hall_grain(shown,FRAGCOORD.xy);
	ALBEDO = vec3(0.);
	ROUGHNESS = .3;
	hall_seen = colour;
	wet = normalize(NORMAL+(VIEW_MATRIX*vec4(-slope.x,slope.y,0.,0.)).xyz);
	catches = vec3(wire,1.-straight,(.6*close.g+.4*close.b)*block);
	// Down is positive. The hood stays black, and so does whatever is in it.
	cloth = 0.;
	if (oilskin>0. && FRONT_FACING) cloth = oilskin*there*(1.-past)*block*smoothstep(-.06,.06,p.y)*(.30+3.*shape.a)*(1.-.7*wire)*mix(.55,1.,straight);
}

// The torch finds the wire, the water and its own reflection. It does not find
// whoever is there: a black coat against the sky stays black behind a lit pane.
// Only on the last night of the town it is a yellow one (oilskin).
void light() {
	if (torch_is(SPECULAR_AMOUNT)) {
		vec3 beam = 3.*torch_falling(hall_position)*torch_shade(hall_position,ATTENUATION);
		vec3 middle = normalize(LIGHT+VIEW);
		float facing = max(dot(NORMAL,LIGHT),0.);
		float mirror = max(dot(NORMAL,middle),0.);
		float glint = pow(max(dot(wet,middle),0.),70.)*catches.y;
		float sum = facing*(.0075*catches.x+.00004+.0004*catches.z)+.045*glint;
		sum += .42*pow(mirror,3800.)+.00025*pow(mirror,50.);
		vec3 coat = vec3(1.,.62,.05)*cloth*facing*.050;
		SPECULAR_LIGHT += hall_step(beam*(sum+coat),SPECULAR_AMOUNT);
	}
}
