shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://desk/desk_light.gdshaderinc"

// Double-shot caps of the red telephone and the terminal keyboard. Thirty
// winters of fingers polish the dish of a cap and leave a grey film where
// they never land: at the rim, down the skirt and between the rows.
uniform sampler2D logos : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform bool red = false;
varying vec3 local;
varying float pad;

void vertex() {
	pad = smoothstep(.51,.85,NORMAL.y);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local = VERTEX;
}

void fragment() {
	vec4 polish = texture(wear,(local.xz+vec2(.21,-.77)*local.y)*3.1);
	mat3 frame = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	DeskTouch marks = desk_handled(local,mix(vec3(0.,.2,1.),vec3(0.,1.,0.),pad),frame);
	float crown = smoothstep(.421,.82,clamp(COLOR.r,0.,1.));
	// The second shot of plastic sits only on the upper mould. Never extrude
	// the neighbouring legend down a tall cap's drafted wall.
	vec3 plastic = red ? vec3(.815,.727,.587) : vec3(.672,.594,.468);
	vec3 print = texture(logos,UV).rgb;
	// The red set has plain caps of one colour, moulded right through.
	// The print is black on white in the sheet, so what a mip leaves of a thin
	// stroke is its share of the pixel. Take it as that and nothing wears away.
	if (red) print = mix(vec3(.045,.040,.034),plastic,smoothstep(.10,.72,print.g));
	vec3 dye = room_linear(mix(plastic,print,pad)*(red?.94:.90));
	// Which caps are used most shows in their colour, never in their print.
	float busy = clamp(polish.b*1.5-.25,0.,1.);
	float open = pad*crown;
	float idle = 0.;
	if (!red) {
		// One cap, one place in the sheet of legends. The function keys have
		// yellowed and gone dull, the letters shine with the grease of hands.
		vec2 cell = floor((UV*2048.-vec2(11.,1397.))/vec2(66.,55.));
		vec2 own = fract(sin(vec2(dot(cell,vec2(12.9898,78.233)),dot(cell,vec2(39.346,11.135))))*4375.545);
		float land = cell.y<.5 || (cell.x>12.5 && cell.y<2.5) ? .08 : (cell.y<1.5 ? .50 : (cell.y<4.5 ? .85 : .55));
		busy = clamp(land*(.45+.85*own.x)+.25*(polish.b-.4),0.,1.);
		idle = 1.-busy;
		dye *= (.86+.20*own.y)*mix(vec3(.93,.90,.86),vec3(1.05,.97,.82),idle);
	}
	float film = clamp((1.-open)*(.42+.30*polish.r)+.20*marks.grease*(1.-busy)+.16*busy*(1.-smoothstep(.55,.95,clamp(COLOR.r,0.,1.)))*pad,0.,.8);
	dye = mix(dye,dye*vec3(.52,.45,.36),film);
	dye *= .93+.12*polish.g;
	dye *= clamp(COLOR.rgb,0.,1.)*.70+.30;
	float rough = .44-.17*open*(.4+.6*busy)+.15*marks.grease*open+.16*film;
	vec3 n = NORMAL;
	if (pad>.5) n = normalize(n+frame*desk_wave(local+vec3(.0,.0,floor(UV.x*9.)*.013),.006));
	NORMAL = n;
	DESK_SURFACE(dye,rough,0.,mix(.55,1.,max(pad,crown)),vec3(0.),marks,marks.dust*(.010+.050*pad*(1.-busy)+.05*pad*idle),.7*pad,.09)
}
