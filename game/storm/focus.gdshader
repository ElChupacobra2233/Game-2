shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The yard spread over the disc of an open iris, at half the size of the
// picture. Any two by two pixels share out one spiral of looks, and the panes
// read them together. RGB is linear light without what is brighter than LAMP, A
// the brightest thing within the disc. The panes add the lamps themselves, with
// the edge that a disc has. Without them there is none to be seen: a post in the
// light would end in a straight line on both sides, so the looks count less
// towards the rim.
uniform sampler2D yard : repeat_disable, filter_linear;
uniform float iris = 0.;	// Radius of the disc in picture heights.
uniform bool horizon = false;	// The panes show the yard sharp. Only their drops use this.
uniform vec4 part = vec4(0.,0.,1.,1.);	// Where the panes are in the picture, and how much of it they take up.
global uniform vec4 storm_state;
const float LAMP = .6;
const float RIM = 1.24;	// As much wider as the rim counts less.

void fragment() {
	vec2 size = vec2(textureSize(yard,0));
	vec2 reach = vec2(size.y/size.x,1.)*(horizon ? .05 : RIM*max(iris,1.4/size.y));
	vec3 sum = vec3(0.);
	float all = 0.;
	float top = 0.;
	ivec2 share = ivec2(FRAGCOORD.xy)%ivec2(2);
	int looks = horizon ? 24 : 96;
	float most = horizon ? .06+storm_state.x : LAMP;
	vec2 here = part.xy+UV*part.zw;
	for (int i=share.x+share.y*2;i<looks;i+=4) {
		float a = float(i)*2.3999632;
		float out_ = (float(i)+.5)/float(looks);
		vec3 c = textureLod(yard,here+vec2(cos(a),sin(a))*sqrt(out_)*reach,0.).rgb;
		c = c*(c*(c*.305306011+.682171111)+.012522878);
		float counts = horizon ? 1. : 1.-out_;
		sum += min(c,vec3(most))*counts;
		all += counts;
		top = max(top,max(c.r,max(c.g,c.b)));
	}
	COLOR = vec4(sum/all,top);
}
