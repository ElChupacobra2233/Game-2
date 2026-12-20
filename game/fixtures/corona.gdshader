shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
uniform vec3 tint : source_color = vec3(1.,.688,.334);
varying float show;
void vertex(){
	vec3 eye=CAMERA_POSITION_WORLD-NODE_POSITION_WORLD;
	vec3 direction=normalize(eye);
	float line=dot(direction,normalize(vec3(-.267,-.961,.052)));
	show=smoothstep(-.02,.191,line)*smoothstep(.136,.39,length(eye));
	// Keep the reflection behind anything between the shade and the eye.
	vec3 center=NODE_POSITION_WORLD+direction*.102;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(center,1.));
}
void fragment(){
	vec2 coord=2.*(UV-vec2(.5));
	float radius=dot(coord,coord);
	float fall=max(0.,1.-radius);
	// The small hot core falls away quickly. Scattered light pools
	// under the shade, while the metal above it stays in silhouette.
	float skirt=smoothstep(-.19,.26,coord.y);
	float haze=fall*fall/(1.+radius*6.3);
	vec2 slot=coord*vec2(.86,2.45);
	float lip=exp(-dot(slot,slot)*8.);
	float scatter=skirt*exp(-dot(coord-vec2(0.,.19),coord-vec2(0.,.19))*5.);
	float filament=exp(-radius*61.);
	ALBEDO=tint;
	ALPHA=show*(.082*haze+.107*filament+.138*lip+.198*scatter*fall);
}
