shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D cloth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rain : filter_linear_mipmap, repeat_enable;
uniform bool lining=false;
uniform float pitch = .0;
uniform float listening = .0;
varying vec3 patch;

void vertex(){
	// Flexible spine under the storm flap, with a little slack in the hood.
	patch=VERTEX;
	float weight=smoothstep(.81,1.343,VERTEX.y);
	float bend=pitch*weight;
	vec3 pivot=vec3(0.,.936,-.009);
	float shoulder=smoothstep(1.113,1.41,VERTEX.y);
	mat2 turn=mat2(vec2(cos(bend),sin(bend)),vec2(-sin(bend),cos(bend)));
	VERTEX.yz=pivot.yz+turn*(VERTEX.yz-pivot.yz);
	NORMAL.yz=turn*NORMAL.yz;
	VERTEX.x-=listening*.022*shoulder;
	VERTEX.z-=listening*.036*shoulder;
	VERTEX.y-=listening*.044*shoulder;
}
void fragment(){
	vec2 material_uv=patch.xy+patch.zy*vec2(.42,.27);
	vec3 dirt=texture(cloth,material_uv*3.8).rgb;
	vec3 wet=texture(rain,material_uv*vec2(3.01,2.2)).rgb;
	float rolls=smoothstep(.44,.74,wet.r);
	float beads=smoothstep(.557,.695,wet.g);
	float water=clamp(rolls*.37+beads+.74*wet.b,.0,1.);
	float skin=.72+.51*dirt.g+.22*wet.b;
	vec3 c=COLOR.rgb;
	if(OUTPUT_IS_SRGB) {
		c=mix(1.055*pow(c,vec3(1./2.4))-.055,c*12.92,lessThanEqual(c,vec3(.0031308)));
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 normal=NORMAL;
	normal.xy+=vec2(.18*(wet.r-.48),.088*(wet.g-.48))*water+.084*(dirt.rg-.47);
	float rim=clamp(1.-dot(normalize(normal),VIEW),0.,1.);
	vec3 reflected=reflect(-VIEW,normalize(normal));
	float rib=pow(max(0.,dot(reflected,normalize(vec3(.75,.67,.39)))),12.);
	float spill=pow(max(0.,dot(reflected,normalize(vec3(-.72,.51,.13)))),7.);
	float bounce=.17*pow(rim,4.)+.34*rib+.19*spill;
	float fleck=pow(water,3.);
	// Diffuse ceiling spill catches droplets between the broad reflections.
	float ridge=pow(max(0.,dot(reflected,normalize(vec3(.21,.957,-.14)))),4.);
	float crown=pow(max(0.,dot(reflected,normalize(vec3(-.56,.467,.61)))),8.);
	// The long fluorescent and a small copper edge on the sleeve. Water
	// sits in the grooves while raised stitching catches the desk lamp.
	float high=pow(max(0.,dot(reflected,normalize(vec3(.135,.91,.24)))),4.);
	float glint=(bounce+.23*ridge+.145*crown+.116*high)*(.253+fleck*1.19);
	float scatter=.016+.029*dirt.g+.011*beads+.017*water;
	glint+=scatter+rim*(.019+.056*water);
	ALBEDO=c*skin*.826;
	EMISSION=vec3(.76,.934,1.)*glint;
	ROUGHNESS=clamp(.538-.271*water-.041*rim,.175,.64);
	METALLIC=.08;
	SPECULAR=.22;
	if(lining) {
		EMISSION=vec3(0.);
		ROUGHNESS=.982;
		SPECULAR=.026;
	}
	NORMAL=normalize(normal);
}
