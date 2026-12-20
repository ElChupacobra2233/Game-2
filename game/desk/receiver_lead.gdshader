shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://desk/lead_curve.gdshaderinc"
#include "res://desk/resin_light.gdshaderinc"
uniform bool lamp = true;
uniform bool mains = true;
varying vec3 world;
varying float occlusion;

// Inverse arc length at equal intervals. Both travel and its derivative
// are continuous, so the highlight follows a coil across interval edges.
uniform vec2 winding[97];
vec2 unroll(float turn) {
	float q = turn*96.;
	int i = min(95,int(q));
	float f = q-float(i);
	vec2 a = winding[i];
	vec2 b = winding[i+1];
	float dx = b.x-a.x;
	float cubic = a.y+b.y-2.*dx;
	float quad = dx-a.y-cubic;
	float t = a.x+f*(a.y+f*(quad+f*cubic));
	float speed = (a.y+f*(2.*quad+3.*f*cubic))*96.;
	return vec2(t,max(.001,speed));
}

void vertex() {
	vec2 sample_at = unroll(UV.x);
	float t = sample_at.x;
	float v = red ? 2.5/6. : 5.5/6.;
	vec3 upright = align*(textureLod(path_table,vec2((t*1023.+.5)/1024.,v),0.).rgb*2.-1.);
	vec3 a = line_at(t-.0025);
	vec3 b = line_at(t+.0025);
	vec3 center = pull(t,line_at(t));
	vec3 old_axis = normalize(b-a);
	vec3 forward = pull(t+.0025,b)-pull(t-.0025,a);
	vec3 axis = length(forward)>.00001 ? normalize(forward) : old_axis;
	// Transport the original rubber cross section onto the bent guide.
	vec3 spin = cross(old_axis,axis);
	float cosine = dot(old_axis,axis);
	vec3 across = upright+cross(spin,upright)+cross(spin,cross(spin,upright))/max(.0001,1.+cosine);
	vec3 u = normalize(across-axis*dot(across,axis));
	vec3 z = cross(axis,u);
	// A suspended length takes some turns off the tightly bunched loops
	// at both ends. Preserve the pitch and the two fixed endpoints at rest.
	float taut = smoothstep(.05,.39,length(plug-return_pin))*smoothstep(.0,.65,lift);
	float phase = TAU*turns*UV.x;
	vec3 radial = u*cos(phase) + z*sin(phase);
	vec3 crook = z*cos(phase) - u*sin(phase);
	float coil = smoothstep(.036,.113,t)*(1.-smoothstep(.82,.90,t));
	float slack = 1.-smoothstep(.34,1.96,length(plug-jack));
	float radius = mix(.004,red?.00848:.0074,slack)*coil*(red?1.:.785);
	float rate = 1./sample_at.y;
	vec3 tangent = normalize(forward+.005*rate*TAU*turns*crook*radius+axis*.00001);
	vec3 around = normalize(cross(tangent,radial));
	NORMAL = radial*cos(UV.y)+around*sin(UV.y);
	VERTEX = center+radius*radial+NORMAL*(red?.00384:.00272);
	world = VERTEX;
	// Darken the valleys between adjacent turns, relaxing the contact as
	// the operator stretches the lead.
	float outside = .5+.5*dot(NORMAL,radial);
	occlusion = 1.-(.54-.34*taut)*coil*(1.-outside);
	occlusion *= .74+.26*smoothstep(.761,.779,world.y);
}

void fragment() {
	vec3 coat = red?vec3(.473,.104,.083):vec3(.672,.531,.37);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 highlights = reflected_station(world,ray,dot(VIEW,NORMAL),.742,lamp,mains);
	ALBEDO = coat*occlusion;
	EMISSION = ALBEDO*station_bounce(lamp,mains)*(red?1.24:.663)+highlights*occlusion*.744;
	SPECULAR = .568;
	ROUGHNESS = .249;
}
