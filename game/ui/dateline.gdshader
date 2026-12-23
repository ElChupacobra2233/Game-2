shader_type canvas_item;
// The dark behind the first dateline. It can cross a bright form on the desk, so
// it covers the lower left and fades out before the middle of the view.
void fragment() {
	float edge = 1.-smoothstep(.64,.96,UV.x);
	float band = smoothstep(.03,.30,UV.y)*(1.-smoothstep(.54,.96,UV.y));
	COLOR = vec4(.012,.035,.042,COLOR.a*.81*edge*band);
}
