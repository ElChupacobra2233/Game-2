shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 plug = vec3(.25,1.21,1.13);
uniform vec3 rim = vec3(1.15,.876,.214);
uniform vec3 jack = vec3(.63,.79,.29);
const float outward = -1.;
uniform bool red = true;
uniform vec3 tint : source_color;

vec3 centerline(float t, vec3 wind_u, vec3 wind_v, float slack) {
	// Guide the first coils out past the base before they head to the handset.
	vec3 corner = jack + vec3(outward*.068,-.016,.142);
	float u = clamp((t-.23)/.77,0.,1.);
	vec3 p = mix(jack, corner, clamp(t/.23,0.,1.));
	p += (plug - corner) * u;
	p.x += outward * .020 * sin(PI*clamp(t/.26,0.,1.));
	p.z += .081 * sin(PI*clamp(u*1.54,0.,1.));
	p.y -= (.16 + .127*slack) * sin(PI*u);
	// A close pickup can carry the earpiece back across the keypad. Keep the
	// lower loop on the near side of the case until it clears the cradle.
	float case_edge = 1.-smoothstep(.125,.179,abs(p.x-(red?.314:-.697)));
	float below_hook = 1.-smoothstep(.884,.978,p.y);
	p.z += max(0.,(red?.501:.074)-p.z)*case_edge*below_hook*smoothstep(.18,.31,t)*(1.-smoothstep(.86,1.,t));
	float support = (1. - smoothstep(.535,.57,abs(p.z))) * (1. - smoothstep(1.335,1.38,abs(p.x)));
	p.y += max(0., .775 - p.y)*support;
	// As the receiver goes around the right edge, the loose lead folds
	// in front of the cup and rises over the rim on the return stroke.
	if (p.x>-.23 && p.y<1.07 && p.z<.46) {
		vec2 d = p.xz-rim.xz;
		float front = smoothstep(-.369,-.158,d.y)*(1.-smoothstep(.082,.284,abs(d.x)));
		float low = 1.-smoothstep(.02,.16,p.y-rim.y);
		p.z += max(0.,.121-d.y)*front*low*(1.-smoothstep(.84,1.,u));
		float lip = 1.-smoothstep(.081,.124,length(p.xz-rim.xz));
		p.y += max(0.,rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,u));
	}
	// A stretched spring loses coil radius as its pitch increases.
	float theta = TAU*(red?48.:36.)*t;
	float radius = (.003 + .005*slack) * smoothstep(0.,.067,t) * (1.-smoothstep(.906,1.,t));
	return p + radius * (wind_u*cos(theta) + wind_v*sin(theta));
}

void vertex() {
	vec3 delta = plug-jack;
	float slack = 1.-smoothstep(.38,1.93,length(delta));
	vec3 direction = normalize(delta+vec3(.00001,0.,0.));
	vec3 u = abs(direction.y) > .999 ? vec3(1.,0.,0.) : normalize(vec3(direction.z,0.,-direction.x));
	vec3 v = normalize(cross(direction,u));
	float t = UV.x;
	vec3 p = centerline(t,u,v,slack);
	vec3 tangent = normalize(centerline(t+.0009,u,v,slack)-centerline(t-.0009,u,v,slack));
	vec3 radial = u*cos(TAU*(red?48.:36.)*t) + v*sin(TAU*(red?48.:36.)*t);
	vec3 around = normalize(cross(tangent,radial));
	vec3 normal = cross(around,tangent);
	NORMAL = normal*cos(UV.y) + around*sin(UV.y);
	VERTEX = p + NORMAL*.00328;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = .34;
}
