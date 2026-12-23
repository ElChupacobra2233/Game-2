shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, fog_disabled;
// Acrylic in the call box: thirty-six years of rings and keys, tonight's breath
// on the inside, rain on the outside. What the tube puts into all of that lies
// like milk over the telephone behind it. Pictures by tools/storm/box_0188.py.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_light.gdshaderinc"
#include "res://storm/car_pane.gdshaderinc"
uniform sampler2D pane : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap_anisotropic;	// car_rain.py
// A patch of fresh breath on the inside: its middle on the pane in metres, half
// its width, and how thick it lies.
uniform vec4 mouth = vec4(0.);
uniform float steam = 0.;	// Somebody stands in there and talks. From below and from the frame it creeps up.
varying vec3 along;

void vertex() {
	NIGHT_VERTEX
	along = normalize(MODEL_MATRIX[0].xyz);
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = NIGHT_NORMAL;
	vec4 marks = texture(pane,UV);
	float breath = marks.r*marks.r*.85+marks.r*.05;
	float fresh = 0.;
	if (steam>0.) {
		vec2 rim = min(UV,1.-UV);
		float creep = .62*(1.-smoothstep(0.,.42,min(rim.x*1.5,rim.y)))+.30*UV.y+.55*(marks.r-.3)+.3*(marks.b-.25);
		breath += .60*smoothstep(1.-1.15*steam,1.35-1.15*steam,creep+.34)*(1.-breath);
	}
	if (mouth.w>0.) {
		vec2 from = ((UV-.5)*vec2(.862,-1.262)-mouth.xy)/mouth.z;
		// Frayed, thick where it struck, and already going from the rim.
		float fray = .16*sin(from.x*4.7+from.y*2.9+mouth.z*300.)+.10*sin(from.y*8.3-from.x*5.1);
		float r = length(from*vec2(.90,1.06))+fray+.45*(marks.r-.25)+.35*(marks.b-.25);
		fresh = mouth.w*(1.-smoothstep(.05,1.12,r));
		breath += .62*fresh*(1.-breath);
	}
	vec3 out_ = abs(n.y)<.5 ? n : vec3(1.,0.,0.);
	vec3 side = normalize(cross(vec3(0.,1.,0.),out_));
	vec2 q = vec2(dot(p,side),p.y);
	vec4 rain = texture(drops,q*2.);
	float near = 1.-smoothstep(.9,2.6,length(fwidth(q))*1024.);
	float strings = rain.a*mix(.3,1.,storm_state.z);
	float cover = rain.b*(1.-strings);
	vec2 tilt = (rain.rg*2.-1.)*near;
	vec3 wet = normalize(n+side*tilt.x+vec3(0.,1.,0.)*tilt.y);

	// Light of the panel that gets into the sheet, and how much of it goes on to
	// the eye. Mist throws it forward, scratches everywhere.
	vec3 way = BOX_PANEL-p;
	float d2 = dot(way,way)+.03;
	vec3 l = way/sqrt(d2);
	vec3 power = BOX_COLD*(BOX_FACE*max(.02,l.y)/d2*box_open(p));
	float ahead = max(0.,dot(-l,v));
	float mist = .030+.13*ahead*ahead;
	vec3 seen = power*(breath*mist+marks.g*(.10+.22*ahead)+marks.a*.012*vec3(1.,.90,.72));
	// Beads of breath and drops of rain are small lenses. They hold the panel, or
	// the dark, wherever they lean.
	vec3 look = normalize(-v-side*tilt.x*.7+vec3(0.,1.,0.)*(abs(tilt.y)*.9+.15));
	seen += box_mirror(p,look,.12)*(cover*near*.14);
	seen += power*(marks.b*marks.b*.16+cover*(1.-near)*.020+strings*.018);
	// The lamp behind the box looks through the panes on its side.
	if (p.z>1.6) {
		float share;
		vec3 s = night_toward(1,p,share);
		float on = max(0.,dot(-s,v));
		vec3 street = NIGHT_LAMP[1]*(share*(1.-smoothstep(1.35,1.52,p.y)));
		seen += street*(breath*(.008+.03*on*on+.20*pow(on,18.))+marks.g*(.03+.10*on*on)+cover*.02+marks.b*.03);
	}
	seen += NIGHT_BOLT*(storm_state.x*.030*(breath+marks.g));
	if (night_hand()>0.) {
		vec3 came;
		vec3 s = night_carried(p,came);
		seen += came*(breath*.045+marks.g*.06+marks.a*.008+cover*.012+marks.b*.02);
		seen += night_held(p,wet,v,vec3(0.),.13,vec3(.045));
	}
	float ndv = max(abs(dot(wet,v)),.05);
	float f = .045+.93*pow(max(0.,1.-ndv),5.);
	vec3 ray = reflect(-v,wet);
	seen += (night_deck(ray)*woods_open(p,ray)+box_window(p,ray,.10)*(.15+.85*storm_state.y))*f;
	float held = 1.-(1.-f)*exp(-(.06+breath*.72+marks.a*.55+marks.g*.10+cover*.10+strings*.10));
	float grey = dot(seen,vec3(.27,.63,.10));
	seen = mix(vec3(grey),seen,mix(.25,1.,smoothstep(.001,.014,grey)));
	// Behind it lies the lit cabin, or the night on the other side.
	vec3 colour;
	float share;
	night_pane(seen,clamp(held,0.,1.),vec3(.10),FRAGCOORD.xy,colour,share);
	ALBEDO = colour;
	ALPHA = share;
}
