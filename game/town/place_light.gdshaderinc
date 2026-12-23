// Every place of the town is shaded from light that tools/kit/light.py has traced
// through it. There are up to four groups of lamps, each with a level of its own in
// place_power. A finish includes this file and ends in
//
//     PLACE_SURFACE(colour, rough, metal, cavity, glow)
//
// colour and glow are linear, textures come in through place_linear(), cavity is 1 on
// an open face and falls towards 0 in a seam. Flat faces find their light on a sheet,
// all others have it in their corners (tools/kit/charts.py). Whatever moves can go over
// to the light of the volume at the place where it is now: place_loose. The numbers of
// the light come from place_light.gd, which hangs the finishes on a model.
#ifndef PLACE_LIGHT_INCLUDED
#define PLACE_LIGHT_INCLUDED
#include "res://world/torch.gdshaderinc"

global uniform sampler2D place_faces : filter_linear, repeat_disable;
global uniform sampler2D place_marks : filter_linear, repeat_disable;
global uniform sampler2D place_corners : filter_nearest, repeat_disable;
global uniform sampler2D place_view : filter_linear, repeat_disable;
global uniform sampler3D place_field : filter_linear, repeat_disable;
global uniform sampler3D place_hue : filter_linear, repeat_disable;
global uniform vec4 place_power;

// 0 where the place stands and its bearing, 1 low corner and lamps, 2 span and cells across, 3 to 5 the
// scales of faces, volume and picture, 6 the eye of the picture, 7 and 8 the box that it
// shows, 9 to 12 its mean and lean.
uniform vec4 place_plan[13];
uniform vec4 place_lamps[24];		// Two ends with radius and group, radiance.
uniform float place_loose = 0.;		// 1 for a thing that is not where it was traced.
uniform float place_sheen = 0.;		// Pale rim of cloth.

// How far in front of a face the volume is read.
#ifndef PLACE_REACH
#define PLACE_REACH .05
#endif
// The grading of the game loses the darkest tenth of what film would keep.
const vec2 PLACE_TOE = vec2(1.4,.035);
// Lights that cast live shadows carry this value in light_specular.
const float PLACE_SHADOWED = 1.09375;

varying vec3 place_at;			// In the numbers of the place.
varying vec3 place_normal;
varying vec3 place_texel;		// Place on the sheet, and 1 for a sheet, -1 for corners.
varying vec4 place_c0;
varying vec4 place_c1;
varying vec4 place_c2;
varying vec4 place_c3;
varying vec4 place_c4;
varying vec3 place_seen;		// Linear radiance, passed on to light().
varying vec3 place_base;
varying vec3 place_mirror;
varying float place_rough;

// Light was traced with the place looking north. It may stand turned in the world.
vec3 place_into(vec3 d) {
	float c = cos(place_plan[0].w), s = sin(place_plan[0].w);
	return vec3(c*d.x-s*d.z,d.y,s*d.x+c*d.z);
}

vec3 place_from(vec3 d) {
	float c = cos(place_plan[0].w), s = sin(place_plan[0].w);
	return vec3(c*d.x+s*d.z,d.y,c*d.z-s*d.x);
}

vec3 place_world(vec3 at) {
	return place_from(at)+place_plan[0].xyz;
}

// Every vertex() of a finish calls this macro.
#define PLACE_VERTEX place_at = place_into((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-place_plan[0].xyz); place_normal = place_into(normalize(MODEL_NORMAL_MATRIX*NORMAL)); \
	place_texel = vec3(UV2,UV2.x>0. ? 1. : UV2.x<-.5 ? -1. : 0.); \
	if (place_texel.z<0.) { int place_first = int(.5-UV2.x)-1; ivec2 place_cell = ivec2((place_first%256)*5,place_first/256); \
		place_c0 = texelFetch(place_corners,place_cell,0); place_c1 = texelFetch(place_corners,place_cell+ivec2(1,0),0); \
		place_c2 = texelFetch(place_corners,place_cell+ivec2(2,0),0); place_c3 = texelFetch(place_corners,place_cell+ivec2(3,0),0); \
		place_c4 = texelFetch(place_corners,place_cell+ivec2(4,0),0); }

vec3 place_linear(vec3 c) {
	return c*(c*(c*.305306011+.682171111)+.012522878);
}

// The curves of the renderer itself, for light that is added after encoding.
vec3 place_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 place_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

// Light is kept in equal steps for the eye, fourteen stops deep.
vec4 place_open(vec4 kept, vec4 scale) {
	return scale*(exp2((kept-1.)*14.)-6.1035e-5);
}

struct PlaceLight {
	vec3 falling;	// Radiance of a white, open surface.
	vec4 toward;	// Dim radiance from the direction of a reflection, for each group.
	mat4 tone;		// The colours of the groups here, with a luminance of one.
	float contact;
	vec4 seen;		// Visible share of the lamps of each group.
};

// A colour of unit luminance from the roots of its shares of red and blue.
vec3 place_tone(vec2 root) {
	vec2 share = root*root;
	vec3 c = vec3(share.x,max(1.-share.x-share.y,.02),share.y);
	return c/dot(c,vec3(.2126,.7152,.0722));
}

vec2 place_band(float band) {
	return vec2(place_texel.x,(place_texel.y+band)*.25);
}

// Grime, damp and worn at this place, from wear() of the plan. The fourth is free.
vec4 place_wear() {
	if (place_texel.z>.5) return texture(place_marks,place_band(3.));
	return place_texel.z<-.5 ? place_c4 : vec4(0.);
}

vec4 place_cell_at(vec3 at, float tile) {
	float edge = .5/place_plan[2].w;
	return texture(place_field,vec3((clamp(at.x,edge,1.-edge)+tile)*.25,at.yz));
}

// Mean radiance and its lean, reconstructed without the ringing of a plain
// first-order harmonic. A single beam comes back as a single lit side.
vec3 place_lobe(vec4 cell, float scale, vec3 n, vec3 g, vec3 r, out vec2 mean) {
	mean.x = scale*(exp2((cell.a-1.)*14.)-6.1035e-5);
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	mean.y = k;
	vec3 q = .5+.5*vec3(dot(lean,n),dot(lean,g),dot(lean,r))/k;
	float a = (1.-k)/(1.+k);
	return mean.x*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec3(0.)),vec3(1.+2.*k)));
}

vec3 place_mix(vec4 share, mat4 tone) {
	return (tone*(share*place_power)).rgb;
}

PlaceLight place_lit(vec3 p, vec3 g, vec3 n, vec3 r) {
	vec3 at = clamp((p+g*PLACE_REACH-place_plan[1].xyz)/place_plan[2].xyz,vec3(.004),vec3(.996));
	// x follows the bumps, y the flat face behind them, z the reflection.
	vec2 m0, m1, m2, m3;
	vec3 a = place_lobe(place_cell_at(at,0.),place_plan[4].x,n,g,r,m0);
	vec3 b = place_lobe(place_cell_at(at,1.),place_plan[4].y,n,g,r,m1);
	vec3 c = place_lobe(place_cell_at(at,2.),place_plan[4].z,n,g,r,m2);
	vec3 d = place_lobe(place_cell_at(at,3.),place_plan[4].w,n,g,r,m3);
	vec4 fall = vec4(a.x,b.x,c.x,d.x), flat_ = vec4(a.y,b.y,c.y,d.y);
	PlaceLight light;
	light.toward = vec4(a.z,b.z,c.z,d.z);
	light.contact = 1.;
	// Where the light of a group comes from one side only, its lamp is in sight.
	light.seen = smoothstep(vec4(.35),vec4(.80),vec4(m0.y,m1.y,m2.y,m3.y));
	float edge = .25/place_plan[2].w;
	vec2 across = vec2(clamp(at.x*.5,edge,.5-edge),0.);
	vec4 near = texture(place_hue,vec3(across.x,at.yz)), far = texture(place_hue,vec3(across.x+.5,at.yz));
	light.tone = mat4(vec4(place_tone(near.xy),0.),vec4(place_tone(near.zw),0.),vec4(place_tone(far.xy),0.),vec4(place_tone(far.zw),0.));
	light.falling = place_mix(fall,light.tone);
	if (place_texel.z!=0. && place_loose<1.) {
		// How far a groove or a grain turns each source up or down.
		vec4 turn = clamp(fall/max(flat_,vec4(1e-9)),vec4(0.),vec4(2.4));
		vec3 kept;
		vec4 share;
		if (place_texel.z>0.) {
			vec4 lit = texture(place_faces,place_texel.xy);
			near = texture(place_marks,place_band(0.));
			far = texture(place_marks,place_band(1.));
			share = texture(place_marks,place_band(2.));
			mat4 tone = mat4(vec4(place_tone(near.xy),0.),vec4(place_tone(near.zw),0.),vec4(place_tone(far.xy),0.),vec4(place_tone(far.zw),0.));
			kept = place_mix(place_open(lit,place_plan[3])*turn,tone);
			if (place_loose<=0.) light.tone = tone;
		} else {
			vec4 w = place_power*turn;
			kept = place_c0.rgb*w.x+place_c1.rgb*w.y+place_c2.rgb*w.z+vec3(place_c0.a,place_c1.a,place_c2.a)*w.w;
			share = place_c3;
		}
		light.falling = mix(kept,light.falling,place_loose);
		light.seen = mix(vec4(share.xy,share.w,1.),light.seen,place_loose);
		light.contact = mix(share.z,1.,place_loose);
	}
	light.falling *= 1.+PLACE_TOE.x*exp(-dot(light.falling,vec3(.2126,.7152,.0722))/PLACE_TOE.y);
	light.falling += torch_return(place_world(p),place_from(n));
	return light;
}

vec4 place_picture(vec2 at, vec3 tile) {
	vec4 seen = textureLod(place_view,(tile.xy+1.+at*(tile.z-2.))/vec2(384.,256.),0.);
	return place_open(seen,place_plan[5]);
}

// The volume knows how much light comes from about there. A polished face also shows
// what stands there. The picture was taken in the middle of the room, so follow the
// reflection to the wall it meets and look there. The volume then says whether
// something is in the way.
vec2 place_sight(vec3 p, vec3 r, out vec3 d) {
	vec3 side = step(0.,r);
	vec3 wall = (mix(place_plan[7].xyz,place_plan[8].xyz,side)-p)/(mix(vec3(-1.),vec3(1.),side)*max(abs(r),vec3(1e-4)));
	d = normalize(p+r*max(0.,min(wall.x,min(wall.y,wall.z)))-place_plan[6].xyz);
	vec2 at = d.xz/(abs(d.x)+abs(d.y)+abs(d.z));
	if (d.y<0.) at = (1.-abs(at.yx))*mix(vec2(-1.),vec2(1.),step(0.,at));
	return at*.5+.5;
}

vec4 place_there(vec2 at, vec3 d, float grit, float open, vec4 toward) {
	vec3 sharp = vec3(0.,0.,256.), satin = vec3(256.,0.,128.), dull = vec3(256.,128.,64.);
	vec4 seen = grit<.35 ? mix(place_picture(at,sharp),place_picture(at,satin),smoothstep(.1,.35,grit))
			: mix(place_picture(at,satin),place_picture(at,dull),smoothstep(.35,.55,grit));
	vec4 k = clamp(sqrt(place_plan[10]*place_plan[10]+place_plan[11]*place_plan[11]+place_plan[12]*place_plan[12]),vec4(.001),vec4(.97));
	vec4 q = .5+.5*(place_plan[10]*d.x+place_plan[11]*d.y+place_plan[12]*d.z)/k;
	vec4 a = (1.-k)/(1.+k);
	vec4 due = place_plan[9]*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec4(0.)),1.+2.*k));
	return seen*smoothstep(vec4(.02),vec4(.35),toward/max(due,vec4(1e-7)))*open;
}

vec4 place_polish(vec3 p, vec3 r, float grit, float open, vec4 toward) {
	float share = 1.-smoothstep(.45,.7,grit);
	if (share<=0.) return toward;
	vec3 d;
	vec2 at = place_sight(p,r,d);
	return mix(toward,place_there(at,d,grit,open,toward),share);
}

// The same in colour. A lamp at the other end of the room is as warm in the glass as it is
// over there, whatever light the glass itself hangs in. Light that was traced before the
// picture kept its colours has nothing in that corner: then the colours from here must do.
vec3 place_mirrored(vec3 p, vec3 r, float grit, float open, PlaceLight light) {
	vec3 here = place_mix(light.toward,light.tone);
	float share = 1.-smoothstep(.45,.7,grit);
	if (share<=0.) return here;
	vec3 d;
	vec2 at = place_sight(p,r,d);
	vec4 near = textureLod(place_view,(vec2(321.,129.)+at*62.)/vec2(384.,256.),0.), far = textureLod(place_view,(vec2(257.,193.)+at*62.)/vec2(384.,256.),0.);
	mat4 tone = near.x+near.y<.02 ? light.tone
			: mat4(vec4(place_tone(near.xy),0.),vec4(place_tone(near.zw),0.),vec4(place_tone(far.xy),0.),vec4(place_tone(far.zw),0.));
	return mix(here,place_mix(place_there(at,d,grit,open,light.toward),tone),share);
}

float place_below(float x) {
	return 1./(1.+exp(-x*(1.5976+.07056*x*x)));
}

// A straight lamp in a face of this gloss, as a share of its radiance. A facet
// that mirrors it into the eye has a certain slope, and all the slopes that do
// lie in a narrow band. Count the facets of the face that fall into it. A floor
// seen at a low angle draws a lamp out towards the viewer by itself this way.
// The band of a long lamp close by is bent. A polished face shows only the piece
// round the place that it mirrors, and that piece is as good as straight.
float place_line(vec3 p, vec3 n, vec3 v, vec3 s, vec3 t, vec3 a, vec3 b, float radius, float alpha) {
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
	share.x = (place_below((off+broad)*q.x)-place_below((off-broad)*q.x))*(place_below((from+size)*q.x)-place_below(from*q.x));
	share.y = (place_below((off+broad)*q.y)-place_below((off-broad)*q.y))*(place_below((from+size)*q.y)-place_below(from*q.y));
	float facing = max(dot(n,v),.05);
	float shape = min(dot(v,h)/(facing*over),6.);
	// Facets of a rough coat hide one another at a glancing angle.
	float hidden = up*facing/(mix(up,1.,.5*alpha)*mix(facing,1.,.5*alpha));
	return dot(share,vec2(.68,.32))*shape*hidden*smoothstep(0.,.03,up);
}

vec3 place_shine(vec3 p, vec3 n, vec3 v, float grit, vec3 f0, PlaceLight light) {
	float share = 1.-smoothstep(.55,.8,grit);
	if (share<=0.) return vec3(0.);
	vec3 s = normalize(cross(n,abs(n.y)<.9 ? vec3(0.,1.,0.) : vec3(1.,0.,0.))), t = cross(n,s);
	float alpha = max(grit*grit,.004);
	vec3 seen = vec3(0.);
	int count = int(place_plan[1].w+.5);
	for (int i = 0; i<count; i++) {
		int g = int(place_lamps[i*3+1].w+.5);
		float level = place_power[g]*light.seen[g];
		if (level<=0.) continue;
		seen += place_lamps[i*3+2].rgb*(level*place_line(p,n,v,s,t,place_lamps[i*3].xyz,place_lamps[i*3+1].xyz,place_lamps[i*3].w,alpha));
	}
	float facing = clamp(dot(n,v),.03,1.);
	return seen*(f0+(1.-f0)*pow(1.-facing,5.))*share;
}

// The buffer shows contours in light this low. Spread them out, anew in every
// frame: a pattern that stands still is a net in front of the picture.
float place_grain(vec2 pixel) {
	return fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))))-.5;
}

struct PlaceSurface {
	vec3 seen;
	vec3 base;
	vec3 mirror;
	float grit;
};

vec3 place_unit(vec3 v, vec3 otherwise) {
	float square = dot(v,v);
	return square>1e-10 && square<1e10 ? v*inversesqrt(square) : otherwise;
}

// A round edge thinner than a pixel shows all its sides at once, and together
// they look back at the eye. Its own normal is taken in the middle of the pixel,
// has run on past the edge there and lights up by luck: a row of beads.
float place_slight() {
	vec3 across = dFdx(place_normal);
	vec3 down = dFdy(place_normal);
	return smoothstep(.3,1.5,.5*(dot(across,across)+dot(down,down)));
}

// The side of the face that is seen, taken from the face itself.
vec3 place_facing(vec3 n, vec3 p, vec3 v) {
	vec3 face = cross(dFdx(p),dFdy(p));
	n = dot(n,face)*dot(face,v)<0. ? -n : n;
	n = mix(n,v,place_slight());
	return normalize(n+v*max(0.,.1-dot(n,v)));
}

PlaceSurface place_surface(vec3 normal, vec3 view, mat4 to_world, vec2 pixel, vec3 colour, float rough, float metal, float cavity, vec3 glow) {
	vec3 n = place_into(mat3(to_world)*normal);
	vec3 v = place_into(normalize(mat3(to_world)*view));
	vec3 g = place_unit(place_normal,n);
	g = dot(g,n)<0. ? -g : g;
	float slight = place_slight();
	g = normalize(mix(g,v,slight));
	vec3 r = reflect(-v,n);
	PlaceLight light = place_lit(place_at,g,n,r);
	colour = clamp(colour,vec3(0.),vec3(1.));
	metal = clamp(metal,0.,1.);
	PlaceSurface s;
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
	vec3 around = place_mirrored(place_at,r,s.grit,smoothstep(.1,.75,light.contact),light);
	// Where the normal turns half round inside one pixel, its direction there is
	// a matter of luck. Do not let it find a lamp that the face does not see.
	around = mix(around,min(around,light.falling),smoothstep(.12,.5,change));
	vec3 shine = fresnel*around+place_shine(place_at,n,v,s.grit,s.mirror,light);
	// Wool and linen have no highlight. They have a nap, and the light that comes from
	// behind it stands in it like a pale rim.
	shine *= 1.-step(.001,place_sheen);
	// White a hand away from a lamp is many times brighter than white on film. Where it
	// ends within a pixel the mean of the two would still be white, and the edge a
	// staircase. Bend it over before that mean is taken.
	vec3 dull = s.base*light.falling*(1.+place_sheen*3.*pow(1.-facing,3.));
	float top = max(dull.r,max(dull.g,dull.b));
	dull *= top>.55 ? (.55+.62*(1.-exp(-(top-.55)/.62)))/top : 1.;
	shine *= mix(cavity,1.,.3);
	shine /= 1.+max(shine.r,max(shine.g,shine.b))*.22;
	s.seen = dull+shine+glow;
	s.seen = max(vec3(0.),s.seen*(1.+place_grain(pixel)*.03));
	return s;
}

// The radiance above is already complete, so hand it to the renderer as light
// that falls on a white surface. That keeps it linear all the way.
#define PLACE_SURFACE(colour, rough, metal, cavity, glow) NORMAL = place_facing(place_unit(NORMAL,VIEW),VERTEX,VIEW); PlaceSurface place_face = place_surface(NORMAL,VIEW,INV_VIEW_MATRIX,FRAGCOORD.xy,colour,rough,metal,cavity,glow); place_seen = place_face.seen; place_base = place_face.base; place_mirror = place_face.mirror; place_rough = place_face.grit; ALBEDO = vec3(1.); IRRADIANCE = vec4(place_seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;

// Lean a normal by slopes that are given along a sheet laid at `lie`, in the same
// unit as lie. Needs no tangents. All in view space.
vec3 place_bump(vec3 n, vec3 p, vec2 lie, vec2 slope) {
	vec3 px = dFdx(p), py = dFdy(p);
	vec2 lx = dFdx(lie), ly = dFdy(lie);
	vec3 r1 = cross(py,n), r2 = cross(n,px);
	float det = dot(px,r1);
	vec3 lean = sign(det)*(dot(slope,lx)*r1+dot(slope,ly)*r2);
	return normalize(max(abs(det),1e-14)*n-lean);
}

float place_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(3.14159265*d*d);
}

#ifndef PLACE_OWN_LIGHT
void light() {
	float facing = dot(NORMAL,LIGHT);
	if (facing>0. && ATTENUATION>0.) {
		vec3 h = normalize(LIGHT+VIEW);
		float nh = clamp(dot(NORMAL,h),0.,1.);
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float a = place_rough*place_rough;
		bool torch = torch_is(SPECULAR_AMOUNT);
		// The torch is a bright coil in a mirror as wide as three fingers.
		float bulb = place_facet(nh,min(1.,a+.022));
		float bowl = place_facet(nh,min(1.,a+.06));
		float shape = min(mix(bulb,bowl,.42),42.);
		float shade = .5/(facing*mix(nv,1.,a)+nv*mix(facing,1.,a));
		vec3 fresnel = place_mirror+(1.-place_mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
		vec3 from = place_world(place_at);
		vec3 falling = torch ? torch_falling(from)*torch_shade(from,ATTENUATION)*3.14159265 : LIGHT_COLOR*ATTENUATION;
		// The eye closes a little when the beam lands an arm's length away.
		falling /= 1.+(place_sheen>0. ? .050 : .018)*max(falling.r,max(falling.g,falling.b));
		vec3 sum;
		if (place_sheen>0.) {
			// Fibres shade one another: as bright from the side as from the front, darker
			// than a smooth face where light and eye look straight at it.
			float nl = facing, lv = dot(LIGHT,VIEW);
			float turn = (lv-nl*nv)/max(max(nl,nv),.05);
			sum = place_base*.318309886*(.62+.42*max(turn,0.)+place_sheen*.9*pow(1.-nv,3.))*facing*falling;
		} else sum = (place_base*.318309886+fresnel*shape*shade)*facing*falling;
		if (abs(SPECULAR_AMOUNT-PLACE_SHADOWED)<.004 || abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) {
			// This renderer adds shadowed lights after encoding for display.
			// Return the step that they make there, not the light itself.
			sum = place_radiance(place_display(place_seen+sum)-place_display(place_seen));
		}
		SPECULAR_LIGHT += sum;
	}
}
#endif
#endif
