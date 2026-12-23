shader_type canvas_item;
render_mode unshaded;
// White enamel ink on the chin of the receiver, over each of its keys. The desk
// lamp makes it warm. Without one the picture above it is enough to read by.
global uniform vec4 room_power;
varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	float lamp = clamp(room_power.x/.9+.5*room_power.y/26.,0.,1.);
	COLOR = vec4(ink.rgb*mix(vec3(.78,.84,.86),vec3(1.,.93,.80),lamp),ink.a*texture(TEXTURE,UV).a);
}
