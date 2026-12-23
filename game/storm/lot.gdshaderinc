// What stands or floats in the lot wears one pair of sheets (tools/storm/lot.py):
//	sheet	colour and roughness, dry
//	relief	slope to the right and up, cavity, reflective film
// The rain, the silt and the light are added here.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 lot_right;
varying vec3 lot_up;
varying vec3 lot_still;		// The point before anything has moved it.
varying float lot_image;	// More than 1 for what only the water shows.

#define LOT_VERTEX NIGHT_VERTEX \
	{ \
		float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.; \
		lot_right = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.); \
		lot_up = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.); \
		/* The ripples scatter most of a thing's image. Near the windows it is */ \
		/* painted stronger, or nobody would find it in the black water. */ \
		lot_image = 1.+(.6-.6*over)*(1.-smoothstep(9.,24.,distance(night_point,night_eye))); \
	}

// Light from a wet thing. Tone is a tint and how much of the sky it can see.
// Mud is how much silt the flood has left on it, 1 where it has stood all night,
// and next to nothing for what drinks no water at all.
vec3 lot_seen(vec2 uv, vec3 p, vec3 eye, vec3 flat_, vec4 tone, float metal, float mud, float now) {
	vec4 coat = texture(sheet,uv);
	vec4 form = texture(relief,uv);
	vec3 v = normalize(eye-p);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(tone.rgb,0.,1.));
	float rough = coat.a;
	float film = form.a;
	float open = tone.a*mix(.35,1.,form.b);
	vec2 q = vec2(lot_still.x+lot_still.z*.77,lot_still.y+lot_still.x*.21);
	vec3 broad = texture(weather,q*.61).rgb;
	// Water comes down upright faces in strings and lies on level ones.
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.55,.95,flat_.y);
	float beside = (lot_still.x*.83+lot_still.z*1.09)*1.9;
	float run = texture(weather,vec2(beside,lot_still.y*.13)).g;
	float bead = texture(weather,vec2(beside*2.7,lot_still.y*.42+now*.11)).r;
	float string_ = smoothstep(.50,.72,run)*upright;
	float wet = clamp(.45+.45*string_+.55*level,0.,1.)*mix(.6,1.,storm_state.z);
	// Whatever is rough drinks it and goes dark.
	float drinks = smoothstep(0.,.12,mud);
	float thirst = smoothstep(.30,.78,rough)*drinks;
	paint *= mix(1.,.58,wet*thirst);
	rough = mix(rough,mix(.13,.34,thirst),wet*.85);
	rough = mix(rough,.07,max(level*.75,string_*smoothstep(.45,.62,bead)*.8*(1.-.7*thirst)));
	vec2 slope = (form.xy*2.-1.)*mix(1.,.35,level);
	slope += vec2(broad.g-.5,(bead-.5)*.6)*.16*string_;
	vec3 n = normalize(flat_+lot_right*slope.x+lot_up*slope.y);
	// From the side, grain and splinters stand in front of their own shine.
	float side = 1.-abs(dot(n,v));
	rough = mix(rough,.85,thirst*side*side*.9);
	// Mud on the last hand's breadth over the flood, and the wash below it.
	float above = p.y-storm_state.w;
	float silt = mud*(1.-smoothstep(.015,.21,above+.11*(broad.r-.55)+.05*(run-.5)));
	// A hand's breadth above the water it is soaked, black and glossy. Where that
	// ends is a matter of the last few waves. On enamel it is a narrow wet line.
	float soak = 1.-smoothstep(-.012,.014,above-(.085+.10*(broad.r-.5)+.07*(run-.5)+.05*(broad.g-.5))*mix(.15,1.,drinks));
	soak *= mix(.55,1.,mud);
	paint = mix(paint,vec3(.034,.027,.0185),silt*mix(.38,.78,thirst));
	paint *= mix(1.,mix(.55,.34,thirst),soak);
	rough = mix(rough,.30,silt*.6);
	rough = mix(rough,.17,soak);
	film *= (1.-.85*silt)*(1.-soak);
	open *= mix(1.,.62,mud*(1.-smoothstep(.0,.35,above)));
	// In a small round thing a lamp is finer than a pixel. There it spreads.
	vec3 across = dFdx(n);
	vec3 along = dFdy(n);
	rough = sqrt(sqrt(rough*rough*rough*rough+min(.5*(dot(across,across)+dot(along,along)),.18)));
	vec3 seen = woods_surface(p,n,v,paint,rough,metal,open);
	seen += paint*night_beaded(p,normalize(mix(flat_,n,.4)),v)*(film*.42);
	// Paint has hardly any colour left where hardly any light falls on it.
	float light = dot(seen,vec3(.27,.63,.10));
	return mix(vec3(light),seen,mix(.10,1.,smoothstep(.0015,.020,light)))*lot_image;
}
