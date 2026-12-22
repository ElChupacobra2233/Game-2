shader_type canvas_item;
render_mode unshaded;
// A page held under the desk lamp. The print comes flat. This turns it in the
// hand, folds it, buckles it, curls a corner, tires its edges and lets a
// photograph shine. How much light falls on it is up to page_light.gdshader,
// which covers the marks as well.
#include "res://ui/desk_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"

global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec3 down = vec3(-9.);	// Creases that run down the page, in page widths.
uniform vec3 across = vec3(-9.);	// And across it, in page heights.
uniform vec4 page = vec4(171.,32.,938.,625.);	// Corner and size in design pixels.
uniform vec2 rest = vec2(938.,625.);	// Its size before the glass.
uniform float limp = 1.;	// Card stock keeps flatter than a county form.
uniform float gloss = 0.;	// The coat of a photograph.
uniform float spread = 0.;	// How far the held page may reach beyond its place.
uniform vec4 laid = vec4(0.,0.,1.,1.);	// Which part of the relief this sheet got, and which way up.
uniform float sag = 0.;	// How round it hangs from the hand.
varying vec2 seen;

void vertex() {
	vec2 out_by = (UV*2.-1.)*spread;
	VERTEX += out_by;
	seen = page.xy+UV*page.zw+out_by;
}

// The panels of a folded sheet lean to one side and to the other in turn, and
// curl towards every crease that was never quite pressed out again.
float lean(float p,vec3 at,out float worn) {
	vec3 used = step(-1.,at);
	vec3 d = p-at;
	vec3 side = mix(vec3(1.),tanh(d/.0024),used);
	worn = dot(used,exp(-abs(d)/.0011));
	float bent = dot(used,exp(-abs(d)/.052));
	return side.x*side.y*side.z*max(used.x,max(used.y,used.z))*(1.+3.2*bent);
}

void fragment() {
	vec2 at = spread>0. ? (flat_of(seen)-page.xy)/page.zw : UV;
	float near = page.z/rest.x;	// How close it is held.
	vec4 bent = rolled(at,rest);
	at = bent.xy;
	float roll = bent.z;
	vec2 out_way = curl_way();
	vec4 print = texture(TEXTURE,at);
	bool tall = rest.y>rest.x;
	vec4 shape = texture(relief,laid.xy+(tall ? at.yx : at)*laid.zw);
	vec2 slope = (shape.rg*2.-1.)*laid.zw;
	if (tall) slope = slope.yx;
	slope *= .15*limp;
	float worn, rubbed;
	slope += .036*vec2(lean(at.x+.00267*at.y,down,worn),lean(at.y-.003*at.x,across,rubbed));
	worn += rubbed;
	// It hangs between the hand and the far edge.
	slope += sag*vec2(.115*(at.x-.36)+.030*sin(7.1*at.x+2.2*at.y+laid.x*9.),.060*sin(3.3*at.y+1.7*at.x+laid.y*7.));
	// The tooth of the stock stays the same size however close it is held.
	vec2 stock = at*rest/470.;
	float tooth = texture(relief,stock).b;
	vec2 grain = vec2(texture(relief,stock+vec2(.0016,0.)).b,texture(relief,stock+vec2(0.,.0016)).b)-tooth;
	slope -= grain*(gloss>0. ? .02 : .34);

	vec2 here = spread>0. ? seen : page.xy+UV*page.zw;
	vec3 l = normalize(vec3(DESK_LAMP.xy-here,DESK_LAMP.z));
	vec3 n = normalize(vec3(-slope,1.));
	float c = cos(roll), s = sin(roll);
	n = vec3(n.xy*mix(1.,c,step(.0001,roll))-out_way*s*n.z,n.z*c+dot(n.xy,out_way)*s);
	float facing = clamp(dot(n,l)/l.z,.0,1.6);
	// With the mains out all there is comes flat from the window side, and every
	// buckle stands out in it.
	vec3 pane = normalize(vec3(-1.,-.22,.55));
	float raking = clamp(dot(n,pane)/pane.z,.0,2.4);
	facing = mix(facing,mix(raking,1.,.35),spread>0. ? 1.-smoothstep(.05,.45,room_power.x) : 0.);
	// What a thin sheet lets through from its other side.
	facing = max(facing,.0)*.90+.10+.12*smoothstep(.9,1.7,roll);
	vec3 ink = print.rgb;
	// Bare fibre where a crease has cracked the print.
	ink = mix(ink,vec3(.80,.765,.67),clamp(worn,0.,1.)*.34*smoothstep(.30,.75,tooth));
	ink *= pow(mix(1.,facing,.92),.4545);

	if (gloss>0.) {
		// The lamp in the coat of the print. It stays put while the print moves,
		// and every buckle drags it out of shape.
		vec3 v = normalize(vec3(vec2(640.,330.)-here,1500.));
		vec3 m = normalize(vec3(-slope*.9-vec2(.105,-.062),1.));
		float glance = max(dot(m,normalize(l+v)),0.);
		float a = .0036+.010*shape.a, b = .045;
		float sharp = a/(glance*glance*(a-1.)+1.), wide = b/(glance*glance*(b-1.)+1.);
		vec3 lit = pow(ink,vec3(2.2))+gloss*vec3(1.,.86,.66)*(sharp*sharp*.9+wide*wide*.10)*clamp(room_power.x/.9+.35,0.,1.);
		ink = pow(lit,vec3(.4545));
	}

	// Nobody cuts a page this straight, and it has been in a drawer since.
	float ragged = (texture(relief,stock*.31+.4).b*.9+tooth*.5)*mix(.35,1.,limp);
	float inside = within(at,page.zw,near)-ragged*near;
	float one = max(fwidth(seen.x)+fwidth(seen.y),.001);
	COLOR = vec4(ink,print.a*bent.w*smoothstep(0.,1.,inside/one));
}
