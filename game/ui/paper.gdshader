shader_type canvas_item;
render_mode unshaded;
// A page held under the desk lamp. The print comes flat. This folds it,
// buckles it, tires its edges and lets a photograph shine. How much light
// falls on it is up to page_light.gdshader, which covers the marks as well.
#include "res://ui/desk_light.gdshaderinc"

uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec3 down = vec3(-9.);	// Creases that run down the page, in page widths.
uniform vec3 across = vec3(-9.);	// And across it, in page heights.
uniform vec4 page = vec4(171.,32.,938.,625.);	// Corner and size in design pixels.
uniform vec2 rest = vec2(938.,625.);	// Its size before the glass.
uniform float limp = 1.;	// Card stock keeps flatter than a county form.
uniform float gloss = 0.;	// The coat of a photograph.

// The panels of a folded sheet lean to one side and to the other in turn, and
// curl towards every crease that was never quite pressed out again.
float lean(float p,vec3 at,out float worn) {
	vec3 used = step(-1.,at);
	vec3 d = p-at;
	vec3 side = mix(vec3(1.),tanh(d/.0024),used);
	worn = dot(used,exp(-abs(d)/.0011));
	float curl = dot(used,exp(-abs(d)/.052));
	return side.x*side.y*side.z*max(used.x,max(used.y,used.z))*(1.+3.2*curl);
}

void fragment() {
	vec4 print = texture(TEXTURE,UV);
	bool tall = rest.y>rest.x;
	vec4 shape = texture(relief,tall ? UV.yx : UV);
	vec2 slope = (tall ? shape.gr : shape.rg)*2.-1.;
	slope *= .15*limp;
	float worn, rubbed;
	slope += .036*vec2(lean(UV.x+.00267*UV.y,down,worn),lean(UV.y-.003*UV.x,across,rubbed));
	worn += rubbed;
	// The tooth of the stock stays the same size however close it is held.
	vec2 stock = UV*rest/470.;
	float tooth = texture(relief,stock).b;
	vec2 grain = vec2(texture(relief,stock+vec2(.0016,0.)).b,texture(relief,stock+vec2(0.,.0016)).b)-tooth;
	slope -= grain*(gloss>0. ? .02 : .34);

	vec2 here = page.xy+UV*page.zw;
	vec3 l = normalize(vec3(DESK_LAMP.xy-here,DESK_LAMP.z));
	float facing = clamp(dot(normalize(vec3(-slope,1.)),l)/l.z,.35,1.6);
	vec3 ink = print.rgb;
	// Bare fibre where a crease has cracked the print, grey where hands were.
	ink = mix(ink,vec3(.80,.765,.67),clamp(worn,0.,1.)*.34*smoothstep(.30,.75,tooth));
	ink *= 1.-shape.a*vec3(.17,.215,.29)*(gloss>0. ? .4 : 1.);
	ink *= pow(mix(1.,facing,.86),.4545);

	if (gloss>0.) {
		// The lamp in the coat of the print. It stays put while the print moves,
		// and every buckle drags it out of shape.
		vec3 v = normalize(vec3(vec2(640.,330.)-here,1500.));
		vec3 m = normalize(vec3(-slope*.9-vec2(.105,-.062),1.));
		float c = max(dot(m,normalize(l+v)),0.);
		float a = .0036+.010*shape.a, b = .045;
		float near = a/(c*c*(a-1.)+1.), wide = b/(c*c*(b-1.)+1.);
		vec3 lit = pow(ink,vec3(2.2))+gloss*vec3(1.,.86,.66)*(near*near*.9+wide*wide*.10);
		ink = pow(lit,vec3(.4545));
	}

	// Nobody cuts a page this straight, and it has been in a drawer since.
	float close = page.z/rest.x;
	vec2 edge = min(UV,1.-UV)*page.zw;
	float ragged = (texture(relief,stock*.31+.4).b*.9+tooth*.5)*mix(.35,1.,limp);
	vec2 corner = max(3.2*close-edge,0.);
	float inside = min(min(edge.x,edge.y),3.2*close-length(corner))-ragged*close;
	COLOR = vec4(ink,print.a*smoothstep(0.,1.,inside/max(fwidth(edge.x+edge.y),.001)));
}
