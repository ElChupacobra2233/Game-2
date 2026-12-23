// The small parts on the desk: painted cases, knobs, chrome, rubber feet,
// labels and the mug. Takes the names of world/room_stock.gdshaderinc, so
// world/stock.gd answers for it as well, and adds what is left by hands.
#define ROOM_OWN_VERTEX
#include "res://desk/desk_light.gdshaderinc"

uniform sampler2D ink : DESK_FILTER;
uniform sampler2D backing : DESK_FILTER;
uniform sampler2D sheen : filter_linear_mipmap;
uniform vec4 pigment = vec4(1.);
uniform vec4 ember = vec4(0.,0.,0.,1.);
uniform float energy = 0.;
uniform bool lit = false;
uniform bool through = false;	// The print filters the light behind it.
uniform float roughness = 1.;
uniform float metallic = 0.;
uniform float specular = .5;
uniform bool worn = false;
uniform bool dyed = false;
uniform vec2 slide = vec2(0.);
// The label and the cassette card of the tape deck have a second print, so far below
// the first. See make_town() in tools/desk/printshop.py.
uniform float instead = 0.;
const vec4 DECK = vec4(1222.,466.,1752.,850.)/2048.;
// Grease, dust, hair lines, and how far the surface itself waves.
uniform vec4 soil = vec4(.5,.5,.5,0.);
varying vec3 part;
varying vec3 part_normal;

void vertex() {
	if (instead>0. && all(greaterThan(UV,DECK.xy)) && all(lessThan(UV,DECK.zw))) UV.y += instead;
	part = VERTEX;
	part_normal = NORMAL;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec3 colour = pigment.rgb*texture(ink,UV+slide).rgb;
	if (dyed) colour *= COLOR.rgb;
	float gloss = roughness;
	// The sheet was made for painted steel. Up close its flecks would be scabs.
	if (worn) gloss *= mix(.772,texture(sheen,UV).a,soil.w>.01 ? 1. : .42);
	vec3 glow = vec3(0.);
	if (lit) {
		glow = through ? ember.rgb*texture(backing,UV).rgb : ember.rgb+texture(backing,UV).rgb;
		glow = room_linear(glow*energy);
	}
	mat3 frame = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	DeskTouch marks = desk_handled(part,part_normal,frame);
	vec3 base = room_linear(colour);
	// A thumb wipes the grey film off a face and leaves its own.
	float up = clamp(room_normal.y*1.25-.2,0.,1.);
	float grease = marks.grease*soil.x;
	base = mix(base,base*.86+vec3(.007,.005,.003),grease*(1.-metallic));
	gloss += (gloss<.42 ? .20 : -.09)*grease;
	float dust = soil.y*(.006+.050*up*(.25+marks.dust));
	if (soil.w>0.) NORMAL = normalize(NORMAL+frame*desk_wave(part,soil.w));
	DESK_SURFACE(base,gloss,metallic,1.,glow,marks,dust,soil.z,.09)
}
