shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform ivec4 values = ivec4(-1);
uniform bool active = false;
uniform bool echoing = false;
uniform bool focused = false;
uniform bool reduced = false;
uniform bool ready = false;
uniform float cursor = -1.;

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 q = p-a;
	vec2 dir = b-a;
	float t = clamp(dot(q,dir)/dot(dir,dir),0.,1.);
	vec2 d = q-dir*t;
	return 1.-smoothstep(.035,.049,abs(d.x)+abs(d.y));
}

void fragment() {
	vec2 uv = UV;
	vec2 cell = vec2((uv.x-.118)*5.235,uv.y);
	int index = clamp(int(floor(cell.x)),0,3);
	int v = values[index];
	// Individual shutters retain faint inactive segments behind the glass.
	int code = (v==0)?63:(v==1)?6:(v==2)?91:(v==3)?79:(v==4)?102:(v==5)?109:(v==6)?125:(v==7)?7:(v==8)?127:(v==9)?111:0;
	vec2 p = fract(cell);
	p.x += .079*(p.y-.5);
	vec2 tl = vec2(.285,.147);
	vec2 tr = vec2(.715,.147);
	vec2 ml = vec2(.285,.5);
	vec2 mr = vec2(.715,.5);
	vec2 bl = vec2(.285,.853);
	vec2 br = vec2(.715,.853);
	vec2 h = vec2(.048,.0);
	vec2 k = vec2(.0,.048);
	float segments[7] = float[7](
		segment(p,tl+h,tr-h),segment(p,tr+k,mr-k),segment(p,mr+k,br-k),
		segment(p,bl+h,br-h),segment(p,ml+k,bl-k),segment(p,tl+k,ml-k),
		segment(p,ml+h,mr-h)
	);
	float mask = 0.;
	for(int i=0; i<7; i++) {
		float dark = ((code & (1<<i))>0 && active) ? 1. : .075;
		mask += segments[i]*dark;
	}
	if (focused && float(index)==cursor && v<0) {
		mask += segments[3]*(reduced ? .92 : .66+.27*cos(TIME*6.4));
	}
	if(cell.x<0. || cell.x>4.) {
		mask = 0.;
	}
	vec2 q = abs(uv*2.-1.);
	float bevel = 1.-smoothstep(.81,1.,max(q.x,q.y));
	vec3 green = ready ? vec3(.49,.86,.59) : vec3(.69,.79,.51);
	vec3 film = mix(green,vec3(.085,.139,.092),min(1.,mask));
	float reflection = .052*max(0.,1.-abs((uv.y-.33)+uv.x*.94)*6.);
	ALBEDO = film*(active ? .47 : .27)+vec3(reflection);
	EMISSION = film*(echoing ? .3 : (active ? .56 : .035))*(.62+.38*bevel);
	SPECULAR = .24;
	ROUGHNESS = .29;
}
