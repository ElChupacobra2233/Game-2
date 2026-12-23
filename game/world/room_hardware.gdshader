shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
#include "res://world/room_tide.gdshaderinc"
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;

// Small parts of many finishes are joined into one mesh. The vertex carries
// the paint, UV2 its roughness and metal, UV.x the grain of an enamel.
void fragment() {
	vec3 paint = COLOR.rgb;
	float gloss;
	if (UV.x>0.) {
		vec3 coat = finish_sample(normalize(room_normal),room_position*UV.x).rgb;
		NORMAL = finish_normal(NORMAL,VERTEX,coat,.0012);
		paint *= coat;
		gloss = UV2.x;
	} else {
		float wear = texture(mottle,(room_position.xy+room_position.z*vec2(.460,1.14))*1.128).r;
		paint *= mix(.53+.53*wear,1.,.35);
		gloss = clamp(UV2.x+.58*(.95-wear),.09,1.);
	}
	vec3 colour = room_linear(paint);
	float metal = UV2.y;
	// Boxes and pipes on the walls have been there as long as the walls.
	vec3 p = room_position;
	float reach = fwidth(p.y);
	vec2 wall = min(p.xz-vec2(-3.7,-1.7),vec2(3.7,4.)-p.xz);
	if (min(wall.x,wall.y)<.10) {
		vec3 tide = room_tide(p,reach);
		colour = mix(colour*mix(vec3(1.),vec3(.76,.72,.66),tide.y),SILT,.75*tide.x);
		gloss = mix(gloss,.90,max(.30*tide.y,.8*tide.x));
		metal *= 1.-max(.4*tide.y,tide.x);
	}
	ROOM_SURFACE(colour,gloss,metal,1.,vec3(0.))
}
