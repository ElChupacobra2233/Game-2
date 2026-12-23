shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
uniform vec4 pigment : source_color = vec4(1.);
uniform float metallic = 0.;
uniform vec2 sheet = vec2(1.875);	// Metres covered by the sheet.
uniform vec2 pin = vec2(0.,-2.85);	// Where its top left corner is fixed.
uniform bool boarded = false;
uniform bool planked = false;		// X of the sheet runs with the grain.
uniform float stagger = 0.;			// Sets the lantern's wall apart from the one across.
uniform float close_up = .06;		// Slope of the pores that show close up.
uniform sampler2D legend : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool labelled = false;		// County plate and tape on the filing cabinet.
uniform float soaks = 0.;			// The sheet holds in relief B where water runs down it.

const float PITCH = .08;	// Tongue and groove, from the dado to the skirting.
const float LIP = .0018;
const float VEE = .0016;

// Look into the V between two boards. The near side of it is out of sight
// for anybody who looks along the wall.
float seen_in_groove(float d, float along, float into) {
	float s = along<0. ? -1. : 1.;
	float x = d*s, k = abs(along), slope = VEE/LIP;
	if (abs(x)>=LIP) return d;
	float t = into>k*slope ? VEE*(1.-x/LIP)/(into-k*slope) : -1.;
	if (x<0. || t<0. || x-k*t<0.) t = VEE*(1.+x/LIP)/(into+k*slope);
	return s*(x-k*t);
}

// A number from 0 to 1 that is drawn alike on every graphics card.
float lot(float n) {
	n = fract(n*.1031);
	n *= n+33.33;
	return fract(2.*n*n);
}

// One number after the other along a board, and nothing in common with its neighbour.
float along_board(float plank, float y) {
	float i = plank*7.13+floor(y), f = fract(y);
	return mix(lot(i),lot(i+1.),f*f*(3.-2.*f));
}

// What has run down a wall, side by side.
float run_down(float x, float y) {
	float i = floor(x), f = fract(x);
	return mix(along_board(i,y),along_board(i+1.,y),f*f*(3.-2.*f));
}

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 side = hall_shared(g,FRAGCOORD.xy);
	vec2 at = hall_lay(p,side);
	vec2 dx = hall_lay(dFdx(p),side), dy = hall_lay(dFdy(p),side);
	vec4 pores = hall_grit(at,dx,dy);
	vec2 uv = (at-pin)/sheet;
	vec2 gx = dx/sheet, gy = dy/sheet;
	vec2 turn = vec2(1.);
	bool flank = g.x>.7 && abs(p.x+.577)<.014;
	if (boarded) {
		float d = (fract(uv.x*16.+.5)-.5)*PITCH;
		float near = 1.-smoothstep(.15,.7,.5*length(abs(dx)+abs(dy))/LIP);
		vec3 along = abs(g.x)>.7 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
		uv.x += (seen_in_groove(d,dot(v,along),max(dot(v,g),.02))-d)*near/sheet.x;
		// Every run of sixteen boards starts elsewhere in the sheet, and every
		// second one is turned round.
		float run = floor((hall_lay(hall_shared(p,FRAGCOORD.xy),side).x-pin.x)/sheet.x);
		turn.x = mod(run,2.)<.5 ? 1. : -1.;
		uv.x = turn.x*(uv.x-run+floor(16.*fract(run*.381+.13*sign(g.x)))/16.);
	} else {
		// The end of the partition has a piece of the sheet to itself.
		uv.x -= stagger*max(round(-g.x),0.)+(flank ? .334 : 0.);
	}
	// Rain has found its way in over the front door and round the riser. The nearer
	// a wall is to them, the more of the runs on it are wet tonight.
	float leaks = flank ? 0. : g.z<-.7 ? .2+.8*smoothstep(-.1,.8,sin(6.3*p.x+4.)) : g.x<-.7 ? smoothstep(5.6,6.3,p.z) : smoothstep(6.1,7.3,p.z);
	// Planks lie along the hall and stand up its sides.
	bool stands = planked && abs(g.x)>.7;
	if (stands) {
		uv = at.yx/sheet+vec2(0.,.31*p.z);
		gx = dx.yx/sheet;
		gy = dy.yx/sheet;
	}
	vec4 paint = textureGrad(surface,uv,gx,gy);
	vec4 shape = textureGrad(relief,uv,gx,gy);
	vec2 slope = (shape.rg*2.-1.)*turn;
	float wet = soaks*leaks*shape.b;
	if (stands) slope = -slope.yx;
	vec3 albedo = hall_linear(paint.rgb*pigment.rgb)*(1.+.10*pores.z);
	float bare = 0.;
	if (boarded) {
		// Knees, pails and wet boots have taken the varnish off, on every board in other
		// places and along its grain. Mops have blackened the feet, some higher than others.
		float plank = floor((at.x-pin.x)/PITCH)+41.*g.x+17.*g.z;
		bare = .56*along_board(plank,p.y*4.3+3.*lot(plank))+.44*along_board(plank+51.,p.y*15.);
		bare = smoothstep(.50,.69,bare+1.2*(dot(paint.rgb,vec3(.3,.6,.1))-.229)+.08*smoothstep(.75,.25,p.y));
		// Thirty-six years of smoke have brought one board closer to the next.
		albedo *= pow(max(dot(albedo,vec3(.3,.6,.1)),.004)/.049,-.36);
		albedo *= mix(vec3(.90,.88,.86),vec3(1.20,1.14,1.02),bare)*(1.-.42*smoothstep(.10+.16*lot(plank*3.7),.02,p.y-.135+.02*pores.z));
		// Dirt and old varnish have filled the bottom of the joints.
		albedo = max(albedo,vec3(.013,.0085,.0060));
		shape.a = mix(shape.a,1.,.3);
	}
	// The lantern has baked the varnish on its own side, and the boards beside the door
	// have been wet every autumn. Coats have rubbed the ones under them bright, and the
	// end of the partition has seen the most hands and the most soap.
	if (boarded) albedo *= abs(g.z)>.7 ? vec3(.86,.75,.66) : flank ? vec3(1.40,1.31,1.24)*mix(.96,1.14,bare) : g.x>0. ? vec3(1.38,1.38,1.20) : vec3(.96,.88,.64);
	else if (flank) {
		// Everybody who comes round it holds on to its corners.
		float rim = smoothstep(.055+.014*sin(p.y*19.+1.)+.008*sin(p.y*47.),.0,min(4.982-p.z,p.z-4.704));
		albedo *= vec3(1.20,1.24,1.00)*mix(vec3(1.),vec3(.60,.54,.44),rim*(.25+.60*exp(-(p.y-1.32)*(p.y-1.32)/.09)));
		// Soap has run down it for years and dried there, and the wet cloth beside it
		// has left its marks.
		float over = p.z+.004*sin(p.z*173.)+.003*sin(p.y*7.+p.z*60.);
		float plain = smoothstep(.0055,.0018,max(length(dx),length(dy)));	// From afar it is one green.
		albedo *= 1.+.20*(run_down(over*52.,p.y*2.3)-.5)+.17*plain*(run_down(over*190.+9.,p.y*9.)-.5);
		vec2 cell = vec2(p.z*71.,p.y*23.+3.*lot(floor(p.z*71.)));
		float luck = lot(floor(cell.x)+61.*floor(cell.y));
		vec2 off = fract(cell)-vec2(.3+.4*lot(luck*977.),.5);
		float mark = step(luck,.05+.30*smoothstep(1.50,1.05,p.y)*smoothstep(4.80,4.95,p.z))
				*smoothstep(.17,.03,abs(off.x+.07*sin(p.y*210.)))*smoothstep(.50,.12,abs(off.y));
		albedo *= 1.-.62*plain*mark*fract(luck*331.);
	}
	else if (soaks>0. && abs(g.y)<.7) {
		// Thirty-six years of cigarettes, most of them under the lantern, and coats and
		// shoulders along the rail.
		float hands = smoothstep(1.42,1.02,p.y+.22*pores.z+.05*sin(p.z*5.3+p.x*3.1));
		albedo *= (g.x<-.7 ? vec3(1.12,1.05,.76) : vec3(1.03,1.03,.83))*mix(vec3(1.),vec3(.82,.79,.70),hands);
	}
	float rough = clamp(paint.a+.07*pores.w+.16*bare,.05,1.);
	if (labelled) {
		vec3 ink = texture(legend,UV,-.5).rgb;
		vec2 plate = abs(UV-vec2(.0719,.7981))-vec2(.0199,.1256);
		vec2 tape = abs(UV-vec2(.2334,.7906))-vec2(.0217,.1331);
		float screwed = step(max(plate.x,plate.y),0.);
		float stuck = max(screwed,step(max(tape.x,tape.y),0.)*smoothstep(.04,.09,ink.r-ink.b));
		vec3 inked = hall_linear(ink);
		inked = mix(inked,vec3(dot(inked,vec3(.3,.6,.1)))*vec3(1.25,1.,.72),.60*screwed);	// The enamel of the plate has yellowed.
		albedo = mix(albedo,inked,stuck);
		rough = mix(rough,mix(.78,.42,screwed),stuck);
		slope *= 1.-.8*stuck;
	}
	albedo *= 1.-.16*wet;
	slope *= 1.+wet;
	rough = mix(rough,.17,wet);
	// The side of the shelf is out of true, a little towards the desk.
	vec3 stands_at = p;
	float shade = 1.;
	if (flank) {
		g = normalize(g-vec3(0.,0.,.32));
		stands_at.x += .03;
		// The slicker hangs against its far edge and keeps the light off, and
		// whoever stands at the shelf keeps it off the foot.
		shade = (1.-.62*exp(-(4.978-p.z)/.060)*smoothstep(1.86,1.62,p.y))*mix(.42,1.,smoothstep(.10,1.05,p.y));
	}
	// Years of heat have blistered the paint round the lantern.
	vec3 lamp = p-HALL_LAMP;
	if (!boarded && g.x<-.7) slope *= 1.+1.6*exp(-4.*dot(lamp,lamp));
	vec3 n = hall_bump(g,slope+pores.xy*close_up,v);
	float tight = rough;
	rough = hall_spread(g,rough);
	float cavity = shape.a;
	hall_base = albedo*(1.-metallic)*cavity;
	hall_mirror = mix(vec3(.04),albedo,metallic);
	float open = metallic>0. ? cavity : hall_shut(cavity,dot(n,v),rough);
	hall_seen = hall_shade_coat(stands_at,g,n,v,CAMERA_POSITION_WORLD,albedo*cavity/open,rough,tight,metallic,.26,open,HALL_GLARE,
			wet,smoothstep(.0008,.0026,length(vec2(dx.x,dy.x))),flank || g.y<-.7 ? 0. : 1.,vec2(0.))*shade;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
