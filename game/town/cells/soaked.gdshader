shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Dell's clothes: town/people/cloth_air.gdshader with a third of its gloss. Three days in the
// river have matted the cloth. With the full gloss the beam made it as pale as the walls,
// whatever its dye was.
#include "res://town/night_air.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"
const float DULL = .012;
uniform vec4 seen = vec4(1.);		// Share of the four groups of lamps that gets here.
uniform float sky = 1.;				// Share of the sky that is left here, 0 under a roof.

void vertex() {
	CLOTH_VERTEX
	AIR_VERTEX
}

// air_lamps() of the open air, with what the figure itself keeps from a lamp and
// the light that hangs in the hairs of wool along its edge.
AirLit cloth_lamps(vec3 p, vec3 n, vec3 v, float dull, vec3 f0, mat3 turn, inout vec3 rim) {
	AirLit sum = AirLit(vec3(0.),vec3(0.),vec3(0.),vec3(0.),vec3(0.));
	v *= .9999;
	float ndv = max(abs(dot(n,v)),.04);
	float edge = pow(1.-ndv,3.);
	vec3 l;
	vec3 light;
	float wide;
	for (int i=0; i<AIR_LAMPS; i++) {
		if (!air_lamp(i,p,seen,l,light,wide)) continue;
		light *= cloth_sees(l*turn);
		air_add(l,light,wide,n,v,ndv,dull,f0,sum);
		rim += light*(edge*smoothstep(-.45,.45,dot(n,l)));
	}
	if (town_head_at.w>0.) {
		for (int i=0; i<2; i++) {
			if (!air_head(i,p,l,light)) continue;
			light *= cloth_sees(l*turn);
			air_add(l,light,.07/max(.3,distance(p,town_head_at.xyz)),n,v,ndv,dull,f0,sum);
			rim += light*(edge*smoothstep(-.45,.45,dot(n,l)));
		}
	}
	if (torch_at.w>0.) {
		float past = air_past(p);
		vec3 way = torch_at.xyz-p;
		if (past>0.) air_add(normalize(way),air_torch(p)*(past*NIGHT_PI),.02,n,v,ndv,dull,f0,sum);
		sum.matt += torch_return(p,n)*NIGHT_PI;
	}
	sum.matt /= NIGHT_PI;
	rim /= NIGHT_PI;
	sum.gloss = min(sum.gloss,vec3(24.));
	return sum;
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR,UV2);
	float side = FRONT_FACING ? 1. : -1.;
	vec3 n = normalize(AIR_NORMAL+(normalize(cloth_across)*c.slope.x+normalize(cloth_up)*c.slope.y)*side);
	vec3 colour = c.colour*mix(1.,.42,wet);
	float grit = air_dull(mix(c.rough,min(c.rough*.62,.42),wet),n);
	float open = sky*COLOR.a*c.cavity;
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	vec3 rim = vec3(0.);
	AirLit lit = cloth_lamps(air_point,n,v,grit,vec3(DULL),mat3(MODEL_MATRIX),rim);
	float ndv = clamp(abs(dot(n,v)),.04,1.);
	vec3 f = vec3(DULL)+(max(vec3(1.-grit),vec3(DULL))-DULL)*pow(1.-ndv,5.);
	vec3 ray = reflect(-v,n);
	vec3 round_ = mix(air_deck(air_point,ray),night_dome(ray)*.55,smoothstep(.25,.75,grit));
	vec3 sum = colour*(night_dome(n)*open+lit.matt)+round_*f*min(1.,open*1.15)+lit.gloss;
	// The sky behind somebody hangs in the hairs along their edge as well.
	rim += night_dome(-v)*(pow(1.-ndv,3.)*sky*1.4);
	sum += (colour*.6+.012)*rim*(fuzz*mix(1.6,.7,wet));
	AIR_HAND(n,sum,colour,vec3(DULL),grit,0.)
}
