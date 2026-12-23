shader_type spatial;
#include "res://desk/kit_bay.gdshaderinc"
// The clear part of the shell of Kit's cassette, with a hole over either hub.
// The packs lie 2 mm below it on a grey slip sheet. Their edges advance together
// with the hubs, and the wound edge of the tape shines like a record does.
uniform vec2 radii = vec2(.02434,.01534);
uniform bool moving = false;

void fragment() {
	vec3 toward = normalize(CAMERA_POSITION_WORLD-room_position);
	float rise = max(dot(toward,BAY_UP),.2);
	vec2 at = (UV-.5)*vec2(.122,.036)-.0021/rise*vec2(dot(toward,BAY_ACROSS),dot(toward,BAY_DOWN));
	bool left = at.x<0.;
	vec2 hub = at-vec2(left ? -.048 : .048,0.);
	float r = length(hub);
	float fine = fwidth(r);
	float off = r-(left ? radii.x : radii.y);
	float wound = 1.-smoothstep(-max(fine,.00012),max(fine,.00012),off);
	// Where the machine stopped and started, some turns stand a little proud.
	float turns = sin(r*5200.+1.7*sin(r*930.))*(1.-smoothstep(.0002,.0008,fine));
	vec3 tape = vec3(.030,.0175,.0115)*(1.+.22*turns);
	vec3 slip = vec3(.085,.078,.064)*mix(1.,.35,exp(-max(off,0.)/.0012));
	// The scale is printed under the pane, between the hubs.
	float split = abs(fract(at.x/.0064+.5)-.5)*.0064;
	float mark = (1.-smoothstep(.00018,.00018+fwidth(at.x),split))*step(abs(at.x),.0225)*step(.0112,at.y)*step(at.y,.0144);
	vec3 seen = mix(mix(slip,tape,wound),vec3(.42,.37,.28),mark*.8);
	// Only what is close under the pane gets light from the side.
	vec2 rim = vec2(.061,.018)-abs((UV-.5)*vec2(.122,.036));
	float cavity = mix(.45,1.,smoothstep(0.,.006,min(rim.x,rim.y)));
	DeskTouch marks;
	vec2 along = vec2(-hub.y,hub.x)/max(r,.0001);
	marks.lines = vec3(along.x*along.x-along.y*along.y,2.*along.x*along.y,1.)*wound;
	marks.u = mat3(VIEW_MATRIX)*BAY_ACROSS;
	marks.v = mat3(VIEW_MATRIX)*BAY_DOWN;
	DESK_SURFACE(seen,.24,0.,cavity,vec3(0.),marks,.004,.55,0.)
}
