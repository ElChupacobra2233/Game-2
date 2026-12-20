shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 p;
void vertex() {
	p = vec3(VERTEX.x,VERTEX.y,-VERTEX.z);
}
float shade(vec2 center, vec2 scale) {
	vec2 q = (vec2(abs(p.x),p.y)-center)/scale;
	return exp(-dot(q,q));
}
void fragment() {
	vec2 flat_uv = vec2(p.x+p.z*.61,p.y+p.z*.32);
	vec3 fibers = texture(grain,flat_uv*3.8).rgb;
	// Each triangle has one finish. The integral part identifies the cloth
	// or skin, the fractional part stores the metallic response.
	int fabric = int(floor(UV.x));
	float roughness = UV.y;
	vec3 color = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		color = mix(pow((color+.055)/1.055,vec3(2.4)),color/12.92,lessThanEqual(color,vec3(.04045)));
	}
	float gloss = .22;
	METALLIC = 0.;
	float surface = roughness;
	if(fabric==1) {
		float r = atan(p.x,p.z+.013);
		float hair = texture(grain,vec2(r*.41+p.y*.87+.028*fibers.g,p.y*1.86)).r;
		color *= .36 + 1.12*hair + .11*fibers.r;
		surface = .73+.2*hair;
		gloss = .078;
	} else if(fabric==2 || fabric==3) {
		float pores = texture(grain,flat_uv*8.9).g;
		float mottling = texture(grain,flat_uv*1.74).g;
		color *= vec3(.90,.95,.99)*(.64+.23*pores+.30*mottling+.17*fibers.g);
		color = mix(color,vec3(.174,.153,.127),.16);
		if(fabric==2) {
			float front = smoothstep(.016,.055,p.z);
			float bone = shade(vec2(.03,.134),vec2(.029,.021));
			float socket = shade(vec2(.031,.129),vec2(.022,.014));
			float fold = shade(vec2(.047,.078),vec2(.014,.023));
			float lip = shade(vec2(.005,.063),vec2(.028,.01));
			float hollow = shade(vec2(.034,.093),vec2(.022,.044));
			float brow = shade(vec2(.034,.153),vec2(.033,.007));
			float hairline = smoothstep(.15,.213,p.y);
			float under = 1.-smoothstep(.024,.084,p.y);
			float trench = shade(vec2(.022+.003*sin(p.y*77.),.094),vec2(.004,.027));
			color *= 1.-front*clamp(.71*bone+.55*socket+.19*fold+.19*lip+.31*hollow+.26*brow+.23*trench,.0,.985);
			color *= 1.-.71*hairline-.48*under;
			color *= mix(vec3(1.),vec3(.67,.69,.78),bone*front);
		} else {
			float yoke = smoothstep(.53,.59,p.y);
			float tendon = shade(vec2(.021+.27*(p.y-.563),.599),vec2(.005,.053));
			color *= 1.-.53*yoke-.137*tendon;
		}
		surface = .83 + .08*pores;
		gloss = .092;
	} else if(fabric==4) {
		float grain_y = texture(grain,flat_uv*10.6).r;
		color *= .63+.47*grain_y+.23*fibers.r;
		surface = max(.57,roughness-.15*fibers.r+.08*grain_y);
		gloss = .24;
	} else if(fabric==5) {
		float crease = texture(grain,p.xy*vec2(21.,2.4)).g;
		color = mix(color,vec3(.166,.149,.112),.21)*(.49+.29*fibers.g+.39*crease);
		surface = .79+.11*crease;
		gloss = .121;
	} else if(fabric==6) {
		METALLIC = clamp((fract(UV.x)-.125)*2.,0.,1.);
		gloss = .50;
	} else {
		float wear = texture(grain,flat_uv*1.3).g;
		color *= (.46 + .47*wear+.54*fibers.b);
		surface = min(1.,roughness+.043*fibers.g);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = max(color,vec3(.0001));
	ROUGHNESS = surface;
	SPECULAR = gloss;
}
