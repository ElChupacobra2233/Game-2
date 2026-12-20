shader_type sky;
// The only sources in this overcast room are the blue valley, the strips of
// polished ceiling and the oak. Used as indirect specular light, never a backdrop.
float pane(vec2 pos,vec2 half_size,float feather) {
	vec2 edges=1.-smoothstep(half_size,half_size+feather,abs(pos));
	return edges.x*edges.y;
}
void sky() {
	vec3 v=EYEDIR;
	vec2 wall = v.xy/max(.04,-v.z);
	vec2 lid = v.xz/max(.04,v.y);
	vec2 west = v.zy/max(.04,-v.x);
	vec3 color = mix(vec3(.034,.021,.011),vec3(.105,.118,.11),smoothstep(-.4,1.,v.y));
	float north = pane(wall-vec2(-.26,.48),vec2(.925,.484),.034);
	north*=.19+.81*smoothstep(.018,.042,min(abs(wall.x+.57),abs(wall.x-.013)));
	north+=.41*pane(west-vec2(.35,.26),vec2(.27,.217),.035);
	color+=north*mix(vec3(.205,.33,.49),vec3(.45,.639,.88),smoothstep(.14,.94,v.y));
	float strips=pane(lid-vec2(-.05,.641),vec2(.285,.11),.019);
	strips+=.4*pane(lid-vec2(.82,.54),vec2(.22,.065),.036);
	color+=vec3(.54,.57,.64)*strips;
	// The valley lights the polished ceiling and the oak, even when the
	// utility feed is out. Local fixtures supply their own bright returns.
	COLOR=color*vec3(.65,.478,.391);
}
