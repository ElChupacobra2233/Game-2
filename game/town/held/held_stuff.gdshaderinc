// What the flashlight and the iron are made of, in the hand and on the wall. The three
// sheets come from tools/things/model.py. COLOR.r is how much of the room a point sees past
// the hand that holds it, COLOR.g what it is made of.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stuff : filter_linear_mipmap_anisotropic, repeat_enable;
const float STEEP = 1.5;
varying vec3 along;
varying vec3 across;


struct HeldThing {vec3 seen; vec3 albedo; vec3 normal; vec3 view; float metal; float rough; float open; float kind;};

// A round light of some size in a glossy face. falling is what it gives to white paper.
vec3 lamp_in(vec3 n, vec3 v, vec3 to, float size, vec3 falling, float rough, vec3 f0) {
	float d = max(length(to),.001);
	vec3 l = to/d;
	float facing = dot(n,l);
	if (facing<=0.) return vec3(0.);
	vec3 h = normalize(l+v);
	float a = max(rough*rough,.0025);
	float wide = min(1.,a+.5*size/d);
	float nv = clamp(dot(n,v),.04,1.);
	float shade = .5/(facing*mix(nv,1.,wide)+nv*mix(facing,1.,wide));
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(l,h),0.,1.),5.);
	return 3.14159265*fresnel*min(hall_facet(clamp(dot(n,h),0.,1.),wide),60.)*shade*facing*falling;
}

HeldThing held_thing(vec2 uv, vec4 colour, vec3 eye) {
	vec3 p = hall_position;
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(eye-p);
	vec4 s = texture(surface,uv), r = texture(relief,uv);
	vec2 m = texture(stuff,uv).rg;
	vec3 albedo = hall_linear(s.rgb);
	float metal = m.r;
	vec2 slope = (r.rg*2.-1.)*STEEP;
	float lost = max(r.b*STEEP*STEEP-dot(slope,slope),0.);
	float kind = floor(colour.g*4.+.5);
	float rough = s.a;
	if (kind==1.) {	// Rubber over the switch.
		albedo = vec3(.018); metal = 0.; rough = .62; slope = vec2(0.); lost = 0.;
	}
	vec3 n = normalize(g-normalize(along)*slope.x+normalize(across)*slope.y);
	vec3 dx = dFdx(g), dy = dFdy(g);
	float alpha = rough*rough;
	alpha = sqrt(min(1.,alpha*alpha+lost+min(.5*(dot(dx,dx)+dot(dy,dy)),.10)));
	rough = sqrt(alpha);
	n = normalize(n+v*max(0.,.06-dot(n,v)));
	float open = colour.r*mix(1.,r.a,.8);
	vec3 f0 = mix(vec3(.04),albedo,metal);
	vec3 seen = hall_shade_surface(p,g,n,v,albedo,rough,metal,open);
	// The bright patch ahead and the lit air in front of the lens, on the gloss.
	float clear = clamp(open*1.5-.15,0.,1.);
	vec3 to = torch_patch.xyz-p;
	float square = dot(to,to)+torch_face.w;
	if (torch_patch.w>0.) seen += clear*lamp_in(n,v,to,2.*sqrt(torch_face.w),TORCH_COLOUR*vec3(1.,.93,.84)*torch_patch.w*max(dot(torch_face.xyz,-normalize(to)),0.)/square,rough,f0);
	to = held[HELD_HAZE].xyz-p;
	seen += clear*lamp_in(n,v,to,.16,TORCH_COLOUR*held[HELD_HAZE].w/(dot(to,to)+.006),rough,f0);
	// What stands behind whoever holds it: soft and from above.
	seen += clear*lamp_in(n,v,held[HELD_FROM].xyz*2.,2.2,held[HELD_FILL].rgb+held_around(held[HELD_FROM].xyz)*.5,rough,f0);
	return HeldThing(seen,albedo,n,v,metal,rough,open,kind);
}
