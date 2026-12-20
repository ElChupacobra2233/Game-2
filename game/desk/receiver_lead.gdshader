shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D path_table : filter_linear, repeat_disable;
uniform vec3 plug;
uniform vec3 jack;
uniform vec3 rim;
uniform vec3 return_pin;
uniform vec3 outlet;
uniform vec3 left;
uniform mat3 align;
uniform float turns;
uniform float lift;
uniform bool red = true;
uniform vec3 tint : source_color;

vec3 line_at(float t) {
	float u = (clamp(t,0.,1.)*1023.+.5)/1024.;
	float v = red ? .5/6. : 3.5/6.;
	vec3 whole = textureLod(path_table,vec2(u,v),0.).rgb;
	vec3 fine = textureLod(path_table,vec2(u,v+1./6.),0.).rgb;
	vec3 local = ((whole*256.+fine)/257.-.5)*.5;
	vec3 start = vec3(-.094,.021,red?.066:.046);
	return jack+align*(local-start);
}

vec3 pull(float t, vec3 baseline) {
	// Pull slack from the earpiece end first. Preserve the wound loop
	// on the wood until the tension reaches that part of the spring.
	vec3 delta = plug-return_pin;
	float tension = smoothstep(.11,1.04,length(delta));
	float delay = mix(.45,.11,tension);
	float q = smoothstep(delay,1.,t);
	float open = smoothstep(.0,.42,lift);
	vec3 p = baseline+delta*q;
	p.y -= (.168+.11*tension)*sin(PI*q)*open;
	p.z += (.081+.075*tension)*sin(PI*q)*open;
	// Lead out of the strain relief in the correct direction. At the right
	// ear the cord must come over the cap, then descend beside the shoulder.
	float f = clamp((1.-t)/.32,0.,1.);
	vec3 collar = outlet*(.078*f);
	if (red) { collar += left*.064*f*f-vec3(0.,.173,0.)*f*f*f; }
	p = mix(p,plug+collar,smoothstep(.60,.774,t)*smoothstep(.19,.81,lift));
	float support = (1.-smoothstep(.525,.577,abs(p.z)))*(1.-smoothstep(1.33,1.375,abs(p.x)));
	float rest = red ? .77145 : .76931;
	// The final path to the socket is allowed to leave the desk.
	p.y += max(0.,rest-p.y)*support*(1.-smoothstep(.88,1.,t));
	float casing = 1.-smoothstep(.103,.174,abs(p.x-(red?.314:-.697)));
	float below = 1.-smoothstep(.847,.939,p.y);
	p.z += max(0.,(red?.493:.065)-p.z)*casing*below*smoothstep(.18,.46,t)*(1.-smoothstep(.72,1.,t))*open;
	if (p.x>-.23 && p.y<1.07 && p.z<.46) {
		vec2 d = p.xz-rim.xz;
		float front = smoothstep(-.369,-.158,d.y)*(1.-smoothstep(.082,.284,abs(d.x)));
		float low = 1.-smoothstep(.02,.16,d.y);
		p.z += max(0.,.121-d.y)*front*low*(1.-smoothstep(.84,1.,t));
		float lip = 1.-smoothstep(.081,.124,length(p.xz-rim.xz));
		p.y += max(0.,rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,t));
	}
	return p;
}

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
	float radius = mix(.004,.0074,slack)*coil*(red?1.:.764);
	float progress = clamp((t-.398)/.447,.0,1.);
	float rate = mix(1.,6.*progress*(1.-progress)/.447,.281*taut);
	vec3 tangent = normalize(forward+.005*rate*TAU*turns*crook*radius+axis*.00001);
	vec3 around = normalize(cross(tangent,radial));
	NORMAL = radial*cos(UV.y)+around*sin(UV.y);
	VERTEX = center+radius*radial+NORMAL*(red?.00346:.00265);
}

void fragment() {
	ALBEDO = tint;
	EMISSION = tint*.059;
	SPECULAR = .59;
	ROUGHNESS = .262;
}
