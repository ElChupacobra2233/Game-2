shader_type spatial;
#include "res://world/room_light.gdshaderinc"

uniform sampler2D surface_marks : filter_linear_mipmap, repeat_enable;
uniform sampler2D glyphs : filter_linear, repeat_disable;
uniform sampler2D text : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(28.0,10.0);
uniform float brightness = 1.0;
uniform float tracking = .0;
uniform bool radio = false;
uniform vec3 phosphor = vec3(.39,.98,.64);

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
	float glow_at = exp(-.47*curvature);
	float scan = 1.0 - .095 * sin(UV.y * (radio ? 568.0 : 1496.0)) *
		(1.0-smoothstep(.001,.012,fwidth(UV.y)));
	float sweep = 1.0 - .056*exp(-140.0*pow(abs(fract(TIME*.48)-UV.y),2.0));
	// The receiver's digit strobes sag as the squelch opens. The
	// selected number remains readable even in the middle of a drag.
	if (radio && tracking > .0) {
		sweep *= 1. - tracking * (.16 + .07*sin(UV.y*95.+TIME*44.));
	}
	float deposit = smoothstep(.338,.617,patina.r);
	float rim = smoothstep(.71,.991,max(abs(screen.x),abs(screen.y)));
	vec3 glow = brightness*phosphor*((.019+.061*glow_at)+(radio ? 1.05 : .92)*ink)*(.78+.22*glow_at)*scan*sweep;
	// Dark filter glass over the tube. Dust settles around its edge.
	vec3 body = vec3(.013,.0105,.0085)+vec3(.030,.024,.017)*deposit*(.23+.77*rim);
	ROOM_SURFACE(body,.10+.10*patina.b+.30*deposit,0.,1.,room_linear(glow))
}
