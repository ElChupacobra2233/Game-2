shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://desk/lead_curve.gdshaderinc"
#include "res://desk/resin_light.gdshaderinc"
uniform bool lamp = true;
uniform bool mains = true;
varying vec3 world;
varying float occlusion;

void vertex() {
	float t = UV.x;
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
	float travel = mix(t,smoothstep(.398,.845,t),.281*taut);
	float phase = TAU*turns*travel;
	vec3 radial = u*cos(phase) + z*sin(phase);
	vec3 crook = z*cos(phase) - u*sin(phase);
	float coil = smoothstep(.036,.113,t)*(1.-smoothstep(.82,.90,t));
	float slack = 1.-smoothstep(.34,1.96,length(plug-jack));
	float radius = mix(.004,.0074,slack)*coil*(red?1.:.785);
	float progress = clamp((t-.398)/.447,.0,1.);
	float rate = mix(1.,6.*progress*(1.-progress)/.447,.281*taut);
	vec3 tangent = normalize(forward+.005*rate*TAU*turns*crook*radius+axis*.00001);
	vec3 around = normalize(cross(tangent,radial));
	NORMAL = radial*cos(UV.y)+around*sin(UV.y);
	VERTEX = center+radius*radial+NORMAL*(red?.00346:.00272);
	world = VERTEX;
	// Darken the valleys between adjacent turns, relaxing the contact as
	// the operator stretches the lead.
	float outside = .5+.5*dot(NORMAL,radial);
	occlusion = 1.-(.54-.34*taut)*coil*(1.-outside);
	occlusion *= .74+.26*smoothstep(.761,.779,world.y);
}

void fragment() {
	vec3 coat = red?vec3(.491,.088,.062):vec3(.672,.531,.37);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 highlights = reflected_station(world,ray,dot(VIEW,NORMAL),.742,lamp,mains);
	ALBEDO = coat*occlusion;
	EMISSION = ALBEDO*station_bounce(lamp,mains)*(red?1.07:.625)+highlights*occlusion*.744;
	SPECULAR = .568;
	ROUGHNESS = .249;
}
