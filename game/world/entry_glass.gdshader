shader_type spatial;
render_mode unshaded;

uniform bool sconce = true;
uniform float response = 0.;
varying vec2 spot;

void vertex() {
	spot = VERTEX.xy*2.;
}

float highlight(vec2 at, vec2 center, vec2 size) {
	vec2 v = (at-center)/size;
	return exp(-dot(v,v));
}

void fragment() {
	vec3 reflection = normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
	vec3 point = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 h = reflect(-VIEW,NORMAL).xy;
	float r = length(spot);
	vec3 ink = vec3(.013,.026,.034);
	ink += highlight(h,vec2(-.42,.3),vec2(.14,.28))*vec3(.074,.111,.122);
	ink += highlight(h,vec2(-.44,.38),vec2(.053,.13))*vec3(.26,.34,.41);
	if (sconce) {
		vec3 lamp = normalize(vec3(.632,1.863,7.075)-point);
		float lobe = max(dot(reflection,lamp),.0);
		ink += (.227*pow(lobe,17.)+.945*pow(lobe,143.))*vec3(.918,.46,.188);
	}
	// A glint only flashes when the impact lamp on the same jamb lights.
	vec3 pilot = normalize(vec3(-.2,1.475,7.86)-point);
	ink += vec3(.668,.238,.052)*pow(max(.0,dot(reflection,pilot)),97.)*(.11+response);
	ink += vec3(.051,.074,.076)*pow(max(r,0.),2.);
	ink *= 1.-.8*smoothstep(.85,1.,r);
	ALBEDO = ink;
}
