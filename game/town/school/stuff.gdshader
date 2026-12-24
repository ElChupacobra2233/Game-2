shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Anything in the school that is not wall, floor, water or print. Paint comes from
// COLOR, what it is made of from a sheet of tools/town/school/stuffs.py that is
// laid on along the sides of the thing.
#include "res://town/school/inside.gdshaderinc"
#include "res://town/school/age.gdshaderinc"
uniform sampler2D tone : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool dressed = false;
uniform bool across = false;		// Its grain runs along z.
uniform int coat = 0;				// The little cupboards, cupboard.py: 1 to 3 a door, 4 what does not move.
uniform vec3 metres = vec3(1.);		// Size of the sheet along x, y and z.
uniform vec3 dye = vec3(1.);		// Over the paint, linear.
uniform bool aged = false;			// Stone of the front.
uniform float rough = .5;
uniform float metal = 0.;
uniform vec3 glow = vec3(0.);
uniform int burns = -1;				// The lamp of the place that the glow belongs to.
varying vec3 still;
varying vec3 own;

void vertex() { INSIDE_VERTEX still = VERTEX; own = NORMAL; }

void fragment() {
	vec3 n = AIR_NORMAL;
	vec3 c = night_linear(clamp(COLOR.rgb,0.,1.));
	c *= dye;
	float r = rough;
	if (aged) {
		vec3 at = air_point-vec3(-700.,0.,-100.);
		vec3 old = age(at,abs(n.y)>.6);
		float along = at.x+at.z;
		c *= .62+.40*cloud(vec2(along*1.1,at.y*1.6))+.16*cloud(vec2(along*21.,at.y*21.));
		c = mix(c,c*vec3(.30,.30,.28),clamp(old.x+.55*smoothstep(.62,.9,cloud(vec2(along*12.,at.y*.8))),0.,.85));
		c = mix(c,vec3(.022,.024,.014),old.y*.75);
		r = mix(r,.34,old.z*.7);
	}
	if (coat>0 && !(coat<4 && still.x>.0205)) {
		vec3 a = abs(own);
		bool side = a.x>max(a.y,a.z);
		vec2 at; vec3 right = vec3(0.,0.,-1.), up = vec3(0.,1.,0.);
		if (coat<4) {
			// Seen from inside it is the board of its neighbour.
			int k = own.x<-.5 ? coat%3 : coat-1;
			at = vec2(clamp(-still.z/1.16,.002,.998),clamp(1.-(still.y-.035)/.9,.002,.998));
			at = vec2(k==1 ? .5+at.x*.5 : at.x*.5,(at.y+(k==2 ? 1. : 0.))*.38671875);
		} else {
			vec3 q = still;
			if (side && own.x>0. && q.z>11.1) at = vec2(.5+.5*clamp((12.326-q.z)/1.214,.002,.998),.38671875*(1.+clamp(1.-(q.y+.016)/.9,.002,.998)));
			else {
				vec2 b = side ? vec2(-q.z,q.y) : a.y>a.z ? vec2(-q.z,-q.x) : vec2(q.x,q.y);
				if (a.y>a.z && !side) up = vec3(-1.,0.,0.);
				if (a.z>max(a.x,a.y)) right = vec3(1.,0.,0.);
				b = vec2(b.x/2.327,b.y/.527+.12);
				b.y = abs(fract(b.y*.5)*2.-1.);
				at = vec2(fract(b.x),.7754+.2230*b.y);
			}
		}
		vec2 dx = dFdx(still.zy+still.xx)/2.327, dy = dFdy(still.zy+still.xx)/2.327;
		vec4 s = textureGrad(shape,at,dx,dy);
		c = night_linear(textureGrad(tone,at,dx,dy).rgb);
		r = s.b;
		vec2 lean = s.rg*2.-1.;
		n = normalize(n+mat3(MODEL_MATRIX)*(right*lean.x+up*lean.y));
	} else if (dressed && coat==0) {
		vec3 a = abs(own);
		vec3 q = still/metres;
		bool top = a.y>max(a.x,a.z), side = a.x>a.z;
		vec2 at = top ? vec2(q.z,q.x) : side ? vec2(q.z,-q.y) : vec2(q.x,-q.y);
		if (across) at = top ? q.xz : side ? q.yz : vec2(q.x,-q.y);
		vec4 s = texture(shape,at);
		c *= night_linear(texture(tone,at).rgb)*1.25;
		r = s.b;
		vec3 right = top ? vec3(0.,0.,1.) : side ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
		vec3 up = top ? vec3(-1.,0.,0.) : vec3(0.,1.,0.);
		vec2 lean = s.rg*2.-1.;
		n = normalize(n+mat3(MODEL_MATRIX)*(right*lean.x+up*lean.y));
	}
	float lit = burns<0 ? 1. : max(air_power(burns).a,burns==0 ? air_power(3).a : 0.);
	INSIDE(n,c,r,metal,glow*lit)
}
