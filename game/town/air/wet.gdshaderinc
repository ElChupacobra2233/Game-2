// What a night of rain does to a finish: it stands on level faces, comes down
// upright ones in strings, and whatever is rough drinks it and goes dark.
// weather is storm/weather.png.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

struct AirWet {
	vec3 paint;
	float rough;
	vec2 slope;		// Added to the relief.
	float film;		// Share of the relief that the water fills.
	float runs;
};

// still is a point that moves with the thing, flat_ its face, wet how much of the
// rain reaches it, thirst how much it drinks: 0 enamel, 1 old wood.
AirWet air_rained(vec3 paint, float rough, vec3 still, vec3 flat_, float wet, float thirst) {
	vec2 q = vec2(still.x+still.z*.77,still.y+still.x*.21);
	vec3 broad = texture(weather,q*.61).rgb;
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.55,.95,flat_.y);
	float beside = (still.x*.83+still.z*1.09)*1.9;
	float run = texture(weather,vec2(beside,still.y*.13)).g*.7+texture(weather,vec2(beside*3.1,still.y*.21+.4)).r*.3;
	float bead = texture(weather,vec2(beside*2.7,still.y*.42+TIME*.11)).r;
	float strings = smoothstep(.50,.72,run)*upright;
	AirWet w;
	float film = clamp(.45+.45*strings+.55*level,0.,1.)*wet;
	w.paint = paint*mix(1.,.58,film*thirst);
	w.rough = mix(rough,mix(.13,.34,thirst),film*.85);
	w.rough = mix(w.rough,.07,wet*max(level*.75,strings*smoothstep(.45,.62,bead)*.8*(1.-.7*thirst)));
	w.slope = vec2(broad.g-.5,(bead-.5)*.6)*(.16*strings*wet);
	w.film = level*wet;
	w.runs = strings*wet;
	return w;
}
