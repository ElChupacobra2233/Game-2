shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

uniform sampler2D fibers : filter_linear_mipmap,repeat_enable;
uniform int part = 0;
uniform float looseness = 0.;
uniform float pressure = 0.;
uniform bool knocking = false;
uniform vec3 direction = vec3(0.,0.,1.);
uniform float reach = .39;
uniform vec3 elbow = vec3(0.);
varying vec3 skin;
varying vec3 weights;

vec3 rotate_about(vec3 p, vec3 axis, float sine, float cosine) {
	return p*cosine + cross(axis,p)*sine + axis*dot(axis,p)*(1.-cosine);
}

void vertex() {
	skin = VERTEX;
	vec3 norm = abs(NORMAL);
	weights = pow(norm,vec3(3.));
	weights /= max(.001,dot(weights,vec3(1.)));
	if(part<=1) {
		float wrist = smoothstep(.026,.086,skin.z);
		VERTEX.x += wrist*.031;
		VERTEX.z -= wrist*.009;
		NORMAL = rotate_about(NORMAL,vec3(0.,1.,0.),.36*wrist,sqrt(1.-.1296*wrist*wrist));
		// Outside the cradle, the four fingertips close toward the palm and
		// the thumb pivots forward to rest across the first two digits.
		if (knocking) {
			float thumb = smoothstep(.001,.016,skin.z);
			float fold = 1.-smoothstep(-.023,.013,skin.y);
			float curl = fold*smoothstep(-.036,-.011,skin.z);
			VERTEX += vec3(.007*thumb*fold,curl*(.017-.018*thumb),curl*(.011-.031*thumb));
		}
		// Tighten the distal pads around the grip. The nails follow the same skin.
		float pad = (1.-smoothstep(-.025,.001,skin.y))*pressure;
		float thumb_pad = smoothstep(.003,.017,skin.z);
		VERTEX.y += .00084*pad;
		VERTEX.z += pad*mix(.00154,-.00141,thumb_pad);
		VERTEX.x += pad*.00068*thumb_pad;
	}
	if (part<=1 && looseness>.0) {
		// Open the four curling digits on approach, then oppose with the thumb.
		vec3 pivot = vec3(0.,.024,-.008);
		vec3 p = VERTEX-pivot;
		float free = 1.-smoothstep(.001,.014,VERTEX.z);
		float turn = looseness*1.35*smoothstep(.009,.047,length(p.yz))*free;
		VERTEX = pivot + rotate_about(p,vec3(1.,0.,0.),sin(turn),cos(turn));
		NORMAL = rotate_about(NORMAL,vec3(1.,0.,0.),sin(turn),cos(turn));
		float thumb = smoothstep(.006,.021,skin.z)*(1.-smoothstep(.01,.032,skin.y))*(1.-smoothstep(-.014,.0,skin.x));
		VERTEX += looseness*thumb*vec3(-.019,.019,.016);
	} else if(part>1) {
		// A flexible cuff turns the wrist axis into the forearm axis over 90 mm.
		vec3 z = vec3(0.,0.,1.);
		float t = VERTEX.z;
		float u = clamp((t-.018)/.088,0.,1.);
		float alpha = u*u*(3.-2.*u);
		vec3 tangent = normalize(mix(z,direction,alpha));
		vec3 axis = cross(z,tangent);
		float s = length(axis);
		axis /= max(.00001,s);
		vec3 radial = rotate_about(vec3(VERTEX.xy,0.),axis,s,tangent.z);
		NORMAL = rotate_about(NORMAL,axis,s,tangent.z);
		float along = .088*u*u*u*(1.-.5*u)+max(0.,t-.106)*(reach-.106)/.284;
		float curve = clamp((t-.062)/.328,0.,1.);
		float bend = sin(curve*PI);
		radial *= 1.+.16*bend;
		VERTEX = z*min(.062,t-.088*u*u*u*(1.-.5*u)) + direction*along + radial + elbow*bend;

	}
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	return normalize(max(abs(det),.000000001)*n-gradient);
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (part<=1) {
		vec3 q = skin*42.;
		vec3 tile = texture(fibers,q.xy).rgb*weights.z+
			texture(fibers,q.xz).rgb*weights.y+
			texture(fibers,q.yz).rgb*weights.x;
		float pores = tile.r-.5;
		vec3 detail = (tile.b-.5)*vec3(.058,.045,.033)+vec3(.038*pores);
		NORMAL = relief(NORMAL,VERTEX,(part==0?.000026:.000008)*pores);
		float blanch = (1.-smoothstep(-.021,.003,skin.y))*pressure;
		ALBEDO = base*(part==0?.835:.885)+detail+blanch*vec3(.024,.037,.032);
		float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		EMISSION = ALBEDO*vec3(.106,.078,.061)*(1.+.63*edge);
		SPECULAR = part==0?.174:.28;
		ROUGHNESS = part==0?.655+.14*pores:.47+.051*pores;
	} else {
		vec3 tex = texture(fibers,UV).rgb-.5;
		float weave = part==2 ? tex.b : tex.g;
		NORMAL = relief(NORMAL,VERTEX,weave*(part==2?.00008:.00038));
		ALBEDO = base*(1.+.65*weave+.21*tex.r);
		EMISSION = base*.078;
		ROUGHNESS = .88;
		SPECULAR = .19;
	}
}
