shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled;
// What the beam leaves in the damp air between the glass and the wall that it meets. The
// light itself comes from world/torch.gd, a hand's breadth to the right of the eyes. What
// is seen of it here starts at the glass and ends in that patch.
#include "res://world/torch.gdshaderinc"
uniform vec4 glass = vec4(0.);	// The lens in the space of the eye, and how bright it is.
uniform float gain = 3.;
// As in held_light.gdshaderinc.
const float FOCUS = 1.6318517;
const float SHAPE = 16./9.;
varying vec3 air;
varying flat vec3 lens;	// In the world, where the eye sees it in the picture.
varying flat vec4 aim;	// From there to the patch, and how far that is.
varying flat vec3 beside;	// Across it, as torch.gdshaderinc has them.
varying flat vec3 above;

void vertex() {
	float shape = abs(PROJECTION_MATRIX[1][1]/PROJECTION_MATRIX[0][0]), s = min(1.,shape/SHAPE), w = -glass.z;
	vec2 at = vec2((-shape*w+s*(FOCUS*glass.x+SHAPE*w))/shape,s*(FOCUS*glass.y+w)-w);
	lens = (INV_VIEW_MATRIX*vec4(at/abs(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])),glass.z,1.)).xyz;
	vec3 way = torch_patch.xyz-lens;
	aim = vec4(normalize(way),length(way));
	beside = normalize(cross(aim.xyz,vec3(0.,1.,.0001)));
	above = cross(beside,aim.xyz);
	vec3 side = normalize(vec3(-aim.z,.0001,aim.x));
	vec3 up = cross(side,aim.xyz);
	air = lens-aim.xyz*.02+(side*VERTEX.x+up*VERTEX.y+aim.xyz*VERTEX.z)*min(aim.w,5.);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(air,1.);
	// Right behind the arms, which hide it, and before everything else.
	POSITION.z = sign(PROJECTION_MATRIX[3][2])*POSITION.w*.95;
	if (dot(MODELVIEW_MATRIX[3].xyz,MODELVIEW_MATRIX[3].xyz)>.0004) POSITION = vec4(0.,0.,-2.,1.);	// For her own eyes only.
}

vec3 shown(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

// The beam of torch.gdshaderinc, from another place. Off: how far beside the axis for a metre along it.
float falling(vec2 off) {
	float r = length(off), q = r/(TORCH_SPREAD*TORCH_WIDE);
	float beam = textureLod(torch_beam,.5+.5*off*sqrt(min(q,1.))/max(r,1e-5),0.).r;
	return beam*beam+TORCH_SKIRT*smoothstep(1.,.55,q);
}

// As wide as this it is at the lens, which is a disc, and by so much wider with every metre.
const vec2 CORE = vec2(.022,.30);
const vec2 EDGE = vec2(.030,.62);
const int STEPS = 12;	// Within the beam. Twelve of them are nearer to four hundred than twenty along the whole look.

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(air-eye);
	// The wall that the patch lies on ends it.
	float down = dot(look,torch_face.xyz);
	float end = down<-.02 ? dot(torch_patch.xyz-eye,torch_face.xyz)/down : aim.w;
	end = clamp(end,0.,min(aim.w*1.2,5.));
	// The eye and the look as the lens has them: beside the axis, above it, along it.
	vec3 from = vec3(dot(eye-lens,beside),dot(eye-lens,above),dot(eye-lens,aim.xyz));
	vec3 go = vec3(dot(look,beside),dot(look,above),dot(look,aim.xyz));
	// Where the look goes into the cone of EDGE and out of it again. Behind the lens there is nothing.
	float wide = EDGE.x+EDGE.y*from.z, wider = EDGE.y*go.z;
	float c2 = dot(go.xy,go.xy)-wider*wider, c1 = dot(from.xy,go.xy)-wide*wider, c0 = dot(from.xy,from.xy)-wide*wide;
	float root = c1*c1-c2*c0, begin = .10;
	if (root<=0.) { if (c2>0.) end = 0.; }
	else {
		float q = -c1-(c1<0. ? -1. : 1.)*sqrt(root);
		vec2 hits = vec2(q/(abs(c2)<1e-6 ? 1e-6 : c2),c0/(abs(q)<1e-6 ? 1e-6 : q));
		float first = min(hits.x,hits.y), last = max(hits.x,hits.y);
		if (c2>0.) { begin = max(begin,first); end = min(end,last); }
		else if (go.z>0.) begin = max(begin,last);
		else end = min(end,first);
	}
	if (go.z>1e-4) begin = max(begin,-from.z/go.z); else if (go.z<-1e-4) end = min(end,-from.z/go.z);
	if (end<=begin) discard;
	float foot = -dot(from,go);
	float off = max(.012,length(from+go*foot));
	float a = atan((begin-foot)/off), b = atan((end-foot)/off);
	float sum = 0.;
	for (int i=0; i<STEPS; i++) {
		vec3 to = from+go*(foot+off*tan(mix(a,b,(float(i)+.5)/float(STEPS))));
		float across = length(to.xy), dd = max(1.6e-5,dot(to,to));
		vec4 side = vec4(CORE.x+CORE.y*to.z,EDGE.x+EDGE.y*to.z,0.,.05);
		vec2 soft = smoothstep(side.xz,side.yw,vec2(across,to.z));
		sum += falling(to.xy/(to.z+.10))*(1.-soft.x)*soft.y*exp(-.25*sqrt(dd))*dd/(dd+.0016);
	}
	vec3 glow = TORCH_COLOUR*(glass.w*sum*(b-a)/(float(STEPS)*off)*gain*.0020);
	glow = glow/(1.+.6*glow);
	// It is added to a picture that is already as the screen shows it. Behind the beam it
	// is about this dark.
	vec3 behind = vec3(.012,.010,.008);
	ALBEDO = radiance(shown(behind+glow)-shown(behind));
	ALPHA = 1.;
}
