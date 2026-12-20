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
		// The hanging canvas carries two baked channels. One measures
		// ambient visibility in each fold, the other visibility of the
		// wire cage. The folded coat on the chair uses its own mesh.
		float air=mix(.347,1.,COLOR.r);
		float facing=mix(.543,1.,COLOR.g);
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),2.);
		float gap=clamp((point.z-5.15)*.52,.0,1.);
		if (spare) {
			ALBEDO=mix(ALBEDO*.082,vec3(.071,.127,.086),.796);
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
		vec3 sky=normalize(vec3(.0,1.626,7.898)-point);
		vec3 ray=reflect(-eye,raised);
		float cage=max(.0,dot(ray,light));
		float pane=max(.0,dot(ray,sky));
		float stripe=.43*pow(cage,8.)+.89*pow(cage,36.);
		float seam=.35*pow(pane,8.)+.73*pow(pane,37.);
		// The wax reflects the large cold pane most clearly near the
		// top of the folds, broken by drying streaks beneath the hem.
		float wax=(.36+.64*wet)*(.82+.36*slope);
		float fresh=spare?.429:1.;
		float oil=1.-smoothstep(.115,.32,fabric.b);
		if(!spare) ALBEDO*=mix(vec3(.51,.461,.32),vec3(1.057,1.34,.641),oil);
		ALBEDO*=air*facing*(1.-.164*slope);
		EMISSION=(spare?.089:.065)*ALBEDO;
		if(lit) EMISSION+=vec3(.276,.181,.077)*(wax*stripe+1.16*bead*fresh)*air*facing;
		EMISSION+=vec3(.097,.159,.195)*(.441*edge*wet*gap+bead*fresh+wax*seam)*air;
		ROUGHNESS=mix(fabric.a*.78,.154,max(.173*wet,.762*slope));
		if(spare) ROUGHNESS+=.081;
		SPECULAR=(spare?.336:.552)*air*facing;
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
