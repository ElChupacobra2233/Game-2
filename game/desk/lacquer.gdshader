shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform bool red = true;
uniform bool lead = false;
uniform bool computer = false;
uniform bool brown = false;
uniform bool lamp = true;
uniform bool mains = true;
uniform vec3 pull = vec3(.0);
varying vec3 p;
varying vec3 wt;
varying vec3 world;
varying float edge;

void vertex(){
	p = VERTEX*4.85;
	// During the impossible lift the plug pulls only the free coils.
	// Wear coordinates remain attached to each turn of rubber.
	if (lead && red) {
		float turn = clamp((VERTEX.y-.026)/.05,0.,1.);
		VERTEX += pull*turn*turn*(3.-2.*turn);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wt = pow(abs(NORMAL),vec3(6.));
	wt /= max(.001,dot(wt,vec3(1.)));
	edge = 1.-max(abs(NORMAL.x),max(abs(NORMAL.y),abs(NORMAL.z)));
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

void fragment(){
	vec4 finish = texture(wear,p.xy)*wt.z+texture(wear,p.xz)*wt.y+texture(wear,p.zy)*wt.x;
	float bottom = 1.-smoothstep(.767,.808,world.y);
	float brittle = smoothstep(.057,.212,edge);
	float chips = smoothstep(.598,.704,finish.r+.105*bottom+.086*brittle);
	float lint = smoothstep(.5,.719,finish.r);
	vec3 coat = red?vec3(.582,.022,.015):vec3(.75,.671,.541);
	vec3 dust = red?vec3(.74,.619,.431):vec3(.24,.142,.069);
	float damage = lead?0.:min(1.,.83*chips+.36*lint);
	if (computer) { coat = brown?vec3(.395,.331,.238):vec3(.598,.516,.382); }
	coat *= .68+.39*finish.g;
	ALBEDO = mix(coat,dust,damage)*COLOR.r;
	ROUGHNESS = (computer?.42:.0)+(lead?.214:(red?.109:.192))+.167*finish.b+.273*damage;
	float cradle = (1.-smoothstep(.068,.118,abs(world.x-.316)))*(1.-smoothstep(.32,.379,world.z));
	cradle *= (1.-smoothstep(.858,.87,world.y))*float(!lead);
	ROUGHNESS = clamp(ROUGHNESS+.39*cradle,.08,.98);
	SPECULAR = lead?.6:.49-.456*cradle;
	vec3 normal = relief(NORMAL,VERTEX,(finish.a-.5)*(lead?.000012:.000053));
	NORMAL = normal;
	// Broad, cool window above the desk and the tungsten bulb reflected
	// in worn phenolic resin. Local lighting supplies the sharp highlight.
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normal);
	vec3 light = normalize(vec3(.485,1.1032,-.149)-world);
	float gleam = max(.0,dot(ray,light));
	float glancing = pow(1.-clamp(dot(normal,VIEW),.0,1.),4.);
	float sheen = .069+.61*glancing;
	float az = ray.x/max(.14,-ray.z);
	float bars = smoothstep(.021,.096,abs(fract(az*.77+.5)-.5));
	float pane = smoothstep(.05,.13,ray.y)*(1.-smoothstep(.71,.83,ray.y))*smoothstep(.21,.31,-ray.z);
	vec3 outside = vec3(.195,.332,.467)*(pane*bars*.71+.16);
	float sky = smoothstep(.67,.99,ray.y);
	vec3 ceiling = mains ? vec3(.29,.316,.301)*sky : vec3(.0);
	// The two ceiling tubes leave narrow, broken lines on the curved shell.
	vec2 spot = world.xz + ray.xz*((2.68-world.y)/max(.04,ray.y));
	vec2 tube_dist = abs(spot-vec2(.62,.65));
	vec2 gap = max(vec2(.0), vec2(tube_dist.x-.467,abs(tube_dist.y-.086)-.026));
	float diff = dot(gap,gap);
	float sweep = max(.0,ray.y)*exp(-diff*42.);
	vec3 tube = mains ? vec3(.519,.565,.538)*sweep : vec3(.0);
	vec3 glow = lamp ? vec3(1.,.674,.344)*(pow(gleam,154.)*.65+pow(gleam,38.)*.157):vec3(.0);
	vec3 highlights = glow*(1.-.93*cradle)+(outside+ceiling)*sheen+tube*(1.-.61*cradle);
	// Approximate diffuse return from the cream walls and varnished table.
	vec3 bounce = vec3(.014);
	if (lamp) { bounce += vec3(.135,.098,.071); }
	if (mains) { bounce += vec3(.073,.081,.083); }
	EMISSION = ALBEDO*bounce*(computer?.38:(red ? 1.:.32)) + (computer?.053:1.)*highlights*(1.-.9*damage)*COLOR.r;
}
