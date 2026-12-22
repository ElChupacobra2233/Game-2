shader_type spatial;
// Braided cotton over rubber. Between a socket and a plug that is being carried
// the cord bends in the vertex stage, so it tells the light of the room where it
// is by itself. It answers to the names of world/stock.gd.
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/loose_end.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec4 pigment = vec4(1.);
varying vec2 around;
varying float along;

void vertex() {
	vec3 direction;
	bend(UV,TANGENT,VERTEX,direction);
	NORMAL = normalize(NORMAL-direction*dot(NORMAL,direction));
	vec3 up = normalize(vec3(0.,1.,0.)-direction*direction.y);
	around = vec2(dot(NORMAL,up),dot(NORMAL,cross(direction,up)));
	along = UV.x*UV.y;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	float a = atan(around.y,around.x)*.15915494;
	float s = UV.x*62.;
	// Sixteen carriers, eight each way, and one of them runs a pale thread.
	vec2 lay = vec2(a*8.+s,a*8.-s);
	float fine = 1.-smoothstep(.25,.9,fwidth(s));
	vec2 cell = abs(fract(lay)-.5);
	float over = step(.5,fract(.5*(floor(lay.x)+floor(lay.y))));
	float rise = 1.-2.*mix(cell.x,cell.y,over);
	float tracer = (1.-smoothstep(.10,.42,abs(fract(lay.x*.125)-.5)*8.))*mix(.6,over,fine);
	vec4 soil = texture(grit,vec2(UV.x*5.3,a*.4))*2.-1.;
	vec3 dye = room_linear(pigment.rgb);
	float grey = dot(dye,vec3(.3,.55,.15));
	dye = mix(dye,vec3(grey),.22)*.80;
	vec3 albedo = mix(dye,vec3(.36,.31,.22),.45*tracer);
	albedo *= mix(.86,.55+.62*rise,fine)*(1.+.30*soil.z);
	// Hands have greyed it most near the plugs.
	float held = smoothstep(.16,.02,min(UV.x,1.-UV.x));
	albedo = mix(albedo,vec3(.075,.064,.050),.12+.34*held+.10*soil.w);
	// Loose fibres catch what light comes past the edge.
	float rim = pow(1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.),3.);
	ROOM_SURFACE(albedo*(1.+.55*rim),.92,0.,mix(1.,.62+.38*rise,fine),vec3(0.))
}
