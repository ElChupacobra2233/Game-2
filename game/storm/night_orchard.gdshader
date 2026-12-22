shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Two old apple trees after the wind has had most of their leaves. Everything
// thicker than a pencil. The flood also mirrors the thin wood with it, where
// the smooth edges of night_twig.gdshader would be lost.
#include "res://storm/orchard.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D bark : repeat_enable, filter_linear_mipmap_anisotropic;	// slopes, tone, lichen
varying flat float kind;
varying vec4 give;
varying vec3 along;		// The way a strip runs, or up a limb on its bark.
varying vec3 around;
varying float reach;	// Radius in metres.

void vertex() {
	kind = floor(UV2.x*8.+.5);
	give = clamp(COLOR,0.,1.);
	reach = UV2.y*.3;
	vec3 p = orchard_wind(VERTEX,give,TIME,storm_state.z);
	vec3 over = vec3(1.,determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.,1.);
	if (kind==STRIP || kind==LICHEN || kind==DROP || kind==SPRAY) {
		vec3 eye = CAMERA_POSITION_WORLD;
		if (over.y<0.) eye.y = 2.*storm_state.w-eye.y;
		float pixel = distance(eye,p)*2./(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
		bool card = kind==SPRAY || kind==LICHEN;
		along = card ? orchard_lean(VERTEX,NORMAL,reach,give,TIME,storm_state.z) : NORMAL;
		p = orchard_edge(p,along,UV,kind,card ? reach : max(reach,pixel*.3),eye);
	} else {
		along = (mat3(MODEL_MATRIX)*BINORMAL)*over;
		around = (mat3(MODEL_MATRIX)*TANGENT)*over;
	}
	VERTEX = p;
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	float open = give.a;
	vec3 seen;
	if (kind==STRIP || kind==LICHEN || kind==DROP || kind==SPRAY) {
		if ((kind==SPRAY || kind==LICHEN) && orchard_spray(UV,give.b,kind).w<.30) discard;
		seen = orchard_strand(p,normalize(along),v,kind==LICHEN ? vec3(.15,.17,.115) : vec3(.030,.024,.018),open);
	} else {
		vec3 flat_ = NIGHT_NORMAL;
		vec3 n = flat_;
		vec3 broad = texture(weather,vec2(p.x+p.z,p.y)*.31).rgb;
		vec3 colour;
		float rough = .42;
		if (kind==BARK) {
			vec2 place = UV*32.;
			vec4 skin = texture(bark,place);
			float old = smoothstep(.004,.07,reach);
			vec2 slope = (skin.xy*2.-1.)*mix(.35,1.15,old);
			// The weather side is grey with lichen, and moss sits on whatever is level.
			float crust = skin.a*smoothstep(.36,.62,broad.r+.16*flat_.y);
			float moss = smoothstep(.50,.80,broad.g*.62+.42*flat_.y)*old*(1.-crust);
			colour = mix(vec3(.050,.040,.030)*(.18+1.15*skin.b),vec3(.125,.138,.100)*(.6+.5*skin.b),crust*.85);
			colour = mix(colour,vec3(.020,.026,.009)*(.5+skin.b),moss*.8);
			// Rain gathers in the forks and comes down the trunk in cords.
			float cord = smoothstep(.54,.74,texture(weather,vec2(place.x*.47,place.y*.07)).g)*(1.-abs(flat_.y))*old;
			colour *= mix(.80,.42,cord);
			rough = mix(mix(.34,.60,max(crust,moss)),.21,cord);
			slope *= mix(1.,.45,cord);
			n = normalize(flat_+normalize(around)*slope.x+normalize(along)*slope.y);
			open *= .45+.55*skin.b;
			// Silt on the last hand's breadth over the flood.
			float above = p.y-storm_state.w;
			colour = mix(colour,vec3(.014,.011,.0075),(1.-smoothstep(.02,.24,above+.12*(broad.r-.55)))*.8);
			rough = mix(rough,.10,1.-smoothstep(.0,.05,above));
			open *= mix(1.,.6,1.-smoothstep(.0,.35,above));
		} else {
			vec3 twig = texture(weather,(p.xy+.26*p.zy)*.642).rgb;
			if (kind==FRUIT) {
				colour = vec3(.040,.013,.009)*(.5+.8*twig.b);
				rough = .30;
			} else if (kind==LEAF) {
				colour = mix(vec3(.046,.026,.013),vec3(.088,.056,.022),fract(give.b*5.3))*(.5+.9*twig.g);
				colour *= mix(1.5,1.,smoothstep(.0,.10,abs(UV.x*32.-.5)));
			} else if (kind==HOLLOW) {
				colour = vec3(.020,.015,.011)*(.4+.9*twig.g);
				rough = .55;
				open *= .55;
			} else colour = vec3(.24,.165,.095)*(.6+.6*twig.r);
		}
		seen = woods_surface(p,n,v,colour,rough,0.,open);
	}
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
