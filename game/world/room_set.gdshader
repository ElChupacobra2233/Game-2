shader_type spatial;
#define ROOM_OWN_VERTEX
#define ROOM_FAR	// All of it stands along the walls.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_tide.gdshaderinc"
// Everything hard that stands along the walls, joined into one mesh when the
// room is furnished. tools/station/room_set.py says what a vertex carries: its
// shelter and dirt in COLOR.rgb, its exposure in COLOR.a (0 on an arris), UV in
// metres along and down the sheet of its finish, the number of its stock in
// UV2.x and the grease of hands in UV2.y, or below zero how far rust and knocks
// have got there. The sheets are those of the hall, because the county bought its
// furniture and its paint in one place.
uniform sampler2D steel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plated : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plated_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.

const vec2 STEEL_SHEET = vec2(.76,1.42);
const vec3 STOVED = vec3(.1120,.1180,.1100);	// The enamel of that sheet, linear.
const vec3 PRIMER = vec3(.115,.088,.060);
const vec3 RUST = vec3(.092,.036,.015);
const vec3 DUST = vec3(.098,.090,.074);

// Linear colour of each stock, in the order of STOCK in room_set.py: grey,
// green, brown, iron, nickel, brass, seal, bakelite, ivory, varnish, fir,
// cream, oxblood, alloy, chrome, zinc, stove, hammer, glass, felt, lens,
// panel, counter, signal, brushed.
const vec3 COAT[25] = {
	vec3(.235,.226,.176),vec3(.088,.122,.076),vec3(.168,.100,.053),vec3(.062,.063,.058),vec3(.47,.45,.40),
	vec3(.50,.36,.19),vec3(.021,.020,.018),vec3(.032,.022,.0165),vec3(.44,.37,.235),vec3(3.9,3.6,3.25),
	vec3(1.35,1.40,1.40),vec3(.40,.35,.245),vec3(.185,.030,.019),vec3(.38,.37,.34),vec3(.56,.55,.52),
	vec3(.32,.325,.315),vec3(.032,.032,.030),vec3(.215,.228,.206),vec3(.020,.022,.021),vec3(.088,.096,.078),vec3(.47,.47,.41),
	vec3(.330,.345,.312),vec3(4.7,4.3,3.85),vec3(.30,.027,.016),vec3(.335,.335,.245)};
// What it is (0 enamel, 1 plated, 2 timber, 3 moulded, 4 wood under a brush),
// its gloss, how much of it is metal and how much dust stays on it.
const vec4 MAKE[25] = {
	vec4(0.,.50,0.,.55),vec4(0.,.46,0.,.55),vec4(0.,.48,0.,.55),vec4(0.,.55,0.,.50),vec4(1.,.26,1.,.30),
	vec4(1.,.36,1.,.30),vec4(3.,.74,0.,.45),vec4(3.,.34,0.,.35),vec4(3.,.52,0.,.30),vec4(2.,.42,0.,.12),
	vec4(2.,.60,0.,.40),vec4(0.,.44,0.,.50),vec4(0.,.36,0.,.10),vec4(1.,.42,1.,.35),vec4(1.,.22,1.,.20),
	vec4(1.,.46,.5,.40),vec4(0.,.62,0.,.45),vec4(0.,.44,0.,.45),vec4(3.,.10,0.,.20),vec4(3.,.92,0.,.40),vec4(3.,.30,0.,.0),
	vec4(0.,.42,0.,.45),vec4(2.,.44,0.,.16),vec4(0.,.34,0.,.10),vec4(4.,.46,0.,.40)};
// What stood here when the river came in: the files, the counter, the pipes and
// the frames on the walls. Rack, cart and set came later.
const float STOOD[25] = {1.,1.,1.,0.,1.,1.,0.,0.,0.,1.,1.,1.,0.,0.,0.,1.,0.,0.,0.,0.,0.,1.,1.,0.,1.};

// Two of the ceiling lights work. A rod or a rolled edge thinner than a few
// pixels shows their lens as one hard line, and no single normal in the pixel
// finds it. So the line itself is looked for: where it falls on the round, how
// much of the pixel it fills and how far the polish draws it out.
const vec2 LIGHTS[2] = {vec2(.617,.865),vec2(-1.850,2.575)};
const vec3 LENS = vec3(.579,2.829,.2525);	// Half its length, its height, half its width.
const float LENS_GLOW = .36;				// Its strength in GLOW in office_light.py.

float lens_line(vec3 p, vec3 v, vec3 g, vec3 swing, float turn, float gloss) {
	vec3 t = room_unit(swing-g*dot(g,swing),vec3(0.,1.,0.));
	vec3 a = cross(g,t);
	float lobe = gloss*gloss+.02, sum = 0.;
	vec3 from = vec3(0.);
	for (int i=0; i<2; i++) {
		vec3 l = vec3(LIGHTS[i].x,LENS.y,LIGHTS[i].y)-p;
		// The place on the lens that this round mirrors best.
		float need = -dot(v,a)*length(l)-dot(l,a);
		float s = clamp(need*a.x/(a.x*a.x+.04),-LENS.x,LENS.x);
		l += vec3(s,0.,clamp((need-s*a.x)*a.z/(a.z*a.z+.04),-LENS.z,LENS.z));
		float far = length(l);
		l /= far;
		vec3 h = normalize(l+v), w = room_unit(t-l*dot(l,t),t);
		float across = .5*(abs(w.x)*LENS.x+abs(w.z)*LENS.z)/far, along = .5*(abs(a.x)*LENS.x+abs(a.z)*LENS.z)/far;
		float miss = dot(h,a)/lobe, at = atan(dot(h,t),dot(h,g)), wide = across+lobe;
		float fill = max(0.,min(turn,at+wide)-max(-turn,at-wide))/(2.*turn);
		float one = fill*across/wide*along/(along+lobe)*exp(-miss*miss);
		sum += one;
		from += l*one;
	}
	if (sum<.0004) return 0.;
	// Whatever stands in the way has turned the light of the tubes as well.
	vec3 lean = room_tile(false,clamp((p+g*.036-ROOM_FIELD_ORIGIN)/ROOM_FIELD_SPAN,vec3(.004),vec3(.996)),2.).rgb*2.-1.;
	return sum*smoothstep(.02,.40,dot(lean,from)/sum);
}

varying flat vec3 coat;
varying flat vec4 make;
varying flat float number;
varying flat float stood;

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	int k = clamp(int(UV2.x+.5),0,24);
	coat = COAT[k];
	make = MAKE[k];
	number = float(k);
	stood = STOOD[k];
}

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,1.,0.));
	vec3 p = room_position;
	vec2 at = UV, dx = dFdx(UV), dy = dFdy(UV);
	// The sheet's own axes, found again in the room.
	vec3 px = dFdx(p), py = dFdy(p);
	// Products of two pixel steps are tiny. Lift them over what room_unit() takes for nothing.
	float turned = dx.x*dy.y-dx.y*dy.x < 0. ? -1e4 : 1e4;
	vec3 along = room_unit((px*dy.y-py*dx.y)*turned,vec3(1.,0.,0.));
	vec3 down = room_unit((py*dx.x-px*dy.x)*turned,vec3(0.,-1.,0.));
	float size = length(abs(dx)+abs(dy));
	float near = 1.-smoothstep(.0012,.0038,size);
	vec4 pores = (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
	vec2 loose = vec2(1.15,1.9);
	float patchy = textureGrad(grit,at.yx*loose+.23*number,dx.yx*loose,dy.yx*loose).z;
	vec4 shade = clamp(COLOR,0.,1.);
	// Shelter keeps the shine down as well. Dirt has a colour, shelter has none.
	vec3 tone = room_linear(shade.rgb);
	float open = max(max(tone.r,max(tone.g,tone.b)),.004);
	tone /= open;
	// An arris finer than a pixel is read past its rim. Do not let it chip there.
	float thin_edge = length(vec2(dFdx(COLOR.a),dFdy(COLOR.a)));
	float arris = (1.-shade.a)*clamp(1.2-.62*thin_edge,.30,1.), grease = clamp(UV2.y,0.,1.), hurt = clamp(-UV2.y,0.,1.);
	float rough = make.y, metal = 0.;
	vec2 slope = vec2(0.);
	vec3 colour;
	vec3 tide = room_tide(p,length(vec2(px.y,py.y)))*stood;
	float bright = .04;		// What a worn edge mirrors.
	if (make.x<.5) {
		// Paint on iron. The sheet gives any colour its streaks and runs, and its
		// chips and rust as they are.
		vec2 uv = at/STEEL_SHEET, gx = dx/STEEL_SHEET, gy = dy/STEEL_SHEET;
		vec4 paint = textureGrad(steel,uv,gx,gy);
		vec4 shape = textureGrad(steel_relief,uv,gx,gy);
		vec3 worn = room_linear(paint.rgb);
		// The sheet shows a door between two posts, and the door is another batch of
		// the same grey. Nothing in here was cut at that seam.
		float seam = abs(fract(uv.x+.2829)-.5)*STEEL_SHEET.x;
		worn /= mix(vec3(1.),vec3(1.185,1.280,1.385),1.-smoothstep(.153,.179,seam));
		float bare = 1.-shape.b;
		float rub = arris*(.72+.70*patchy);
		float thin = smoothstep(.16,.62,rub+.35*(paint.a-.45)+.10*pores.z);
		float gone = smoothstep(.50,.66,rub+.62*(paint.a-.45)+.16*pores.z);
		colour = mix(coat*worn/STOVED,worn,smoothstep(.42,.90,bare));
		colour *= 1.+.34*thin;
		vec3 under = mix(PRIMER,RUST,smoothstep(.46,.62,patchy+.12*pores.z));
		colour = mix(colour,under,.85*gone*(1.-.5*smoothstep(.75,1.,arris)));
		slope = (shape.rg*2.-1.)+pores.xy*.05;
		rough = clamp(paint.a+.6*(make.y-.52)*shape.b+.06*pores.w-.22*thin,.2,.92);		// Where it is rubbed it is polished.
		rough = mix(rough,.40,gone);
		// Rust and knocks go through the coat in flakes with a hard rim. It has
		// run out over the paint round them, and they are oldest in the middle.
		float weak = patchy+.95*hurt+.10*tide.z-1.02+.07*pores.z+.25*(paint.a-.45);
		float soft = .6*fwidth(weak);
		float off = smoothstep(-soft,.012+soft,weak), deep = smoothstep(.030,.085+soft,weak);
		vec3 rust = mix(vec3(.128,.056,.022),vec3(.040,.021,.013),smoothstep(.10,.34,weak+.10*pores.w+.05*pores.z));
		colour *= mix(vec3(1.),vec3(.80,.66,.50),.8*smoothstep(-.13,.0,weak)*step(.02,hurt));
		colour = mix(colour,mix(PRIMER*1.35,rust,deep),off*.95);
		colour *= 1.-.45*off*(1.-smoothstep(.012,.035+2.*soft,weak));
		rough = mix(rough,.90,off);
		slope += pores.xy*.30*off;
		gone *= 1.-off;
		metal = .45*gone*smoothstep(.55,.9,arris);
		bright = mix(.04,.42,gone*(1.-.6*tide.y));
		open *= shape.a;
	} else if (make.x<1.5) {
		vec4 worn = textureGrad(plated,at*3.125,dx*3.125,dy*3.125);
		vec4 shape = textureGrad(plated_relief,at*3.125,dx*3.125,dy*3.125);
		slope = (shape.rg*2.-1.)*1.2;
		float bare = max(shape.b,smoothstep(.3,.9,arris+.3*(shape.b-.5)));
		float held = smoothstep(.45,.92,arris+.16*(shape.b-.5));
		if (number==5.) {
			// Brass that nobody polished. Thirty-six years of thumbs did, in places.
			colour = room_linear(worn.rgb)*vec3(.80,.73,.60);
			colour = mix(colour,vec3(.52,.37,.19),.72*held);
			rough = mix(worn.a-.12,.24,held);
			bare = mix(.70+.20*bare,1.,held);
		} else {
			// Plating goes grey, then brown where it has gone.
			colour = mix(vec3(.060,.046,.034),coat*.86+.02,.22+.70*bare);
			rough = clamp(make.y+.75*(worn.a-.40),.16,.85);
			colour = mix(colour,coat*1.18+.03,.8*held);
			rough = mix(rough,.55*make.y,.8*held);
		}
		// What stood in the river has never been bright again.
		bare *= 1.-.55*tide.y*(.6+.8*patchy);
		colour = mix(colour,vec3(.062,.047,.033),.55*tide.y*smoothstep(.30,.62,patchy));
		rough = mix(rough,.62,.5*tide.y);
		// Zinc is a dull grey skin and hardly a mirror.
		metal = (.25+.70*bare)*make.z;
		bright = dot(colour,vec3(.25,.5,.25))*metal;
		open *= shape.a;
	} else if (make.x<2.5 || make.x>3.5) {
		vec2 scale = vec2(.625,2.5);
		vec4 wood = textureGrad(timber,at*scale,dx*scale,dy*scale);
		if (make.x<2.5) {
			vec4 shape = textureGrad(timber_relief,at*scale,dx*scale,dy*scale);
			slope = shape.rg*2.-1.;
			open *= shape.a;
			float bare = smoothstep(.42,.72,arris+.55*(wood.a-.5)+.12*pores.z);
			colour = mix(room_linear(wood.rgb)*1.2*coat,vec3(.105,.062,.036)*max(1.,.7*coat.r),.6*bare);
			rough = mix(clamp(wood.a+make.y-.42,.2,.95),.50,.6*smoothstep(.3,.8,arris));
		} else {
			// Two coats of kitchen enamel, laid on thick along the grain with a
			// wide brush. The hairs show as ridges, and dirt has settled between.
			// One turn of the sheet is as wide as a door, or it would look woven.
			float hair = dot(wood.rgb,vec3(1.3,2.0,1.4))-.576+.5*(wood.a-.73);
			vec2 stroke = vec2(.17,3.7);
			vec4 brush = textureGrad(grit,at*stroke,dx*stroke,dy*stroke)*2.-1.;
			float fades = 1.-smoothstep(.0014,.0042,size);
			colour = coat*(1.+.55*hair+.05*brush.z*fades)*mix(vec3(1.),vec3(.95,.90,.79),smoothstep(.40,.80,patchy));
			slope.y += (.05+.20*patchy)*brush.w*fades+.09*brush.z;
			rough = clamp(make.y+.14*brush.z*fades+.10*(patchy-.5),.2,.95);
			// It comes off in splinters, down to the green of 1961 and the wood.
			float weak = patchy+.92*hurt+.62*smoothstep(.25,.95,arris)+.04*tide.z-1.10+.10*brush.w+.07*pores.z;
			float soft = .6*fwidth(weak);
			float off = smoothstep(-soft,.012+soft,weak), deep = smoothstep(.06,.09+soft,weak);
			colour = mix(colour,mix(vec3(.092,.112,.078),room_linear(wood.rgb)*2.6,deep),off);
			colour *= 1.-.40*off*(1.-smoothstep(.012,.035+2.*soft,weak));
			rough = mix(rough,.84,off);
			// Fingers have gone round the knob for thirty years and wiped the paint grey.
			float held = smoothstep(.34,.78,.72*grease+.42*patchy+.12*brush.w);
			colour = mix(colour,colour*vec3(.36,.31,.25),.80*held);
			rough = mix(rough,.33,.7*held);
			grease = 0.;
		}
	} else {
		// Rubber, bakelite and ivory go grey with dust in the pores, and the
		// corners go first.
		vec4 worn = textureGrad(plated,at*1.7,dx*1.7,dy*1.7);
		float spot = clamp(1.6*worn.a-.5,0.,1.);
		colour = mix(coat,mix(vec3(.050,.045,.037),coat*vec3(.62,.52,.38),step(.1,coat.r)),.10+.22*spot);
		rough = clamp(make.y+.25*(spot-.4)-.12*arris,.08,.95);
		slope = pores.xy*.05;
	}
	// Hands leave a skin of their own on everything they come back to.
	float smear = grease*smoothstep(.20,.75,patchy+.18*pores.z+.25*grease);
	colour = mix(colour,colour*vec3(.66,.61,.54),.60*smear);
	rough = mix(rough,.36,.6*smear);
	colour *= tone;
	// The river stood up to here. It took the gloss and left a line.
	colour *= mix(vec3(1.),vec3(.80,.74,.65),tide.y*(make.x==1. ? .3 : 1.));
	rough += .10*tide.y;
	colour = mix(colour,SILT*(.88+.3*pores.z),.82*tide.x);
	rough = mix(rough,.94,.8*tide.x);
	metal *= 1.-tide.x;
	slope += tide_blisters(at,make.x==1. ? 0. : tide.z,length(vec2(px.y,py.y)))*vec2(1.,1.);
	// Nobody has wiped a top in years. Dust lies thinner where things are moved.
	float lying = make.w*smoothstep(.62,.96,g.y)*(1.-.7*smoothstep(.2,.7,arris))*(.55+.75*patchy+.25*pores.z);
	lying = clamp(lying,0.,.85);
	colour = mix(colour,DUST,lying);
	rough = mix(rough,.93,lying);
	metal *= 1.-lying;
	slope *= 1.-.6*lying;
	vec3 n = normalize(g*sqrt(max(1.-dot(slope,slope),.05))+along*slope.x-down*slope.y);
	vec3 glint = vec3(0.);
	vec3 swing_x = dFdx(room_normal), swing_y = dFdy(room_normal);
	float turn = .5*(length(swing_x)+length(swing_y));
	float least = metal>.3 ? .012 : .05;	// Paint is no mirror unless it is an edge.
	if (turn>least && open>.12 && room_power.y>.01) {
		vec3 v = normalize(CAMERA_POSITION_WORLD-p);
		float line = lens_line(p,v,g,dot(swing_x,swing_x)>dot(swing_y,swing_y) ? swing_x : swing_y,min(turn,1.45),clamp(rough,.12,.7));
		glint = mix(vec3(1.),colour/max(max(colour.r,max(colour.g,colour.b)),.02),metal)*max(bright,.04)
				*ROOM_TUBES*LENS_GLOW*room_power.y*line*smoothstep(least,3.*least,turn)*(1.-lying)*smoothstep(.12,.5,open);
	}
	NORMAL = room_unit((VIEW_MATRIX*vec4(n,0.)).xyz,NORMAL);
	ROOM_SURFACE(colour,rough,metal,open,glint)
}
