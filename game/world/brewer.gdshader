shader_type spatial;
render_mode cull_disabled;
#include "res://world/room_light.gdshaderinc"
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;

// Single-pot brewer that has never been taken apart to be cleaned. COLOR.a is
// how much of the room a point can see past the rest of the machine.
void fragment() {
	vec3 wear = texture(patina,UV2*3.54).rgb;
	vec3 far = texture(patina,UV2.yx*.83+.41).rgb;
	vec3 g = normalize(room_normal);
	vec3 ink = room_linear(clamp(COLOR.rgb,0.,1.));
	int finish = int(floor(UV.x));
	float gloss = UV.y;
	float metal = 0.;
	float cavity = mix(.14,1.,clamp(COLOR.a,0.,1.));
	float lying = smoothstep(.6,.95,g.y)*.7;
	// Steam and coffee have dried on everything near the basket, in runs.
	float drip = smoothstep(.50,.80,.62*far.y+.5*texture(patina,vec2(UV2.x*5.1,UV2.y*.35)).y);
	if (finish==3) {
		// Spilled coffee stays glossy on whatever faces up.
		gloss = .14+.10*(1.-smoothstep(.88,.98,g.y));
		ink *= vec3(1.,.80,.62)*(.60+.45*smoothstep(.886,.984,g.y));
		lying = 0.;
	} else if (finish==2) {
		ink *= .68+.45*wear.y;
		ink = mix(ink,ink*vec3(.62,.46,.28),.6*drip);
		lying *= .3;
	} else {
		metal = finish==1 ? .66 : 0.;
		ink *= .62+.62*wear.y+.4*(wear.x-.45);
		float held = smoothstep(.52,.78,wear.y+.45*(far.y-.45)+.3*wear.b);
		ink = mix(ink,ink*1.35+vec3(.020,.019,.016),(finish==1 ? .25 : .55)*held);
		ink = mix(ink,vec3(.052,.026,.011),.42*drip);
		gloss = clamp(gloss+.30*(wear.y-.46)+.16*held-.10*drip,.16,.96);
		metal *= 1.-.6*drip;
	}
	lying = clamp(lying*(.4+.9*far.y),0.,.75);
	ink = mix(ink,vec3(.098,.090,.074),lying);
	gloss = mix(gloss,.94,lying);
	ROOM_SURFACE(clamp(ink,vec3(0.),vec3(1.)),clamp(gloss,.11,.96),metal*(1.-lying),cavity,vec3(0.))
}
