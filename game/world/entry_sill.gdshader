shader_type spatial;
uniform sampler2D pools : repeat_disable, filter_linear_mipmap;
uniform vec4 storm = vec4(.85,.38,.0,1.);

void fragment() {
	// This gasket sits behind the threshold. The rubber sags at each
	// screw, thinning to a row of pinpricks where the centre has split.
	float x=UV.x-.5;
	float span=2.*abs(x);
	float sag=1.-smoothstep(.09,.77,span);
	vec4 cuts=texture(pools,vec2(.79-.58*UV.x,.513));
	float chips=cuts.b+.42*cuts.a;
	float rubber=.58+.14*sag+.091*sin(x*38.+.61)+.087*sin(x*82.)-.08*cos(x*173.);
	float grain=.55*smoothstep(.46,.586,chips)+.92*smoothstep(.62,.74,chips)+.49*cuts.a;
	float lip=rubber-.183*grain;
	float gate=smoothstep(lip-.078,lip+.071,UV.y);
	float gap=gate*(.061+.473*grain+.381*sag*sag);
	float wet=1.-smoothstep(.022,.126,abs(UV.y-lip));
	float edge=1.-smoothstep(.896,1.,span);
	float water=.695+.305*storm.y+.741*storm.z;
	ALBEDO=vec3(.057,.069,.076)*(.83+.37*chips);
	ROUGHNESS=.484-.141*wet;
	METALLIC=.18;
	EMISSION=vec3(.42,.672,.878)*water*(gap+.106*wet)*edge;
}
