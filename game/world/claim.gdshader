shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"

uniform sampler2D stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D print_die : filter_linear_mipmap, repeat_disable;
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
uniform vec4 cuts = vec4(0.);
uniform vec4 issued = vec4(-1.);
uniform bool wet = false;
uniform bool joined = false;

// The hand die has two dates. The rolls stop at the exact time the
// dispatcher tears off the desk copy. No OUT can be read before comparison.
float digit(float column, vec2 local, vec2 dx, vec2 dy) {
	float glyph = 10.;
	if (column!=2. && column!=5.) {
		float pair = column<2. ? issued.x : (column<5. ? issued.y : issued.z);
		glyph = mod(column,3.)<1. ? floor(pair*.1) : mod(pair,10.);
	}
	vec2 point = vec2((glyph+local.x)/11.,local.y*.25);
	return textureGrad(print_die,point,dx/vec2(11.,4.),dy/vec2(11.,4.)).r;
}

float impression(vec2 uv, bool right) {
	vec2 dx = dFdx(uv)*vec2(30.307,9.082), dy = dFdy(uv)*vec2(30.307,9.082);	// To digits.
	vec2 p = (uv - vec2(right?.729:.271,.802))*vec2(2.64,5.28);
	p.y += p.x*(right?.086:-.072);
	p += .5;
	if (max(abs(p.x-.5),abs(p.y-.5))>.499) {
		return 0.;
	}
	float row = right ? 3. : 1.+issued.w;
	float ink = texture(print_die,vec2(p.x,(p.y+row)*.25)).r;
	if (right) {
		return ink*(wet?.27:.49);
	}
	vec2 at = (p-vec2(.152,.346))*vec2(11.48,1.72);
	if (at.x>0. && at.x<8. && at.y>0. && at.y<1.) {
		ink = max(ink,digit(floor(at.x),vec2(fract(at.x),at.y),dx,dy));
	}
	return ink;
}

void fragment() {
	vec2 uv = UV;
	if (joined) {
		uv.y = (uv.y-.25)/.75;
	}
	// The tied upper stub never loses a corner. On the torn desk copy
	// each removed corner has the same silhouette as in the inspection.
	if (uv.y>=0.) {
		vec2 p = uv*vec2(1100.,joined ? 1238. : 640.);
		vec2 r = vec2(1100.,joined ? 1238. : 640.)-p;
		vec4 edge = vec4(p.x+p.y,r.x+p.y,r.x+r.y,p.x+r.y)-61.*cuts;
		if (min(min(edge.x,edge.y),min(edge.z,edge.w)) < 0.) {
			discard;
		}
	}
	vec3 ink = texture(stock,UV).rgb;
	if (!joined && issued.x>=0.) {
		ink = mix(ink,vec3(.151,.058,.133),impression(uv,false));
		ink = mix(ink,vec3(.086,.098,.077),impression(uv,true));
	}
	float gloss = .85;
	if (wet) {
		float ripple = texture(fibers,uv*vec2(.93,.46)).g;
		float salt = texture(fibers,uv*vec2(3.9,1.9)).r;
		float tide = .76*uv.y + .24*ripple + .13*salt + .13*cos(uv.x*7.)-.668;
		float soak = smoothstep(-.042,.027,tide);
		float rim = 1.-smoothstep(.0,.018,abs(tide+.01));
		ink *= vec3(.769,.815,.816)*(1.-.235*soak-.155*rim);
		gloss = .476-.21*soak+.183*ripple;
	}
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-hall_position);
	if (dot(g,v)<0.) g = -g;
	vec3 albedo = hall_linear(ink);
	hall_base = albedo;
	hall_mirror = vec3(.04);
	hall_seen = hall_shade_surface(hall_position,g,g,v,albedo,gloss,0.,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = gloss;
}
#include "res://world/hall_torch.gdshaderinc"
