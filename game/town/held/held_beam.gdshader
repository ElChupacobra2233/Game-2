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

void vertex() {
	float shape = abs(PROJECTION_MATRIX[1][1]/PROJECTION_MATRIX[0][0]), s = min(1.,shape/SHAPE), w = -glass.z;
	vec2 at = vec2((-shape*w+s*(FOCUS*glass.x+SHAPE*w))/shape,s*(FOCUS*glass.y+w)-w);
	lens = (INV_VIEW_MATRIX*vec4(at/abs(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])),glass.z,1.)).xyz;
	vec3 way = torch_patch.xyz-lens;
	aim = vec4(normalize(way),length(way));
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

// The beam of torch.gdshaderinc, from another place.
vec3 falling(vec3 to) {
	float along = dot(to,aim.xyz);
	vec3 side = normalize(cross(aim.xyz,vec3(0.,1.,.0001)));
	vec3 over = cross(side,aim.xyz);
	vec2 off = vec2(dot(to,side),dot(to,over))/max(along,.001);
	float r = length(off), q = r/(TORCH_SPREAD*TORCH_WIDE);
	float beam = textureLod(torch_beam,.5+.5*off*sqrt(min(q,1.))/max(r,1e-5),0.).r;
	return TORCH_COLOUR*(glass.w*(beam*beam+TORCH_SKIRT*smoothstep(1.,.55,q)));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(air-eye);
	// The wall that the patch lies on ends it.
	float down = dot(look,torch_face.xyz);
	float end = down<-.02 ? dot(torch_patch.xyz-eye,torch_face.xyz)/down : aim.w;
	end = clamp(end,0.,min(aim.w*1.2,5.));
	vec3 from = eye-lens;
	float foot = -dot(from,look);
	float off = max(.012,length(from+look*foot));
	float a = atan((.10-foot)/off), b = atan((end-foot)/off);
	vec3 sum = vec3(0.);
	for (int i=0; i<20; i++) {
		float t = foot+off*tan(mix(a,b,(float(i)+.5)/20.));
		vec3 to = eye+look*t-lens;
		float ahead = dot(to,aim.xyz);
		if (ahead<=0. || b<=a) continue;
		float d = max(.004,length(to));
		// The lens is a disc: close to it the beam is as wide as that.
		float across = length(to-aim.xyz*ahead);
		float inside = 1.-smoothstep(.022+.30*ahead,.030+.62*ahead,across);
		sum += falling(aim.xyz*(ahead+.06)+(to-aim.xyz*ahead)*(ahead+.06)/(ahead+.10))*inside*exp(-d*.25)*smoothstep(0.,.05,ahead)*d*d/(d*d+.0016);
	}
	vec3 glow = sum*(max(b-a,0.)/(20.*off))*gain*.0020;
	glow = glow/(1.+.6*glow);
	// It is added to a picture that is already as the screen shows it. Behind the beam it
	// is about this dark.
	vec3 behind = vec3(.012,.010,.008);
	ALBEDO = radiance(shown(behind+glow)-shown(behind));
	ALPHA = 1.;
}
