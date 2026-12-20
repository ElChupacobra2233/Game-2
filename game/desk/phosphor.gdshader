shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D surface_marks : filter_linear_mipmap, repeat_enable;
uniform sampler2D glyphs : filter_linear, repeat_disable;
uniform sampler2D text : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(28.0,10.0);
uniform float brightness = 1.0;
uniform float tracking = .0;
uniform bool lamp = true;
uniform bool mains = true;
uniform bool radio = false;
uniform vec3 phosphor : source_color = vec3(.39,.98,.64);

float glyph(vec2 letters) {
	vec2 cell = floor(letters);
	float code = floor(texture(text,(cell+.5)/cells).r * 255.0 + .5);
	vec2 atlas = vec2(mod(code,16.0),floor(code/16.0));
	vec2 address = (atlas + clamp(fract(letters),.018,.982))/vec2(16.0,8.0);
	return texture(glyphs,address).r;
}

void fragment() {
	vec2 screen = UV * 2.0 - 1.0;
	float curvature = dot(screen,screen);
	vec2 padded = screen * vec2(1.086,1.153) * (1.0 + (radio ? 0.0 : .022)*curvature);
	if (radio) { padded.x = padded.x*1.069-.086; }
	vec2 letters = (padded * .5 + .5)*cells;
	float ink = glyph(letters);
	vec4 patina = texture(surface_marks,UV*vec2(1.23,.959)+vec2(.237,.614));
	vec2 radius = min(fwidth(letters)*.48,vec2(.22));
	// Restrict glyph sampling to its own cell to avoid bleeding between rows.
	float feather = glyph(letters + vec2(radius.x,0.0)) + glyph(letters - vec2(radius.x,0.0)) +
		glyph(letters + vec2(0.0,radius.y)) + glyph(letters - vec2(0.0,radius.y));
	ink = mix(ink,feather*.25,.65);
	if (max(abs(padded.x),abs(padded.y))>1.0) { ink = 0.0; }
	float glow = exp(-.47*curvature);
	float scan = 1.0 - .095 * sin(UV.y * (radio ? 568.0 : 1496.0)) *
		(1.0-smoothstep(.001,.012,fwidth(UV.y)));
	float sweep = 1.0 - .056*exp(-140.0*pow(abs(fract(TIME*.48)-UV.y),2.0));
	// The receiver's digit strobes sag as the squelch opens. The
	// selected number remains readable even in the middle of a drag.
	if (radio && tracking > .0) {
		sweep *= 1. - tracking * (.16 + .07*sin(UV.y*95.+TIME*44.));
	}
	float reflet = .024*max(0.0,1.0-abs((UV.y-.014)+UV.x*.09)*8.0);
	ALBEDO = vec3(.119,.102,.085) + vec3(reflet);
	float deposit = smoothstep(.338,.617,patina.r);
	ROUGHNESS = .193+.12*patina.b+.149*deposit;
	SPECULAR = .35;
	EMISSION = brightness * phosphor * ((.019 + .061 * glow) + (radio ? 1.05 : .92) * ink) * (.78 + .22*glow) * scan * sweep;
	if (!radio) {
		// Smoked glass picks up the two desk lamps. Restrict reflections
		// to the lower viewing angles so they never erase terminal text.
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float rim = smoothstep(.71,.991,max(abs(screen.x),abs(screen.y)));
		float body = (.68+.32*patina.g)*(1.-.61*rim);
		float dirt = deposit*(.23+.77*rim);
		float glint = pow(max(.0,dot(ray,normalize(vec3(.535,.183,.229)))),33.);
		vec3 amber = vec3(.085,.067,.043)+vec3(.228,.149,.094)*glint;
		vec3 cold = vec3(.025,.032,.04)*smoothstep(-.07,.37,ray.y);
		vec3 glass = amber*float(lamp)+cold*float(mains);
		EMISSION += glass*body+vec3(.046,.037,.024)*dirt;
	}
}
