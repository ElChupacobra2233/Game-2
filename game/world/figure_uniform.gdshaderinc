// The county's uniform as the relief and the operator wear it. Both hang on
// one drape and share figure_wool.png (tools/storm/figure/uniform.py): slope to
// the right and up, cavity, and what is twill instead of knit.
uniform sampler2D wool : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

const float WORN_STEEP = 1.25;

struct Worn {
	vec2 slope;
	vec3 colour;
	float rough;
	float cavity;
	vec3 fuzz;
};

Worn worn(vec2 at, vec3 colour, float rough, vec3 broad) {
	vec4 cut = texture(wool,at);
	Worn w;
	w.slope = (cut.xy*2.-1.)*WORN_STEEP;
	w.cavity = mix(.22,1.,cut.z);
	vec3 nap = texture(grain,at*17.).rgb;
	float knit = 1.-cut.w;
	// Wool has pilled where sleeves rub and gone pale along the ribs.
	colour *= .80+.42*nap.g-.10*broad.g;
	colour = mix(colour,colour*.72+vec3(.0010,.0016,.0020),cut.w);
	w.colour = colour;
	w.rough = mix(.72,rough,knit)+.08*(nap.r-.49);
	w.fuzz = (colour*1.9+vec3(.012,.013,.013))*mix(.35,1.,knit);
	return w;
}
