shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform sampler2D stencil : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool returned = false;
uniform bool folded = false;
uniform bool spare = false;
uniform bool lit = true;
uniform sampler2D droplets : repeat_enable, filter_linear_mipmap;
varying vec3 point;
void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec4 fabric = texture(cloth,UV);
	if (returned) {
		vec2 uv = (UV*vec2(1024.,1536.)-vec2(38.,322.))/vec2(592.,69.);
		vec2 edge = abs(uv-.5);
		float blend = 1.-smoothstep(.388,.488,max(edge.x,edge.y));
		fabric.rgb = mix(fabric.rgb,texture(stencil,uv).rgb,blend);
	}
	ALBEDO = fabric.rgb;
	ROUGHNESS = fabric.a;
	SPECULAR = .48;
	METALLIC = .068;
	if (!folded) {
		vec3 eye=normalize(CAMERA_POSITION_WORLD-point);
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),2.);
		float gap=clamp((point.z-5.15)*.52,.0,1.);
		if (spare) {
			ALBEDO=mix(ALBEDO*.054,vec3(.044,.102,.083),.771);
		}
		vec3 light=normalize(vec3(.632,1.863,7.075)-point);
		vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		// Rain collects in the upper folds and along the splayed cuffs.
		// Project horizontally across panels to keep seam lines continuous.
		vec2 st=vec2(point.z*.981-point.x*.235,-point.y);
		vec4 drop=texture(droplets,st*vec2(.571,.666)+vec2(.0,.428),-.38);
		float wet=1.-smoothstep(.229,.715,fabric.a);
		float slope=smoothstep(.023,.35,drop.b);
		float bead=.33*drop.b+.93*drop.a;
		vec3 raised=normalize(n+vec3(.0,-drop.g+.5,drop.r-.5)*.75*slope);
		float stripe=pow(max(.0,dot(raised,normalize(eye+light))),41.);
		float oil=1.-smoothstep(.115,.32,fabric.b);
		if(!spare) ALBEDO*=mix(vec3(1.),vec3(.837,1.166,.778),oil);
		ALBEDO*=1.-.197*slope;
		EMISSION=.106*ALBEDO;
		if(lit) EMISSION+=vec3(.117,.068,.026)*(wet*stripe+1.58*bead);
		EMISSION+=vec3(.071,.125,.165)*(.774*edge*wet*gap+bead*1.51);
		ROUGHNESS=mix(fabric.a,.16,max(.15*wet,.63*slope));
		if(spare) ROUGHNESS+=.076;
		SPECULAR=spare?.477:.59;
		NORMAL=normalize(mat3(VIEW_MATRIX)*raised);
	}
	if (folded) {
		ALBEDO *= vec3(.73,.72,.65);
		ROUGHNESS = min(.96,ROUGHNESS+.115);
		SPECULAR = .31;
	}
	if (!FRONT_FACING) {
		ALBEDO *= .46;
		NORMAL = -NORMAL;
	}
}
