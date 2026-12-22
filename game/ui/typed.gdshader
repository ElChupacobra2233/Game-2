shader_type canvas_item;
render_mode unshaded, blend_mul;
// Carbon and rubber on a page. What a hammer or a hand pressed through comes
// off soft, misses the hollows of the stock and is never twice the same.
// The colour is that of the ink. Its alpha is how hard it was struck.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform float creep = .75;	// How far it has spread, in pixels of the type.
uniform float dry = .38;	// How much of the tooth it misses.
uniform float worn = 0.;	// Patches a rubber stamp never inked.
varying vec2 here;
varying vec4 ink;

void vertex() {
	here = VERTEX;
	ink = COLOR;
}

void fragment() {
	vec2 px = fwidth(UV)*creep;
	float c = texture(TEXTURE,UV).a*.36;
	c += .10*(texture(TEXTURE,UV+vec2(px.x,0.)).a+texture(TEXTURE,UV-vec2(px.x,0.)).a
		+texture(TEXTURE,UV+vec2(0.,px.y)).a+texture(TEXTURE,UV-vec2(0.,px.y)).a);
	c += .06*(texture(TEXTURE,UV+px).a+texture(TEXTURE,UV-px).a
		+texture(TEXTURE,UV+vec2(px.x,-px.y)).a+texture(TEXTURE,UV-vec2(px.x,-px.y)).a);
	float tooth = texture(relief,here/470.).b;
	float patchy = texture(relief,here/90.+.37).b*.55+texture(relief,here/31.).b*.45;
	float held = ink.a*(1.-dry*smoothstep(.44,.80,tooth));
	held *= mix(1.,smoothstep(.30,.52,patchy),worn);
	COLOR = vec4(mix(vec3(1.),ink.rgb,clamp(c*1.22,0.,1.)*held),1.);
}
