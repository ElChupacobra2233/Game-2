// Reflection of the actual lantern and the north window on polished curves.
// A wide lobe survives at a distance, replacing the aliased pin light.
// Callers separately account for dirt, protected inner walls and cured varnish.
vec3 reflected_station(vec3 world, vec3 ray, float cosine, float gloss,
                       bool task_on, bool ceiling_on) {
	vec3 bulb = vec3(.485,1.1032,-.149);
	vec3 light = normalize(bulb-world);
	float gleam = max(.0,dot(ray,light));
	float grazing = pow(1.-clamp(cosine,.0,1.),4.);
	float sheen = .063+.572*grazing;
	float az = ray.x/max(.14,-ray.z);
	float bars = smoothstep(.021,.096,abs(fract(az*.77+.5)-.5));
	float pane = smoothstep(.05,.13,ray.y)*(1.-smoothstep(.71,.83,ray.y))*smoothstep(.21,.31,-ray.z);
	vec3 room = vec3(.139,.259,.357)*(pane*bars*.64+.138);
	vec3 ceiling = vec3(.0);
	if (ceiling_on) {
		room += vec3(.254,.276,.258)*smoothstep(.68,.99,ray.y);
		// Two longitudinal fluorescent tubes, recessed above the desk.
		vec2 spot = world.xz + ray.xz*((2.68-world.y)/max(.04,ray.y));
		vec2 d = abs(spot-vec2(.62,.65));
		vec2 gap = max(vec2(.0),vec2(d.x-.464,abs(d.y-.086)-.024));
		float sweep = max(.0,ray.y)*exp(-dot(gap,gap)*mix(29.,122.,gloss));
		ceiling = vec3(.394,.462,.526)*sweep;
	}
	vec3 bulb_light = vec3(.0);
	if (task_on) {
		float diffuser = pow(gleam,mix(34.,163.,gloss));
		float hotspot = pow(gleam,mix(94.,442.,gloss));
		bulb_light = vec3(1.,.663,.356)*(.86*hotspot+.237*diffuser);
	}
	return room*sheen+(ceiling+bulb_light)*(.15+.85*gloss);
}

vec3 station_bounce(bool task_on,bool ceiling_on) {
	vec3 glow = vec3(.012,.014,.017);
	if (task_on) { glow += vec3(.134,.099,.061); }
	if (ceiling_on) { glow += vec3(.077,.088,.091); }
	return glow;
}
