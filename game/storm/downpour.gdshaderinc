// How a falling drop catches the light, and how the rain comes in sheets.

const float RAIN_SHUTTER = .025;	// A film camera at a fortieth.
const float RAIN_STREAM = 17.;	// Film is kinder to rain than the eye is.
const float RAIN_IRIS = .017;	// A fast lens, open, set for the far side of the lot.
const vec2 RAIN_WIND = vec2(.8689,.4949);	// The way squall() travels.

// What a drop sends to the eye. It is a small lens: nearly all of the light goes
// on within forty degrees, a little comes back off its far side.
vec3 rain_light(vec3 p, vec3 look) {
	vec3 sum = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		float ahead = max(0.,dot(look,l));
		float a2 = ahead*ahead;
		sum += NIGHT_LAMP[i]*(share*(.8+15.*a2*a2*a2*ahead));
	}
	return sum/(4.*NIGHT_PI);
}

// The sky and the dark ground behind it, upside down in every drop.
vec3 rain_sky(vec3 look) {
	return .8*night_deck(normalize(vec3(look.x,.42,look.z)))+.4*night_deck(normalize(vec3(look.x,.10,look.z)));
}

// Heavier rain walks through the lot in sheets, with the wind. About 1 on
// average, from thin to nearly twice as much.
float rain_sheet(vec2 p, float now) {
	float along = dot(p,RAIN_WIND);
	float across = dot(p,vec2(-RAIN_WIND.y,RAIN_WIND.x));
	float a = sin(along*.71-now*5.1+1.3*sin(across*.43+now*.37));
	float b = sin(along*.29-now*2.3+.8*sin(across*.21-now*.23)+2.1);
	float c = sin(along*1.63-now*10.7+across*.52+1.9*sin(now*.61));
	return clamp(.95+.36*a+.34*b+.18*c,.12,1.9)*(.62+.62*squall(now,p));
}

// Sideways run for every metre of fall.
float rain_lean(vec2 p, float now) {
	return (.07+.25*squall(now,p))*(.55+.45*storm_state.z);
}
