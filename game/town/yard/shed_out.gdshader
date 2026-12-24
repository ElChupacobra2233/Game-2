shader_type spatial;
render_mode unshaded, fog_disabled;
// The full bottle where she has set it down, out in the rain. Same sheet as in
// the shed. The lamps, the flood and the flashlight are those of the storm.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 right_;
varying vec3 up_;
varying float metal_;

void vertex() {
	metal_ = CUSTOM0.y;
	NIGHT_VERTEX
	float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.;
	right_ = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.);
	up_ = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.);
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = normalize(night_face);
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*COLOR.rgb;
	float rough = coat.a;
	float metal = metal_*(1.-smoothstep(.45,.80,rough));
	// Drops stand on it and run.
	vec2 side = vec2(atan(flat_.x,flat_.z)*.30,p.y);
	float run = texture(weather,vec2(side.x*2.6,side.y*.16+TIME*.03)).r;
	float bead = texture(weather,vec2(side.x*7.,side.y*2.2+TIME*.09)).g;
	float wet = mix(.6,1.,storm_state.z);
	float string_ = smoothstep(.52,.72,run);
	rough = mix(rough,.17,wet*(.45+.5*string_));
	paint *= mix(1.,.80,wet);
	vec2 slope = (form.xy*2.-1.)+vec2(run-.5,(bead-.5)*.7)*(.30*string_+.10)*wet;
	float above = p.y-storm_state.w;
	float soak = 1.-smoothstep(.01,.05,above+.03*(run-.5));
	paint *= mix(1.,.55,soak);
	rough = mix(rough,.10,soak);
	vec3 n = normalize(flat_+right_*slope.x+up_*slope.y);
	vec3 seen = night_surface(p,n,v,paint,rough,metal,.80*form.b);
	vec3 f0 = mix(vec3(.04),paint,metal);
	vec3 came;
	vec3 l = porch_toward(p,came);
	seen += night_lit(came,l,n,v,paint*(1.-metal),rough,f0);
	seen += night_held(p,n,v,paint*(1.-metal),rough,vec3(0.));
	// The wet edge of it takes the lamps from a long way off, so that she finds
	// it again without her own light.
	float edge = pow(1.-clamp(dot(flat_,v),0.,1.),2.2)*(.35+.65*string_+.4*bead*wet);
	float west = smoothstep(-.5,.9,-flat_.x);
	vec3 far_ = mix(vec3(.022,.040,.036),vec3(.078,.056,.022),west)*mix(.35,1.,storm_state.y);
	seen += far_*edge*(1.-.6*soak);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
