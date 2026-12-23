shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://world/figure_uniform.gdshaderinc"

// Every triangle of the relief has one finish (tools/station/relief.py):
//	UV			its number plus .125 and half its metal, and its roughness
//	UV2			cloth: the place on the sheet. Hair: across and along, in metres
//	CUSTOM0		how open it lies, how thin it is, which finger and how far down
uniform vec3 neck_axis = vec3(0.,1.,0.);
uniform bool under_glass=false;
uniform float cover=0.;
uniform float neck_lift = 0.;
uniform float hand_side = 0.;
uniform vec4 bend = vec4(0.);
varying vec3 p;
varying vec4 more;
global uniform vec4 storm_state;
// Where the lamp leaves its light on the desk: in front of her, low on her right.
const vec3 POOL = vec3(.43,.93,-.12);
const vec3 SODIUM = vec3(1.,.47,.17);
const float LAMPLIT = 3.4;
const float PANE = 1.1;
const float RIB = .0115;	// a rib of the county's cardigan, in metres
const float SHEET = 2.04;	// of cloth on the sheet

// Three joints of index, middle, ring and little finger: height and depth.
const vec2 JOINT[12] = {vec2(.0018,-.0814),vec2(-.0073,-.1208),vec2(-.0196,-.1412),
	vec2(.0040,-.0851),vec2(-.0045,-.1292),vec2(-.0187,-.1528),
	vec2(.0023,-.0796),vec2(-.0071,-.1199),vec2(-.0218,-.1409),
	vec2(-.0027,-.0702),vec2(-.0111,-.1010),vec2(-.0225,-.1164)};

void vertex() {
	p = VERTEX;
	more = CUSTOM0;
	if (hand_side!=0. && more.z>-.5) {
		int finger = int(more.z+.5);
		if (finger<4) {
			// The tip follows the middle joint and that one the knuckle.
			float down = more.w;
			float curl = bend[finger];
			vec3 turn = curl*vec3(1.,1.15,.62)*vec3(smoothstep(-.34,.26,down),smoothstep(.80,1.20,down),smoothstep(1.80,2.18,down));
			for (int i=2; i>=0; i--) {
				vec2 at = JOINT[finger*3+i];
				float c = cos(turn[i]);
				float s = sin(turn[i]);
				vec2 d = VERTEX.yz-at;
				VERTEX.yz = at+vec2(d.x*c+d.y*s,d.y*c-d.x*s);
				NORMAL.yz = vec2(NORMAL.y*c+NORMAL.z*s,NORMAL.z*c-NORMAL.y*s);
				TANGENT.yz = vec2(TANGENT.y*c+TANGENT.z*s,TANGENT.z*c-TANGENT.y*s);
			}
		}
	} else if (p.y>.558 && floor(UV.x)==3.) {
		// Blend the throat up from the still collar. The tilt follows
		// the skull while the axial turn stretches the surface gently.
		float mix_at = smoothstep(.559,.654,p.y);
		vec3 delta = (neck_axis-vec3(0.,1.,0.))*(p.y-.582);
		delta.y += neck_lift-dot(VERTEX.xz-vec2(0.,-.055),neck_axis.xz);
		VERTEX += delta*mix_at;
		NORMAL.y -= dot(NORMAL.xz,neck_axis.xz)*mix_at;
		NORMAL = normalize(NORMAL);
	}
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float rib(float x, float seed) {
	return fract(sin(x*12.9898+seed)*43758.5453);
}

float shade(vec2 centre, vec2 scale) {
	vec2 q = (vec2(abs(p.x),p.y)-centre)/scale;
	return exp(-dot(q,q));
}

// Skin of the face: what lack of sleep, light and fifty years have left.
vec3 complexion(vec3 colour, float mottled, float pores) {
	float front = smoothstep(.020,.060,-p.z);
	float socket = shade(vec2(.0305,.1330),vec2(.0200,.0135));
	float inner = shade(vec2(.0170,.1330),vec2(.0070,.0110));
	float bag = shade(vec2(.0310,.1150),vec2(.0150,.0050));
	float fold = shade(vec2(.0265,.0860),vec2(.0055,.0160));
	float corner = shade(vec2(.0245,.0650),vec2(.0045,.0050));
	float cheek = shade(vec2(.0420,.1000),vec2(.0190,.0150));
	float nose = shade(vec2(.0000,.1010),vec2(.0130,.0110));
	float x = abs(p.x);
	float round_lip = pow(max(1.-x*x/.000552,0.),.8);
	float lip = smoothstep(-.0010,.0008,min(.0680+.0088*round_lip-.0019*exp(-x*x*50000.)-p.y,p.y-.0680+.0100*round_lip))*smoothstep(.072,.078,-p.z);
	// Lashes, and the shadow they throw.
	float across = clamp((x-.0315)/.0140,-1.2,1.2);
	float open_eye = pow(max(1.-across*across,0.),.75);
	vec2 lash = p.y-.1293-.0010*across-vec2(.0046,-.0050)*open_eye;
	float margin = front*step(abs(across),1.15)*max(exp(-lash.x*lash.x*170000.),.75*exp(-lash.y*lash.y*380000.));
	float seam = shade(vec2(0.,.0674),vec2(.0230,.0011));
	colour *= mix(vec3(1.),vec3(.52,.42,.47),front*clamp(socket*.80+inner*.40+bag*(.10+.4*mottled),0.,.95));
	colour *= 1.-.52*front*shade(vec2(.0315,.1400),vec2(.0165,.0052));	// The brow stands over the lids.
	colour *= mix(vec3(1.),vec3(.66,.55,.52),front*clamp(fold*.34+corner*.5,0.,1.));
	colour *= mix(vec3(1.),vec3(1.05,.76,.70),front*(cheek*.45+nose*.40)*(.5+mottled));
	colour *= mix(vec3(1.),vec3(.78,.52,.50)*(.8+.4*pores),lip);
	colour *= 1.-.50*lip*smoothstep(.0668,.0690,p.y);	// The upper lip looks down.
	colour = mix(colour,vec3(.030,.020,.016),margin*.92);
	colour *= 1.-.72*seam*front;
	float arch = p.y-.1492-.0058*sin(3.1416*pow(clamp((abs(p.x)-.0095)/.0370,0.,1.),.75));
	float line = (1.-smoothstep(.0012,.0034,abs(arch)))*smoothstep(.0085,.0125,abs(p.x))*(1.-smoothstep(.030,.0465,abs(p.x)))*front;
	colour = mix(colour,vec3(.038,.026,.018),line*(.45+.5*pores));
	// Short hair thins out over the temples before it stops.
	float brow = p.y-(.2040-.26*max(x-.018,0.)-6.5*pow(max(x-.046,0.),1.6));
	float ear = p.z+.0200+.10*(p.y-.13);
	float edge = max(min(brow,ear+.05),min(ear,p.y-.1220));
	return mix(colour,vec3(.026,.017,.011),smoothstep(-.016,.002,edge+.010*(pores-.5))*.62);
}

void fragment() {
	int finish = int(floor(UV.x));
	float metal = clamp((fract(UV.x)-.125)*2.,0.,1.);
	float rough = UV.y;
	vec3 colour = room_linear(COLOR.rgb);
	float open = clamp(more.x,0.,1.);
	float thin = more.y;
	vec2 flat_uv = vec2(p.x+p.z*.61,p.y+p.z*.32);
	vec3 broad = texture(grain,flat_uv*3.8).rgb;
	vec3 glow = vec3(0.);
	vec3 v = normalize(VIEW);
	vec3 n = room_facing(room_unit(NORMAL,v),VERTEX,v);
	vec3 round_ = n;
	vec3 fuzz = vec3(0.);	// What the light behind her finds at an edge,
	vec3 blood = vec3(0.);	// and what it finds in thin flesh.
	if (finish==0) {
		// Eleven hours into the shift a white collar is grey along its fold.
		float linen = smoothstep(.20,.40,colour.g);
		colour *= mix(vec3(1.),vec3(.74,.70,.62)*(.72+.56*broad.g)*(1.-.45*smoothstep(.594,.612,p.y)),linen);
		Worn cloth = worn(UV2,colour,rough,broad);
		// Eleven hours in one cardigan: it hangs in folds, and what is ribbed
		// lies darker between two ribs. None of them is as wide as the next.
		float knit = 1.-linen;
		float across = UV2.x*SHEET/RIB+.35*sin(UV2.y*SHEET*31.);
		float fine = knit*(1.-smoothstep(.30,.62,fwidth(across)));
		float one = rib(floor(across),1.);
		float ridge = .5-.5*cos(6.2832*across);
		cloth.slope *= 1.+.75*knit;
		cloth.slope.x += fine*.24*sin(6.2832*across);
		cloth.cavity *= mix(1.,cloth.cavity,.8*knit);
		n = normalize(n+TANGENT*cloth.slope.x+BINORMAL*cloth.slope.y);
		colour = cloth.colour*(1.+fine*(.40*ridge+.34*one-.37));
		rough = cloth.rough;
		open *= cloth.cavity*(1.-.26*fine*(1.-ridge));
		fuzz = cloth.fuzz;
	} else if (finish==1) {
		// Combed, sprayed and slept in. Every lock leans its own way and the
		// shine runs across all of them.
		float strand = texture(grain,vec2(UV2.x*19.,UV2.y*1.7)).r-.49;
		float lock = texture(grain,vec2(UV2.x*4.3+.31,UV2.y*.8+.12)).g-.509;
		float grey = smoothstep(.10,.24,texture(grain,vec2(UV2.x*7.7+.6,UV2.y*.6)).r-.49+.35*lock);
		colour = mix(colour,vec3(.150,.118,.092),grey*.55);
		colour *= .74+1.5*max(strand,-.3)+1.1*lock;
		n = normalize(n+BINORMAL*(strand*2.1+lock*1.3));
		rough = .42+.16*lock-.10*strand;
		open *= .82+.9*lock;
		fuzz = colour*3.4+vec3(.018,.012,.008);
	} else if (finish==2 || finish==3 || finish==5) {
		float pores = texture(grain,flat_uv*8.9).g;
		float mottled = texture(grain,flat_uv*1.74).g;
		colour *= mix(vec3(.80,.86,.90),vec3(1.13,1.02,.98),mottled)*(.86+.28*pores);
		if (finish!=3) {
			colour = complexion(colour,mottled,pores);
			rough = mix(rough,.40,shade(vec2(0.,.150),vec2(.022,.060))*smoothstep(.05,.08,-p.z));	// The nose and the brow shine.
		} else if (hand_side!=0.) {
			colour *= mix(vec3(1.),vec3(1.05,.74,.68),thin*.6);
		}
		if (finish==5) rough = .44;
		rough = clamp(rough+.16*(pores-.5),.3,.8);
		blood = colour*vec3(1.,.30,.16)*(.10+.75*thin);
		fuzz = colour*.10;
	} else if (finish==7) {
		// Clouded sclera, a dark limbus and deep dilated pupils. Only
		// the reflected highlights have their own light response.
		vec2 off = vec2(abs(p.x)-.0314,p.y-.1294-.00056*sign(p.x));
		float r = length(off);
		float iris = 1.-smoothstep(.0059,.00658,r);
		float pupil = 1.-smoothstep(.0038,.00414,r);
		float ring = smoothstep(.00506,.00596,r);
		float rim = smoothstep(.001,.006,abs(off.y));
		colour = mix(vec3(.205,.190,.165),vec3(.016,.026,.023)*(.62+.71*broad.r-.48*ring),iris);
		colour = mix(colour,vec3(.002),pupil);
		colour *= 1.-.55*rim-.35*smoothstep(.006,.015,abs(off.x));
		rough = .16;
	} else {
		float wear = texture(grain,flat_uv*1.3).g;
		float touched = texture(grain,flat_uv*10.6).r;
		colour *= .72+.34*wear+.44*(touched-.3);
		rough = clamp(rough+.30*(touched-.49)+.14*(broad.g-.5)*(finish==6 ? 1. : 1.6),.12,1.);
	}
	if (under_glass) {
		// The hood of whoever leans in goes across the task light.
		if (finish==2 || finish==5 || finish==7) {
			colour *= mix(1.,.44,cover);
			blood *= mix(1.,.2,cover);
		} else if (finish==3 && p.y>.52) {
			colour *= 1.-.37*cover;
		}
	}
	float lit_by = 0.;	// how much of the wet window a rim of her has behind it
	// A volume of light knows nothing of her. Behind the rim of a sleeve or a
	// lock lies the bright side of the room, and loose fibres carry it over.
	if (finish<=3 || finish==5) {
		vec3 out_ = -normalize(mat3(INV_VIEW_MATRIX)*v);
		vec3 g = room_unit(room_normal,vec3(0.,1.,0.));
		RoomLight behind = room_lit(room_position,g,normalize(out_+.35*g),out_);
		float away = 1.-clamp(dot(round_,v),0.,1.);
		float edge = away*away*away;
		if (finish==2 || finish==5) {
			// Behind a lid or a nostril is only more of her face.
			float outer = smoothstep(.047,.066,abs(p.x));
			edge *= outer;
			blood *= outer;
		}
		glow = behind.falling*(fuzz*edge+blood*away*away)*mix(.35,1.,open);
		if (!under_glass) {
			// From the door the lamp and the wet window are both behind her.
			// Neither is more than an edge: the lamp along her right side as
			// far as it reaches round, the window along whatever stands
			// before it.
			vec3 w = normalize(mat3(INV_VIEW_MATRIX)*round_);
			vec3 way = POOL-room_position;
			float square = dot(way,way);
			float round_the = clamp((dot(w,way)/sqrt(square)+.38)/1.38,0.,1.);
			glow += (colour*.55+fuzz*away*away*.9)*ROOM_LAMP*(room_power.x*LAMPLIT*round_the*round_the/square*open);
			lit_by = smoothstep(.96,1.06,room_position.y+.10*w.y)*edge*away;
			glow += (fuzz*(finish==0 ? 7. : 2.6)+.045)*lit_by*(SODIUM*(PANE*storm_state.y)+vec3(.55,.72,1.)*(.8*storm_state.x));
		}
	} else if (!under_glass && finish!=7) {
		// Vinyl and steel mirror it where they turn away.
		float away = 1.-clamp(dot(round_,v),0.,1.);
		lit_by = away*away*away*away*smoothstep(1.02,1.12,room_position.y);
		glow += .30*lit_by*(SODIUM*(PANE*storm_state.y)+vec3(.55,.72,1.)*(.8*storm_state.x));
	}
	NORMAL = n;
	ROOM_SURFACE(colour,rough,metal,open,glow)
}
