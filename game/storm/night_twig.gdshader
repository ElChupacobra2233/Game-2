shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;
// Twigs, beard lichen and the drops under them. Most of it is thinner than a
// pixel, so every strip knows how much of the pixel it covers.
#include "res://storm/orchard.gdshaderinc"
varying flat float kind;
varying flat float luck;
varying vec4 give;
varying vec3 along;
varying vec3 span;	// Half the width and the reach of the strip, in pixels.

void vertex() {
	kind = floor(UV2.x*8.+.5);
	give = clamp(COLOR,0.,1.);
	luck = orchard_luck(VERTEX.xz*7.31+VERTEX.y);
	vec3 p = orchard_wind(VERTEX,give,TIME,storm_state.z);
	float pixel = distance(CAMERA_POSITION_WORLD,p)*2./(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float half_ = UV2.y*.3;
	bool card = kind==SPRAY || kind==LICHEN;
	along = card ? orchard_lean(VERTEX,NORMAL,half_,give,TIME,storm_state.z) : NORMAL;
	float reach = card ? half_ : half_+pixel;
	span = vec3(half_/pixel,reach/pixel,pixel);
	VERTEX = orchard_edge(p,along,UV,kind,reach,CAMERA_POSITION_WORLD);
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 way = normalize(along);
	float cover;
	vec3 seen;
	if (kind==SPRAY || kind==LICHEN) {
		vec4 twig = orchard_spray(UV,give.b,kind);
		cover = twig.w;
		if (cover<.012) discard;
		vec3 run = normalize(normalize(cross(way,v))*twig.x+way*twig.y+vec3(1e-4));
		seen = orchard_strand(p,run,v,kind==LICHEN ? vec3(.15,.17,.115) : vec3(.036,.027,.020),give.a);
		if (twig.z>.02) seen = mix(seen,orchard_bead(p,v,.7,orchard_luck(floor(UV*7.)+luck*91.)),min(1.,twig.z));
	} else if (kind==DROP) {
		vec2 q = vec2(UV.x*2.-1.,(UV.y*3.2-1.8)*.72)*span.y/max(span.x,.35);
		cover = (1.-smoothstep(.7,1.3,length(q)))*min(1.,span.x*span.x*2.6);
		seen = orchard_bead(p,v,smoothstep(-.6,.7,q.y),luck);
	} else {
		float x = abs(UV.x*2.-1.)*span.y;
		cover = max(0.,min(x+.5,span.x)-max(x-.5,-span.x));
		seen = orchard_strand(p,way,v,vec3(.030,.024,.018),give.a);
	}
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
	ALPHA = clamp(cover,0.,1.);
}
