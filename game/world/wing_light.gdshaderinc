// The line room is shaded from light that was traced through the furnished
// room by tools/station/wing_light.py. There are four sources: the two tubes
// under the ceiling, the lamps in the hood over the board, the emergency lens
// over the door, and the little that the hall sends in through the doorway.
// Each one keeps its own layer, so the wall switch and an outage are right.
//
// Everything here goes by the names of room_light.gdshaderinc. A finish that
// ends in
//
//     ROOM_SURFACE(colour, rough, metal, cavity, glow)
//
// belongs to this room if it includes this file, and to the dispatch room if
// it includes that one. world/wing.gd compiles finishes of the dispatch room
// for this one. colour and glow are linear, textures come in through
// room_linear(), cavity is 1 on an open face and falls towards 0 in a seam.
#ifndef ROOM_LIGHT_INCLUDED
#define ROOM_LIGHT_INCLUDED
#include "res://world/wing_scale.gdshaderinc"
#include "res://world/torch.gdshaderinc"

// How far in front of a face the volume is read.
#ifndef ROOM_REACH
#define ROOM_REACH .032
#endif

global uniform sampler3D wing_field : filter_linear, repeat_disable;
global uniform sampler3D wing_hue : filter_linear, repeat_disable;
global uniform sampler2D wing_faces : filter_linear, repeat_disable;
global uniform sampler2D wing_tones : filter_linear, repeat_disable;
global uniform sampler2D wing_shares : filter_linear, repeat_disable;
global uniform sampler2D wing_view : filter_linear, repeat_disable;
global uniform vec4 wing_power;		// Tubes, strip, emergency lens, hall.

// Finishes that ask for the lamp of the dispatch desk get the one over the board.
const vec3 ROOM_LAMP = vec3(1.,.66,.33);
const vec3 ROOM_BULB = vec3(4.1,2.2,6.01);
const vec2 WING_TOE = vec2(1.4,.035);
// The lamps over the board as the film sees them. Traced a little too yellow, and
// a lamp may be dyed after the fact, for every channel travels by itself.
const vec3 WING_AMBER = vec3(.935,1.020,1.230);
// Middle of the hood. Its tin is thinner than a cell of the volume.
const vec3 WING_HOOD = vec3(4.118,2.205,6.010);
// The red glass over the door. What it does to its own wall within a hand's width
// is finer than the volume and is worked out on the spot.
const vec3 WING_RUBY_AT = vec3(1.112,2.412,5.630);
const vec3 WING_RUBY = vec3(1.,.280,.240);
// Lights that cast live shadows carry this value in light_specular.
const float ROOM_SHADOWED = 1.09375;

varying vec3 room_position;
varying vec3 room_normal;
varying vec3 room_seen;		// Linear radiance, passed on to light().
varying vec3 room_base;
varying vec3 room_mirror;
varying float room_rough;

#ifndef ROOM_OWN_VERTEX
void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
#endif

vec3 room_linear(vec3 c) {
	return c*(c*(c*.305306011+.682171111)+.012522878);
}

// The curves of the renderer itself, for light that is added after encoding.
vec3 room_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 room_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

// A bell of height one.
float room_bell(float x) {
	return exp(-x*x);
}

struct RoomLight {
	vec3 falling;	// Radiance of a white, open surface.
	vec3 around;	// Dim radiance from the direction of a reflection.
	vec4 toward;	// The same for tubes, strip, lens and hall, per unit of each.
	vec3 tubes;		// The colours of tubes and strip here, after their bounces,
	vec3 strip;		// with a luminance of one.
	float contact;
	vec2 seen;		// Visible share of the tubes and of the lamps in the hood.
};

// A colour of unit luminance from its shares of red and blue.
vec3 room_tone(vec2 share) {
	vec3 c = vec3(share.x,max(1.-share.x-share.y,.02),share.y);
	return c/dot(c,vec3(.2126,.7152,.0722));
}

// Walls, floor and ceiling have charts of their own. All of them start at the
// hall side of the doorway, so the floor runs on through it. So have the board,
// the sloping face of the console and the terminal frame, with whatever stands
// out from them by a few centimetres.
bool room_chart(vec3 p, vec3 g, out vec2 uv) {
	vec4 chart;
	vec2 at = (p.xz-WING_LOW.xz)/(WING_HIGH.xz-WING_LOW.xz);
	if (g.y>.72 && p.y<.022) {
		chart = WING_FLOOR;
	} else if (g.y<-.72 && p.y>2.82) {
		chart = WING_CEILING;
	} else {
		bool own = false;
		vec3 near;
		if (g.z>.72) {
			if (p.z<WING_WALLS.y+.03) {
				chart = WING_NORTH;
			} else {
				vec3 q = p-WING_PANEL;
				near = vec3(vec2(q.x,dot(q.yz,WING_PANEL_UP))/WING_PANEL_SIZE,(q.z*WING_PANEL_UP.x-q.y*WING_PANEL_UP.y-.018)/.095);
				chart = WING_CONSOLE;
				own = true;
			}
		} else if (g.z<-.72) {
			if (p.z>WING_HIGH.z-.03) {
				chart = WING_SOUTH;
			} else {
				vec3 q = p-WING_RACKS_AT;
				near = vec3(q.xy/WING_RACKS_SIZE,(q.z+.038)/.115);
				chart = WING_RACKS;
				own = true;
			}
		} else if (g.x>.72 && abs(p.x-WING_WALLS.x)<.03) {
			chart = WING_WEST;
			at.x = at.y;
		} else if (g.x<-.72) {
			if (p.x>WING_HIGH.x-.03) {
				chart = WING_EAST;
				at.x = at.y;
			} else {
				vec3 q = p-WING_BOARD_AT;
				near = vec3(q.zy/WING_BOARD_SIZE,(q.x+.022)/.095);
				chart = WING_BOARD;
				own = true;
			}
		} else {
			return false;
		}
		at.y = 1.-p.y/WING_HIGH.y;
		if (own) {
			if (max(abs(near.x),max(abs(near.y),abs(near.z)))>.5) return false;
			at = vec2(.5+near.x,.5-near.y);
		}
	}
	uv = chart.xy+clamp(at,0.,1.)*chart.zw;
	return true;
}

vec4 room_tile(vec3 at, float tile) {
	float edge = .5/WING_CELLS.x;
	return texture(wing_field,vec3((clamp(at.x,edge,1.-edge)+tile)*.25,at.yz));
}

// Mean radiance and its lean, reconstructed without the ringing of a plain
// first-order harmonic. A single beam comes back as a single lit side.
vec3 room_lobe(vec4 cell, float scale, vec3 n, vec3 g, vec3 r, out float mean) {
	mean = cell.a*cell.a*cell.a*scale;
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	vec3 q = .5+.5*vec3(dot(lean,n),dot(lean,g),dot(lean,r))/k;
	float a = (1.-k)/(1.+k);
	return mean*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec3(0.)),vec3(1.+2.*k)));
}

vec3 room_mix(vec4 toward, vec3 tubes, vec3 strip) {
	return tubes*toward.x*wing_power.x+strip*toward.y*wing_power.y+WING_LENS*toward.z*wing_power.z+WING_HALL*toward.w*wing_power.w;
}

// The share of a sphere that a straight lamp from a to b covers at p, over 4 pi.
float room_covers(vec3 p, vec3 a, vec3 b, float radius) {
	vec3 along = b-a;
	float size = length(along);
	along /= size;
	float x = dot(p-a,along);
	float d = max(length(p-a-along*x),radius);
	return radius*((size-x)/length(vec2(size-x,d))+x/length(vec2(x,d)))/(6.2831853*d);
}

// The red glass lights the wall that it hangs on at a low angle: strongest within a
// hand's width, gone after a metre. Whatever looks up at it from below gets a little.
vec3 room_ruby(vec3 p, vec3 n) {
	vec3 l = WING_RUBY_AT-p;
	float d = length(l);
	if (d>1.15) return vec3(0.);
	float up = max(dot(n,l)/d,0.);
	return WING_RUBY*(.0575*wing_power.z/(wing_power.z+.6)*sqrt(up)*pow(max(d,.07),-1.3)*smoothstep(1.15,.2,d));
}

RoomLight room_lit(vec3 p, vec3 g, vec3 n, vec3 r) {
	vec3 at = clamp((p+g*ROOM_REACH-WING_ORIGIN)/WING_SPAN,vec3(.006),vec3(.994));
	// x follows the bumps, y the flat face behind them, z the reflection.
	vec4 mean;
	vec3 tubes = room_lobe(room_tile(at,0.),WING_FIELD_SCALE.x,n,g,r,mean.x);
	vec3 strip = room_lobe(room_tile(at,1.),WING_FIELD_SCALE.y,n,g,r,mean.y);
	vec3 lens = room_lobe(room_tile(at,2.),WING_FIELD_SCALE.z,n,g,r,mean.z);
	vec3 hall = room_lobe(room_tile(at,3.),WING_FIELD_SCALE.w,n,g,r,mean.w);
	vec4 tone = texture(wing_hue,at);
	vec4 fall = vec4(tubes.x,strip.x,lens.x,hall.x);
	RoomLight light;
	light.toward = vec4(tubes.z,strip.z,lens.z,hall.z);
	light.contact = 1.;
	vec2 uv;
	if (room_chart(p,g,uv)) {
		// How far a groove or a grain turns each source up or down.
		vec4 turn = clamp(fall/max(vec4(tubes.y,strip.y,lens.y,hall.y),vec4(1e-9)),vec4(0.),vec4(2.4));
		vec4 lit = texture(wing_faces,uv);
		fall = lit*lit*lit*(uv.y>WING_NEAR ? WING_NEAR_SCALE : WING_FACE_SCALE)*turn;
		tone = texture(wing_tones,uv);
		vec4 share = texture(wing_shares,uv);
		light.seen = share.xy;
		light.contact = share.z;
	} else {
		// Without its direct light a lamp is much weaker here than it should be.
		vec2 due = vec2(room_covers(p,WING_TUBE_A,WING_TUBE_B,WING_TUBE_RADIUS)*WING_DUE.x+room_covers(p,WING_TUBE_C,WING_TUBE_D,WING_TUBE_RADIUS)*WING_DUE.y,
				room_covers(p,WING_ROW_A,WING_ROW_B,WING_ROW_RADIUS)*WING_DUE.z);
		light.seen = smoothstep(vec2(.35),vec2(.95),mean.xy/max(due,vec2(1e-9)));
		// Do not let the lamps shine through the tin of their own hood. Only its lip
		// takes some light, round the edge.
		vec3 off = p-WING_HOOD;
		if (abs(off.x)<.112 && abs(off.y)<.105 && abs(off.z)<.975) {
			float shut = smoothstep(-.02,.02,dot(g,off*vec3(1.,1.,.08)))*mix(.72,1.,smoothstep(-.036,-.026,off.y));
			fall.y *= 1.-shut;
			light.toward.y *= 1.-shut;
			light.seen.y *= 1.-shut;
		}
	}
	light.tubes = room_tone(tone.xy*tone.xy);
	light.strip = room_tone(tone.zw*tone.zw)*WING_AMBER;
	light.falling = room_mix(fall,light.tubes,light.strip);
	// The grading of the game loses the darkest tenth of what film would keep.
	// Give it back here, where a lamp only reaches by detours.
	light.falling *= 1.+WING_TOE.x*exp(-dot(light.falling,vec3(.2126,.7152,.0722))/WING_TOE.y);
	light.falling += torch_return(p,n)+room_ruby(p,n);
	light.around = room_mix(light.toward,light.tubes,light.strip);
	return light;
}

vec4 room_picture(vec2 at, vec3 tile) {
	vec4 seen = textureLod(wing_view,(tile.xy+1.+at*(tile.z-2.))/WING_VIEW_SHEET,0.);
	return seen*seen*seen*WING_VIEW_SCALE;
}

// The volume knows how much light comes from about there. A polished face also
// shows what stands there. The picture was taken in the middle of the room, so
// follow the reflection to the wall it meets and look there. The volume then
// says whether something is in the way.
vec4 room_polish(vec3 p, vec3 r, float grit, float open, vec4 toward) {
	float share = 1.-smoothstep(.45,.7,grit);
	if (share<=0.) return toward;
	vec3 side = step(0.,r);
	vec3 wall = (mix(vec3(WING_WALLS.x,0.,WING_WALLS.y),WING_HIGH,side)-p)/(mix(vec3(-1.),vec3(1.),side)*max(abs(r),vec3(1e-4)));
	vec3 d = normalize(p+r*max(0.,min(wall.x,min(wall.y,wall.z)))-WING_VIEW);
	vec2 at = d.xz/(abs(d.x)+abs(d.y)+abs(d.z));
	if (d.y<0.) at = (1.-abs(at.yx))*mix(vec2(-1.),vec2(1.),step(0.,at));
	at = at*.5+.5;
	vec4 seen = grit<.35 ? mix(room_picture(at,WING_SHARP),room_picture(at,WING_SATIN),smoothstep(.1,.35,grit))
			: mix(room_picture(at,WING_SATIN),room_picture(at,WING_DULL),smoothstep(.35,.55,grit));
	vec4 k = clamp(sqrt(WING_VIEW_X*WING_VIEW_X+WING_VIEW_Y*WING_VIEW_Y+WING_VIEW_Z*WING_VIEW_Z),vec4(.001),vec4(.97));
	vec4 q = .5+.5*(WING_VIEW_X*d.x+WING_VIEW_Y*d.y+WING_VIEW_Z*d.z)/k;
	vec4 a = (1.-k)/(1.+k);
	vec4 due = WING_VIEW_MEAN*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec4(0.)),1.+2.*k));
	seen *= smoothstep(vec4(.02),vec4(.35),toward/due)*open;
	return mix(toward,seen,share);
}

float room_below(float x) {
	return 1./(1.+exp(-x*(1.5976+.07056*x*x)));
}

// A straight lamp in a face of this gloss, as a share of its radiance. A facet
// that mirrors it into the eye has a certain slope, and all the slopes that do
// lie in a narrow band. Count the facets of the face that fall into it. A floor
// seen at a low angle draws a lamp out towards the viewer by itself this way.
// The band of a long lamp close by is bent. A polished face shows only the piece
// round the place that it mirrors, and that piece is as good as straight.
float room_line(vec3 p, vec3 n, vec3 v, vec3 s, vec3 t, vec3 a, vec3 b, float radius, float alpha) {
	vec3 r = 2.*dot(v,n)*n-v, e = b-a;
	float total = length(e);
	e /= total;
	float turn = dot(e,r);
	float near = (turn*dot(r,a-p)-dot(e,a-p))/max(1.-turn*turn,.02);
	float reach = length(a+e*clamp(near,0.,total)-p)*(.35+7.*alpha);
	b = a+e*clamp(near+reach,.001,total);
	a += e*clamp(near-reach,0.,total-.001);
	vec3 ha = normalize(a-p)+v, hb = normalize(b-p)+v;
	vec2 ma = vec2(dot(ha,s),dot(ha,t))/max(dot(ha,n),.04);
	vec2 mb = vec2(dot(hb,s),dot(hb,t))/max(dot(hb,n),.04);
	vec2 way = mb-ma;
	float size = max(length(way),1e-4);
	way /= size;
	float from = dot(ma,way), off = ma.x*way.y-ma.y*way.x;
	vec3 l = mix(a,b,clamp(-from/size,0.,1.))-p;
	float far = length(l);
	l /= far;
	float up = dot(l,n);
	if (up<=0.) return 0.;
	vec3 h = l+v;
	vec3 rim = h+normalize(cross(l,b-a))*(radius/far);
	float over = max(dot(h,n),.04);
	vec2 step_ = vec2(dot(rim,s),dot(rim,t))/max(dot(rim,n),.04)-vec2(dot(h,s),dot(h,t))/over;
	float broad = abs(step_.x*way.y-step_.y*way.x);
	// Two bells: the polish, and the haze of fine wear around it.
	vec2 q = 1.4142136/(alpha*vec2(.86,2.3));
	vec2 share;
	share.x = (room_below((off+broad)*q.x)-room_below((off-broad)*q.x))*(room_below((from+size)*q.x)-room_below(from*q.x));
	share.y = (room_below((off+broad)*q.y)-room_below((off-broad)*q.y))*(room_below((from+size)*q.y)-room_below(from*q.y));
	float facing = max(dot(n,v),.05);
	float shape = min(dot(v,h)/(facing*over),6.);
	// Facets of a rough coat hide one another at a glancing angle.
	float hidden = up*facing/(mix(up,1.,.5*alpha)*mix(facing,1.,.5*alpha));
	return dot(share,vec2(.68,.32))*shape*hidden*smoothstep(0.,.03,up);
}

vec3 room_lamps(vec3 p, vec3 n, vec3 v, float grit, vec3 f0, RoomLight light) {
	float share = 1.-smoothstep(.55,.8,grit);
	if (share<=0.) return vec3(0.);
	vec3 s = normalize(cross(n,abs(n.y)<.9 ? vec3(0.,1.,0.) : vec3(1.,0.,0.))), t = cross(n,s);
	float alpha = max(grit*grit,.004);
	vec3 seen = vec3(0.);
	if (wing_power.x*light.seen.x>0.) {
		seen += WING_TUBE_NEW*(wing_power.x*light.seen.x*room_line(p,n,v,s,t,WING_TUBE_A,WING_TUBE_B,WING_TUBE_RADIUS,alpha));
		seen += WING_TUBE_OLD*(wing_power.x*light.seen.x*room_line(p,n,v,s,t,WING_TUBE_C,WING_TUBE_D,WING_TUBE_RADIUS,alpha));
	}
	if (light.seen.y>0.) seen += WING_ROW*WING_AMBER*(wing_power.y*light.seen.y*room_line(p,n,v,s,t,WING_ROW_A,WING_ROW_B,WING_ROW_RADIUS,alpha));
	float facing = clamp(dot(n,v),.03,1.);
	return seen*(f0+(1.-f0)*pow(1.-facing,5.))*share;
}

// The same glass in the gloss of the casing under it. Brush marks and runs in the
// paint stand upright and draw it out into a thin streak.
vec3 room_ruby_run(vec3 p, vec3 n, vec3 v, float grit, vec3 f0) {
	vec3 l = WING_RUBY_AT-p;
	float d = length(l);
	if (d>2.3 || p.x>2.1) return vec3(0.);
	l /= d;
	// The pressed edge round the opening is rolled over nine millimetres. From
	// across the room that is all there is of it, too little for the mesh to hold.
	float jamb = abs(p.z-WING_RUBY_AT.z)-.450;
	if (abs(p.x-1.069)<.004 && jamb>-.003 && jamb<.012 && p.y<2.17) {
		n = normalize(vec3(1.,0.,-sign(p.z-WING_RUBY_AT.z)*1.2*smoothstep(.0095,.0,jamb)));
		grit = min(grit,.36);
	}
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float a = grit*grit+.030/d;
	float rise = h.y-n.y*nh;
	float lean = (max(1.-nh*nh-rise*rise,0.)+rise*rise/40.)/(nh*nh*a*a);
	float red = 8.*wing_power.z/(wing_power.z+.6)*(f0.x+(1.-f0.x)*pow(1.-clamp(dot(v,h),0.,1.),5.))/((1.+lean)*(1.+lean)*(1.+1.6*d*d))
			*smoothstep(0.,.05,dot(n,l))*(1.-smoothstep(1.2,2.3,d))*(1.-smoothstep(.55,.8,grit));
	return WING_RUBY*(red/(1.+red/.22));
}

// For steam and fine hair in the finishes of the dispatch room.
vec3 room_bulb(vec3 p) {
	vec3 away = p-ROOM_BULB;
	return ROOM_LAMP*wing_power.y*.02/max(dot(away,away),.01);
}

// The buffer shows contours in light this low. Spread them out, anew in every
// frame: a pattern that stands still is a net in front of the picture.
float room_grain(vec2 pixel) {
	return fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))))-.5;
}

struct RoomSurface {
	vec3 seen;
	vec3 base;
	vec3 mirror;
	float grit;
};

vec3 room_unit(vec3 v, vec3 otherwise) {
	float square = dot(v,v);
	return square>1e-10 && square<1e10 ? v*inversesqrt(square) : otherwise;
}

// A round edge thinner than a pixel shows all its sides at once, and together
// they look back at the eye. Its own normal is taken in the middle of the pixel,
// has run on past the edge there and lights up by luck: a row of beads.
float room_slight() {
	vec3 across = dFdx(room_normal);
	vec3 down = dFdy(room_normal);
	return smoothstep(.3,1.5,.5*(dot(across,across)+dot(down,down)));
}

// The side of the face that is seen, taken from the face itself.
vec3 room_facing(vec3 n, vec3 p, vec3 v) {
	vec3 face = cross(dFdx(p),dFdy(p));
	n = dot(n,face)*dot(face,v)<0. ? -n : n;
	n = mix(n,v,room_slight());
	return normalize(n+v*max(0.,.1-dot(n,v)));
}

RoomSurface room_surface(vec3 normal, vec3 view, mat4 to_world, vec2 pixel, vec3 colour, float rough, float metal, float cavity, vec3 glow) {
	vec3 n = mat3(to_world)*normal;
	vec3 v = normalize(mat3(to_world)*view);
	vec3 g = room_unit(room_normal,n);
	g = dot(g,n)<0. ? -g : g;
	float slight = room_slight();
	g = normalize(mix(g,v,slight));
	vec3 r = reflect(-v,n);
	RoomLight light = room_lit(room_position,g,n,r);
	colour = clamp(colour,vec3(0.),vec3(1.));
	metal = clamp(metal,0.,1.);
	RoomSurface s;
	s.mirror = mix(vec3(.04),colour,metal);
	s.base = colour*(1.-metal)*cavity;
	// A bevel or a scratch finer than a pixel turns its highlight into dots.
	// Widen the gloss by as much as the normal changes from pixel to pixel.
	vec3 across = dFdx(n);
	vec3 down = dFdy(n);
	float change = .5*(dot(across,across)+dot(down,down));
	float spread = min(change,.18);
	s.grit = clamp(rough,.06,1.);
	s.grit = mix(sqrt(sqrt(min(1.,s.grit*s.grit*s.grit*s.grit+spread))),1.,slight);
	float facing = clamp(dot(n,v),.03,1.);
	vec3 fresnel = s.mirror+(max(vec3(1.-s.grit),s.mirror)-s.mirror)*pow(1.-facing,5.);
	vec4 toward = room_polish(room_position,r,s.grit,smoothstep(.1,.75,light.contact),light.toward);
	vec3 around = room_mix(toward,light.tubes,light.strip);
	// Where the normal turns half round inside one pixel, its direction there is
	// a matter of luck. Do not let it find a lamp that the face does not see.
	around = mix(around,min(around,light.falling),smoothstep(.12,.5,change));
	vec3 shine = fresnel*around+room_lamps(room_position,n,v,s.grit,s.mirror,light)+room_ruby_run(room_position,n,v,s.grit,s.mirror);
	// White tin a hand away from a lamp is many times brighter than white on film.
	// Where it ends within a pixel the mean of the two would still be white, and the
	// edge a staircase. Bend it over before that mean is taken.
	vec3 dull = s.base*light.falling;
	float top = max(dull.r,max(dull.g,dull.b));
	dull *= top>.55 ? (.55+.62*(1.-exp(-(top-.55)/.62)))/top : 1.;
	shine *= mix(cavity,1.,.3);
	shine /= 1.+max(shine.r,max(shine.g,shine.b))*.22;
	s.seen = dull+shine+glow;
	s.seen = max(vec3(0.),s.seen*(1.+room_grain(pixel)*.03));
	return s;
}

// The radiance above is already complete, so hand it to the renderer as light
// that falls on a white surface. That keeps it linear all the way.
#define ROOM_SURFACE(colour, rough, metal, cavity, glow) NORMAL = room_facing(room_unit(NORMAL,VIEW),VERTEX,VIEW); RoomSurface room_face = room_surface(NORMAL,VIEW,INV_VIEW_MATRIX,FRAGCOORD.xy,colour,rough,metal,cavity,glow); room_seen = room_face.seen; room_base = room_face.base; room_mirror = room_face.mirror; room_rough = room_face.grit; ALBEDO = vec3(1.); IRRADIANCE = vec4(room_seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;

float room_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(3.14159265*d*d);
}

#ifndef ROOM_OWN_LIGHT
void light() {
	float facing = dot(NORMAL,LIGHT);
	if (facing>0. && ATTENUATION>0.) {
		vec3 h = normalize(LIGHT+VIEW);
		float nh = clamp(dot(NORMAL,h),0.,1.);
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float a = room_rough*room_rough;
		bool torch = torch_is(SPECULAR_AMOUNT);
		// The torch is a bright coil in a mirror as wide as three fingers.
		float bulb = room_facet(nh,min(1.,a+.022));
		float bowl = room_facet(nh,min(1.,a+.06));
		float shape = min(mix(bulb,bowl,.42),42.);
		float shade = .5/(facing*mix(nv,1.,a)+nv*mix(facing,1.,a));
		vec3 fresnel = room_mirror+(1.-room_mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
		vec3 falling = torch ? torch_falling(room_position)*torch_shade(room_position,ATTENUATION)*3.14159265 : LIGHT_COLOR*ATTENUATION;
		vec3 sum = (room_base*.318309886+fresnel*shape*shade)*facing*falling;
		if (abs(SPECULAR_AMOUNT-ROOM_SHADOWED)<.004 || abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) {
			// This renderer adds shadowed lights after encoding for display.
			// Return the step that they make there, not the light itself.
			sum = room_radiance(room_display(room_seen+sum)-room_display(room_seen));
		}
		SPECULAR_LIGHT += sum;
	}
}
#endif
#endif
