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
	vec2 h = reflect(-VIEW,NORMAL).xy;
	float r = length(spot);
	vec3 ink = vec3(.013,.026,.034);
	ink += highlight(h,vec2(-.42,.3),vec2(.14,.28))*vec3(.074,.111,.122);
	ink += highlight(h,vec2(-.44,.38),vec2(.053,.13))*vec3(.26,.34,.41);
	if (sconce) {
		ink += highlight(h,vec2(.32,.4),vec2(.071,.19))*vec3(.87,.61,.33);
		ink += highlight(h,vec2(.24,.27),vec2(.17,.28))*vec3(.13,.085,.03);
	}
	ink += highlight(h,vec2(.43,-.25),vec2(.086))*vec3(.63,.27,.03)*(.24+response);
	ink += vec3(.051,.074,.076)*pow(max(r,0.),2.);
	ink *= 1.-.8*smoothstep(.85,1.,r);
	ALBEDO = ink;
}
