shader_type spatial;
// Painted plaster and beaded boards of the dispatch room, the flat faces of it.
#include "res://world/room_light.gdshaderinc"
#include "res://world/room_lay.gdshaderinc"
#include "res://world/room_tide.gdshaderinc"
uniform vec4 pigment = vec4(1.);
uniform vec2 sheet = vec2(1.875);	// Metres covered by the sheet.
uniform vec2 pin = vec2(0.,-2.85);	// Where its top left corner is fixed.
uniform bool boarded = false;
uniform bool painted = false;
uniform sampler2D history : filter_linear_mipmap_anisotropic, repeat_disable;	// room_paint.png
uniform sampler2D film : filter_linear_mipmap_anisotropic, repeat_enable;		// room_frame.png
uniform float close_up = .05;		// Slope of the pores that show close up.
uniform float dull = .5;			// Nothing on these walls is wet.

const float PITCH = .08;	// Tongue and groove, from the rail to the skirting.
const float LIP = .0018;
const float VEE = .0016;
const vec3 OLIVE = vec3(.0650,.0680,.0485);	// What the paint is without its marks.
const vec3 DRY = vec3(1.45,1.36,1.22);		// Boards that nobody walks past in a wet coat.
const vec3 FADED = vec3(2.52,3.02,2.86);	// It gets the daylight of two windows in here.
const vec3 CREAM = vec3(.215,.182,.120);	// The coat of 1961.
const vec3 PLASTER = vec3(.290,.272,.232);
const vec3 CHASE = vec3(1.956,.115,-1.058);	// The cable chase: middle, half its width, its face.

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

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,1.,0.));
	vec3 p = room_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 side = shell_shared(g,FRAGCOORD.xy);
	vec2 at = shell_lay(p,side);
	vec2 dx = shell_lay(dFdx(p),side), dy = shell_lay(dFdy(p),side);
	vec4 pores = shell_grit(at,dx,dy);
	vec2 uv = (at-pin)/sheet;
	vec2 gx = dx/sheet, gy = dy/sheet;
	vec2 turn = vec2(1.);
	if (boarded) {
		float d = (fract(uv.x*16.+.5)-.5)*PITCH;
		float near = 1.-smoothstep(.15,.7,.5*length(abs(dx)+abs(dy))/LIP);
		vec3 along = abs(g.x)>.7 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
		uv.x += (seen_in_groove(d,dot(v,along),max(dot(v,g),.02))-d)*near/sheet.x;
		// Every run of sixteen boards starts elsewhere in the sheet, and every
		// second one is turned round.
		float run = floor((shell_lay(shell_shared(p,FRAGCOORD.xy),side).x-pin.x)/sheet.x);
		turn.x = mod(run,2.)<.5 ? 1. : -1.;
		uv.x = turn.x*(uv.x-run+floor(16.*fract(run*.381+.27*sign(g.x+g.z)))/16.);
	} else {
		// No wall shows the marks that another one has in the same place.
		uv.x += side.z<-.5 ? .27 : side.x>.5 ? .55 : side.x<-.5 ? .81 : .08;
	}
	vec4 paint = textureGrad(surface,uv,gx,gy);
	vec4 shape = textureGrad(relief,uv,gx,gy);
	vec2 slope = (shape.rg*2.-1.)*turn;
	vec3 colour = room_linear(paint.rgb*pigment.rgb);
	float rough = paint.a, shut = shape.a;
	if (painted) {
		// The sheet was made for the hall, where water comes down the walls.
		// In here that has dried long ago: the runs are faint and carry no gloss.
		float wet = 1.-smoothstep(.36,.50,rough);
		float row = side.z>.5 ? 0. : side.z<-.5 ? 1. : side.x>.5 ? 2. : 3.;
		vec2 place = vec2(((abs(side.z)>.5 ? p.x+3.7 : p.z+1.7))/7.4,(row+clamp((2.85-p.y)/2.05,.003,.997))*.25);
		vec4 use = textureGrad(history,place,dx/vec2(7.4,8.2),dy/vec2(7.4,8.2));
		float q = shell_tone(colour)/shell_tone(OLIVE);
		colour *= q<1. ? mix(1.,q,.55)/max(q,.2) : 1.;
		// What had come off by the time of the second coat was painted over with it.
		// Only the step of the old edge shows, unless the wall is loose there again.
		float filled = smoothstep(1.35,2.,q)*(1.-smoothstep(.02,.14,use.a));
		colour = mix(colour,OLIVE*1.04,filled);
		rough = mix(rough,min(rough,.52),filled);
		slope *= 1.-.9*wet;
		rough = max(rough,dull)+.06*wet;
		colour *= FADED;
		// Tar is yellow and lets the red through. Dirt is only dark.
		vec3 tar = exp(-use.r*vec3(.12,.24,.56));
		colour *= tar*exp(-use.g*vec3(1.05,1.12,1.20));
		rough += .10*use.g+.05*use.r;
		// Two walls meet in a joint that was filled with paint and has opened again,
		// and no brush gets into it. The corner of the chase is round and knocked about.
		vec2 room = min(p.xz-vec2(-3.7,-1.7),vec2(3.7,4.)-p.xz);
		float chase = abs(p.x-CHASE.x)-CHASE.y;
		bool post = p.z<CHASE.z+.01 && abs(chase)<.01 && abs(g.x)>.7;
		bool face = p.z>CHASE.z-.01 && p.z<CHASE.z+.01 && chase<.01;
		float joint = post ? p.z+1.7 : face ? 9. : max(room.x,room.y);
		if (side.z>.5 && !face) joint = min(joint,abs(chase));
		float arris = post ? CHASE.z-p.z : face ? -chase : 9.;
		float reach = length(vec2(length(dx),length(dy)));
		vec3 tide = room_tide(p,length(vec2(dx.y,dy.y)));
		// Where the wall has moved the coats have let go of one another. What is
		// under them was never smoked on for long.
		vec4 hold = textureGrad(film,at/vec2(2.9,.725)+side.xy*.37,dx/vec2(2.9,.725),dy/vec2(2.9,.725));
		float knocked = exp(-max(arris,0.)/.0075)*(.35+.65*tide_hum(p.y*11.+side.x*3.));
		float weak = hold.g+.95*use.a+.62*knocked+.20*tide.z-1.05+.03*pores.z;
		float off = smoothstep(-.004,.010+6.*reach,weak);
		float rim = off*(1.-smoothstep(.012,.050+12.*reach,weak));
		vec3 under = mix(CREAM*mix(vec3(1.),tar,.6),PLASTER*mix(vec3(1.),tar,.5),smoothstep(.17,.20,weak+.05*hold.r));
		colour = mix(colour,under*(.86+.28*hold.r),off*.94);
		colour *= 1.-.42*rim;
		rough = mix(rough,.86,off);
		slope *= 1.-.5*off;
		// A hairline is thinner than a pixel from most places, and fades with that.
		float away = abs(use.b*2.-1.)*30.+.55*(hold.r*2.-1.)+.35*pores.z;
		float wide = .42+.9*use.a;
		float line = (1.-smoothstep(wide*.5,wide*.5+.35+900.*reach,away))*min(1.,wide/(.35+900.*reach));
		line *= smoothstep(.055,.20,use.a);
		// Past the end of a crack its two sides meet, and the distance jumps there
		// eight times as fast as one can walk.
		line *= 1.-smoothstep(2.,3.,60.*fwidth(use.b)/(1000.*reach+.001));
		// The coats curl up along a crack and round every flake. Whatever light
		// comes along the wall finds that edge, and the far side of it is dark.
		float turned = dx.x*dy.y-dx.y*dy.x;
		turned = abs(turned)>1e-12 ? 1./turned : 0.;
		vec2 fall = vec2(dFdx(weak)*dy.y-dFdy(weak)*dx.y,dFdy(weak)*dx.x-dFdx(weak)*dy.x)*turned;
		vec2 over = vec2(dFdx(use.b)*dy.y-dFdy(use.b)*dx.y,dFdy(use.b)*dx.x-dFdx(use.b)*dy.x)*turned;
		float lip = (1.-smoothstep(1.2,3.6+700.*reach,away))*smoothstep(.055,.20,use.a)*min(1.,3./(1.+700.*reach));
		slope += normalize(fall+vec2(1e-5,0.))*vec2(.55,-.55)*rim*(1.-smoothstep(.0035,.008,reach));
		slope += normalize(over+vec2(1e-5,0.))*vec2(.42,-.42)*lip*(use.b>.5 ? 1. : -1.)*(1.-smoothstep(.0035,.008,reach));
		// What stood in the water.
		slope += tide_blisters(at,tide.z*(1.-off),reach);
		colour *= mix(vec3(1.),vec3(.80,.77,.70),tide.y);
		rough += .10*tide.y;
		colour = mix(colour,SILT*(.86+.28*hold.r),.88*tide.x);
		rough = mix(rough,.94,.8*tide.x);
		float gap = 1.-smoothstep(.0007,.0016+.6*reach,joint+.0005*(hold.r*2.-1.));
		colour *= 1.-.34*exp(-joint/.040)*(.72+.56*hold.r);
		colour *= 1.-.72*gap*min(1.,.0032/(.0016+reach));
		shut -= .5*line+.25*rim+.30*exp(-joint/.055);
		colour *= 1.-.80*line;
		if (arris<.02) {
			vec3 beside = post ? vec3(0.,0.,1.) : vec3(sign(p.x-CHASE.x),0.,0.);
			g = normalize(g+beside*.85*(1.-smoothstep(0.,.0070+.0020*hold.r,arris)));
		}
	}
	if (boarded) colour *= DRY;
	colour *= 1.+.10*pores.z;
	rough = clamp(rough+.07*pores.w,.05,1.);
	NORMAL = normalize(mat3(VIEW_MATRIX)*shell_bump(g,slope+pores.xy*close_up,v));
	ROOM_SURFACE(colour,rough,0.,max(shut,.05),vec3(0.))
}
