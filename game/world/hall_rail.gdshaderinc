// What wet rubber and bare bronze on the coat rail mirror: the glass in the
// door, the caged lantern across the hall and the lamp on the dispatch desk,
// which stands a long way behind whoever looks at the coats. The desk and the
// wall around the lamp are lit as well.
// The shade of that lamp is round, and a wet skin is sharp enough to tell. This
// is hall_sheet with an oval in place of the pane: its corners never glint.
vec3 rail_lamp(vec3 p, vec3 n, vec3 v, vec3 r, float alpha, vec3 f0, vec3 centre, vec2 extent) {
	float t = (centre.z-p.z)/max(r.z,.06);
	vec2 near = (p.xy+r.xy*t-centre.xy)/extent;
	near *= extent*(1.-exp(-1.2*length(near)))/max(length(near),1e-4);
	vec3 l = vec3(near+centre.xy,centre.z)-p;
	float d = max(length(l),.05);
	l /= d;
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float lean = (1.-nh*nh)/(nh*nh*alpha*alpha);
	float share = hall_fill(2.*extent.x/d,3.54*alpha)*hall_fill(2.*extent.y/d,3.54*alpha*clamp(dot(n,v),.04,1.));
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel*share/((1.+lean)*(1.+lean))*smoothstep(0.,.05,dot(n,l))*smoothstep(-.02,.06,l.z);
}

vec3 rail_shine(vec3 p, vec3 n, vec3 v, float rough, vec3 f0, HallLight h, float desk) {
	const vec3 turn = vec3(1.,1.,-1.);
	vec3 r = reflect(-v,n);
	float alpha = max(rough*rough,.0025);
	// The light around the lamp fades outwards. A sheet of even brightness would
	// show its four corners in every fold.
	vec2 off = (p.xy+r.xy*(p.z-HALL_DESK.z)/max(-r.z,.06)-HALL_DESK.xy)/vec2(.95,.55);
	float pool = mix(2.4*exp(-2.5*dot(off,off)),1.,smoothstep(.01,.15,alpha));
	vec3 lamp = rail_lamp(p*turn,n*turn,v*turn,r*turn,alpha,f0,HALL_DESK*turn,vec2(.17,.11))
			+.030*pool*hall_sheet(p*turn,n*turn,v*turn,r*turn,alpha+.012,f0,HALL_DESK*turn,vec2(.95,.55));
	return hall_shine(p,n,v,r,rough,f0,h,1.,0.)+lamp*hall_office*hall_power.z*hall_stood(p)*27.*desk;
}
