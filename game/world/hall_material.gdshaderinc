// How the finishes of the hall lie on its surfaces. Every sheet is cut in
// metres and placed by position in the room, so wear stays where it was caused.
// tools/station/hall_finishes.py makes the sheets and describes their channels.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.

// Metres along the face and down it. The step from pixel to pixel may be laid
// the same way, which keeps the maps sharp across the corner of a part.
vec2 hall_lay(vec3 p, vec3 g) {
	vec3 a = abs(g);
	if (a.y>max(a.x,a.z)) return p.xz;
	return vec2(a.x>a.z ? p.z : p.x,-p.y);
}

// Four neighbouring pixels share one choice of where to read a sheet. Where the
// choice changed between them, a card would take the jump for distance and
// read a blur, which breaks the dark joint between two boards into dashes.
vec3 hall_shared(vec3 x, vec2 pixel) {
	vec2 q = (fract(pixel*.5)*2.-1.)*vec2(dFdx(pixel.x),dFdy(pixel.y));
	return x-dFdx(x)*q.x-dFdy(x)*q.y;
}

// Slopes of a sheet, turned into the room. A facet that leans away from the
// eye is hidden behind its own edge.
vec3 hall_bump(vec3 g, vec2 slope, vec3 v) {
	vec3 a = abs(g);
	vec3 lean = a.y>max(a.x,a.z) ? vec3(slope.x,0.,-slope.y)
			: a.x>a.z ? vec3(0.,slope.y,slope.x) : vec3(slope,0.);
	vec3 n = normalize(g*sqrt(max(1.-dot(slope,slope),.05))+lean-g*dot(g,lean));
	return normalize(n+v*max(0.,.05-dot(n,v)));
}

// Within one pixel an arris turns through every angle. Spread its shine by as
// much, or it breaks into dashes from across the hall and crawls underfoot.
float hall_spread(vec3 g, float rough) {
	vec3 a = dFdx(g), b = dFdy(g);
	float turn = min(.32*(dot(a,a)+dot(b,b)),.30);
	return sqrt(sqrt(rough*rough*rough*rough+turn));
}

// An arris much thinner than a pixel is met by one pixel in three, and what shines
// in it would come out as a row of beads. This says how much of it is left, from 1
// on anything that fills its pixels to 0. Let the shine go with it.
float hall_whole(vec3 g) {
	return 1.-smoothstep(.45,1.5,length(dFdx(g))+length(dFdy(g)));
}

// Facets of a rough coat hide one another at a glancing angle, so dull varnish
// does not turn silver along the wall. This is the share of the gloss left over.
float hall_masked(float facing, float rough) {
	float a = rough*rough, k = max(facing,.05);
	return 2./(1.+sqrt(1.+a*a*(1./(k*k)-1.)));
}

// The same as a cavity for hall_shade_surface, which lets .35 of the gloss out
// of any hole. Divide the albedo by it to leave the light of the paint alone.
float hall_shut(float cavity, float facing, float rough) {
	return max(cavity-(1.-hall_masked(facing,rough))*(.54+cavity),.04);
}

// Close up the sheets run out of pixels. Pores and dust carry on from there:
// slopes in xy, soft noise in z and specks in w, all fading with distance.
vec4 hall_grit(vec2 at, vec2 dx, vec2 dy) {
	float size = length(abs(dx)+abs(dy));
	float near = 1.-smoothstep(.0012,.0038,size);
	if (near<=0.) return vec4(0.);
	return (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
}

// The lamp on the dispatch desk, found again in whatever faces back up the
// hall. It is weaker in a face that looks straight at somebody, because then
// they stand in its way. The field knows what else does, and holds the light
// of the whole room, of which the lamp itself is the smaller part.
const float HALL_DIRECT = .30;

// How bright a white card is that is held up to the desk at this place.
vec3 hall_card(vec3 p, vec3 g) {
	return hall_office*hall_lobe(hall_cell(hall_coordinates(p+g*.04),2.),HALL_FIELD_SCALE.z,normalize(HALL_DESK-p))*hall_power.z*hall_stood(p);
}

vec3 hall_lamp(vec3 card, vec3 p, vec3 g, vec3 n, vec3 eye, float rough, vec3 f0) {
	vec3 v = normalize(eye-p), l = normalize(HALL_DESK-p);
	float facing = dot(n,l);
	if (facing<.05) return vec3(0.);
	float past = mix(.40,1.,smoothstep(.05,.55,length(cross(eye-p,l))));
	vec3 h = normalize(l+v);
	// A rod turns through its whole curve in a few pixels and not at all along
	// its length. Spread the lobe across it only, and the line of light stays.
	vec3 s = normalize(cross(n,abs(n.y)<.9 ? vec3(0.,1.,0.) : vec3(1.,0.,0.))), t = cross(n,s);
	vec3 a = dFdx(g), b = dFdy(g);
	vec2 da = vec2(dot(a,s),dot(a,t)), db = vec2(dot(b,s),dot(b,t));
	float own = rough*rough+.02;
	vec3 wide = vec3(own*own)*vec3(1.,1.,0.)+min(.32*vec3(da.x*da.x+db.x*db.x,da.y*da.y+db.y*db.y,da.x*da.y+db.x*db.y),vec3(.12));
	float area = max(wide.x*wide.y-wide.z*wide.z,1e-6);
	vec2 off = vec2(dot(h,s),dot(h,t))/max(dot(h,n),.05);
	float lean = max((off.x*off.x*wide.y+off.y*off.y*wide.x-2.*off.x*off.y*wide.z)/area,0.);
	float glint = min(.25/(sqrt(area)*(1.+lean)*(1.+lean)*mix(facing*max(dot(n,v),.05),1.,own)),30.);
	return card*HALL_DIRECT*facing*past*glint*(f0+(1.-f0)*pow(1.-max(dot(v,h),0.),5.));
}

vec3 hall_desk(vec3 p, vec3 g, vec3 n, vec3 eye, float rough, vec3 f0) {
	return hall_lamp(hall_card(p,g),p,g,n,eye,rough,f0);
}

// What a polished face shows: the hall as it is lit, the dispatch room behind
// its open end, and the dark outline of whoever stands there and looks.
vec3 hall_mirrored(vec3 p, vec3 r, vec3 eye, vec3 card, float rough) {
	vec3 way = step(vec3(0.),r);
	vec3 to = (mix(vec3(-.89,0.,4.),vec3(.89,2.85,8.),way)-p)/(r+(way-.5)*.0002);
	vec3 at = p+r*max(min(to.x,min(to.y,to.z)),0.);
	vec2 uv = vec2((at.z-4.)*.25,1.-at.y/2.85);
	vec4 chart = way.x>.5 ? HALL_LANTERN : HALL_COATS;
	vec3 coat = at.y>.97 ? vec3(.067,.070,.050) : vec3(.071,.038,.019);
	if (to.y<min(to.x,to.z)) {
		uv.y = (at.x+.89)/1.78;
		chart = way.y<.5 ? HALL_FLOOR : HALL_CEILING;
		coat = way.y<.5 ? vec3(.153,.128,.098) : vec3(.067,.070,.050);
	} else if (to.z<to.x) {
		uv.x = (at.x+.89)/1.78;
		chart = HALL_DOOR;
		coat = vec3(.031,.036,.029);
	}
	vec4 lit = texture(hall_light,chart.xy+clamp(uv,0.,1.)*chart.zw);
	lit = lit*lit*lit*HALL_SURFACE_SCALE;
	vec3 image = coat*(HALL_SKY*(lit.r+lit.g)*hall_power.x+HALL_CAGE*hall_shaded(lit.b*hall_power.y)
			+hall_office*(lit.a+HALL_FILL)*hall_power.z*hall_stood(at));
	if (to.z<min(to.x,to.y) && r.z>0.) {
		// The storm shows under the door for the whole width of the leaf.
		image += HALL_SKY*hall_power.x*.11*smoothstep(.060,.030,at.y)*smoothstep(.48,.40,abs(at.x));
	}
	if (r.z>-.02) return image;
	// A white card down here is lit by one doorway, so what shines through that
	// must be far brighter than the card. The desk is the middle of it.
	float soft = .03+1.6*rough*rough, far = p.z-4.;
	vec3 out_there = p-r*far/r.z;
	vec2 frame = vec2(.89-abs(out_there.x),min(out_there.y,2.85-out_there.y));
	vec2 seen = smoothstep(vec2(-soft),vec2(soft),frame);
	vec2 off = ((p-r*(p.z-.2)/r.z).xy-vec2(.1,1.3))/vec2(1.6,1.45);
	vec3 room = card*(1.-HALL_DIRECT)*.094*(p.z+.4)*(p.z+.4)/hall_stood(p)*(.29+2.2*exp(-dot(off,off)));
	vec3 past = p+r*max(dot(eye-p,r),0.)-eye;
	float wide = mix(.10,.23,smoothstep(-.08,-.30,past.y));
	float body = smoothstep(wide-soft,wide+.04+soft,length(vec2(past.x,max(past.y,0.))));
	return mix(image,room*mix(.10,1.,body),seen.x*seen.y);
}

// Even the darkest corner of a glossy coat shows a little of the rest of the hall,
// and by night that is grey.
const vec3 HALL_DUSK = vec3(.00060,.00074,.00086);

// Runs, laps and grain all stand upright on a wall. It draws the lantern out up and
// down, this many times as far as across, and breaks it into streaks. No streak is
// brighter than what the coat can mirror of the jar.
const float HALL_DRAWN = 3.2;
const float HALL_JAR = .15;

vec3 hall_run(vec3 p, vec3 n, vec3 v, float alpha, vec3 f0) {
	vec3 l = HALL_LAMP-p;
	float d = max(length(l),.06);
	l /= d;
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float nv = clamp(dot(n,v),.04,1.);
	float a = alpha+.045/d;
	float rise = h.y-n.y*nh;
	float lean = (max(1.-nh*nh-rise*rise,0.)+rise*rise/(HALL_DRAWN*HALL_DRAWN))/(nh*nh*a*a);
	float size = .115/d;
	float share = hall_fill(size,3.54*alpha)*hall_fill(size,3.54*alpha*nv);
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return .20*fresnel*share/((1.+lean)*(1.+lean))*smoothstep(0.,.05,dot(n,l));
}

// Water runs down a wall in ridges, and swells and thins on its way. Somewhere on each
// of them lies the facet that shows a source, so a wall full of runs takes its light
// from the side as well: turn the normal that way, as far as the ridges reach.
vec3 hall_ridged(vec3 n, vec3 v, vec3 to, float reach) {
	vec3 s = normalize(vec3(n.z,1e-5,-n.x));
	vec3 h = normalize(to)+v;
	vec2 k = vec2(dot(h,s),h.y)/max(dot(h,n),.12);
	return normalize(n+s*clamp(k.x,-reach,reach)+vec3(0.,clamp(k.y,-.42*reach,.42*reach),0.));
}

// A round that runs along the hall, like a rail, a bead or a pull. Whatever part of it a
// pixel meets, the facet that shows a source is somewhere on it: this is that facet, and
// in w how much of its light falls into this pixel. The line stays whole from across the hall.
vec4 hall_round(vec3 p, vec3 g, vec3 v, vec3 to, float radius, float alpha) {
	vec2 m = normalize((normalize(to)+v).xy), f = normalize(g.xy+vec2(1e-5));
	float turn = .80*length(vec4(dFdx(p).xy,dFdy(p).xy))/radius, own = .5*alpha+.07;
	float wide = own*own+turn*turn, off = 1.-dot(m,f);
	return vec4(m,0.,own/sqrt(wide)*exp(-off/wide));
}

// hall_shade_surface for stock that may be metal. Paint and rubber come out the
// same. Metal has no colour of its own to show and lives by what it mirrors.
// Hands and lacquer leave a haze on it, a share of the whole room at once.
// Glare says how much of the pane a coat holds: HALL_GLARE is what the film shows
// of it in paint, a polished arris has more. Wet is the share of the face under
// running water, whose ridges the relief no longer shows beyond a pixel size of far.
// Carry belongs to walls, see hall_settle. Bar is for a round that runs along the hall:
// its radius, and how much of the pane it holds. It has the pane before it where the traced
// volume only knows the wall behind.
vec3 hall_shade_coat(vec3 p, vec3 g, vec3 n, vec3 v, vec3 eye, vec3 albedo, float rough, float tight, float metal, float haze, float cavity, float glare, float wet, float far, float carry, vec2 bar) {
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	hall_settle(h,p,g,n,metal,carry);
	vec3 f0 = mix(vec3(.04),albedo,metal);
	vec3 card = hall_card(p,g);
	if (metal>.1) h.around = mix(h.around,hall_mirrored(p,r,eye,card,rough)/mix(1.,.5,rough),metal*(1.-haze)*(1.-.75*smoothstep(.35,.85,rough)));
	vec3 seen = albedo*(1.-metal)*cavity*(h.glass+h.lantern+h.room);
	// Paint shows the pane as the film does. Metal has the storm itself on its edges.
	vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-clamp(dot(n,v),.03,1.),5.);
	float alpha = max(rough*rough,.0025);
	vec3 shine, jar = HALL_CAGE*hall_power.y*HALL_BULB*h.sees_lantern;
	if (bar.x>0.) {
		vec4 a = hall_round(p,g,v,HALL_PANE-p,bar.x,alpha), b = hall_round(p,g,v,HALL_LAMP-p,bar.x,alpha);
		shine = HALL_SKY*hall_power.x*bar.y*(1.-.56*hall_visitor)*a.w*hall_sheet(p,a.xyz,v,reflect(-v,a.xyz),alpha,f0,HALL_PANE,vec2(.391,.392));
		jar *= .5*b.w*hall_bulb(p,b.xyz,v,alpha,f0);
	} else {
		shine = HALL_SKY*hall_power.x*h.sees_glass*(
				mix(glare,1.4,metal*metal)*(1.-.56*hall_visitor)*hall_sheet(p,n,v,r,alpha,f0,HALL_PANE,vec2(.391,.392))
				+.03*HALL_LEAK*hall_sheet(p,n,v,r,alpha,f0,HALL_GAP,vec2(.09,.0105)));
		jar *= metal<.5 && carry>.2 ? hall_run(p,n,v,alpha,f0) : mix(.30,1.,metal)*hall_bulb(p,n,v,alpha,f0);
	}
	shine += metal<.5 ? jar/(1.+jar.r/HALL_JAR) : jar;
	if (wet>.01) {
		float reach = mix(.02,.55,far), share = min(1.,.17/reach);
		vec3 a = hall_ridged(n,v,HALL_PANE-p,reach), b = hall_ridged(n,v,HALL_LAMP-p,reach);
		vec3 drops = HALL_SKY*hall_power.x*h.sees_glass*(1.-.56*hall_visitor)*hall_sheet(p,a,v,reflect(-v,a),.030,vec3(.03),HALL_PANE,vec2(.391,.392));
		// The recorder keeps the lantern off the lower half of the corner beside it, but
		// the runs come down from above it and bring the light along.
		float brought = max(h.sees_lantern,smoothstep(.85,1.65,p.y)*smoothstep(.25,.6,p.x)*step(7.85,p.z));
		vec3 red = HALL_CAGE*hall_power.y*HALL_BULB*brought*11.2*hall_run(p,b,v,.030,vec3(.03));
		shine = mix(shine,share*(drops+red/(1.+red.r/(2.3*HALL_JAR))),wet);
	}
	shine += fresnel*h.around*mix(1.,.5,rough);
	return seen+shine*mix(cavity,1.,.35)+hall_lamp(card,p,g,n,eye,tight,f0)*cavity*(1.+1.4*metal)+HALL_DUSK*hall_power.x*mix(.4,1.,cavity);
}

vec3 hall_shade_metal(vec3 p, vec3 g, vec3 n, vec3 v, vec3 eye, vec3 albedo, float rough, float tight, float metal, float haze, float cavity) {
	return hall_shade_coat(p,g,n,v,eye,albedo,rough,tight,metal,haze,cavity,HALL_GLARE,0.,0.,1.-metal,vec2(0.));
}
