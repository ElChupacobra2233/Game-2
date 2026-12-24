shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The car telephone in the current, off its hook, with its lamp on.
#include "res://town/kit/drowned.gdshaderinc"
uniform float flow_time;
varying vec3 at;
varying vec3 way;

void vertex() {
	vec3 still = VERTEX;
	float free = COLOR.r;
	float t = flow_time;
	VERTEX.x += free*(.050+.030*sin(t*.83)+.012*sin(t*2.1+still.y*7.));
	VERTEX.z += free*(.040*sin(t*.61+1.)+.010*sin(t*1.7+still.y*9.));
	VERTEX.y += free*free*(.030+.012*sin(t*.83+.6));
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	way = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	vec3 n = normalize(way);
	vec3 v = normalize(CAMERA_POSITION_WORLD-at);
	vec3 paint = mix(vec3(.085,.082,.076),vec3(.30,.155,.14),COLOR.g);
	vec3 seen = paint*(below(at,n,1.)+vec3(.085,.078,.052)*power);
	seen += vec3(.16,1.,.26)*(COLOR.b>.5 ? 5.5 : COLOR.b*.55);
	vec3 l = normalize(torch_at.xyz-at);
	seen += torch_falling(at)*(.12*pow(max(0.,dot(n,normalize(l+v))),40.));
	ALBEDO = night_film(seen);
}
