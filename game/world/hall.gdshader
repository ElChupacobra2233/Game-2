shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform vec4 pigment : source_color;
uniform float density;
uniform vec4 storm = vec4(.81,.3,.0,1.);

float backplate(vec2 point,vec2 size,float width){
	vec2 edge=abs(point)-size;
	return 1.-smoothstep(-width,width,max(edge.x,edge.y)+.143*max(.0,min(edge.x,edge.y)));
}

float drape(vec2 cloth) {
	float height=cloth.y;
	float width=.036+.181*smoothstep(.026,.394,height);
	float hem=1.12+.029*sin(cloth.x*18.9);
	float coverage=smoothstep(-.07,.139,height)*(1.-smoothstep(hem-.12,hem+.062,height));
	return coverage*(1.-smoothstep(width-.062,width+.146,abs(cloth.x)));
}

void fragment() {
	vec3 n=normalize(room_normal);
	vec4 paint=finish_sample(n,room_position*density);
	vec2 local=room_light(n);
	vec3 normal=finish_normal(NORMAL,VERTEX,paint.rgb,.00185);
	vec3 face=normalize(mat3(INV_VIEW_MATRIX)*normal);
	vec3 lamp=vec3(.632,1.863,7.075);
	vec2 st=room_position.zy;
	float shadow=1.;
	float wet=0.;
	vec3 glaze=vec3(.0);
	if (abs(n.x)>.8) {
		vec3 reflected=reflect(normalize(room_position-CAMERA_POSITION_WORLD),face);
		// The old alkyd still shines where the leaks have run down from
		// the conduit. Broaden the glint vertically, following the grain.
		float streak=texture(surface,st*vec2(1.964,.126)).a;
		wet=smoothstep(.49,.711,streak+(.526-paint.a)*.851);
		vec3 direction=normalize(lamp-room_position);
		float lamp_ray=max(.0,dot(reflected,direction));
		float distance_to_cage=length(lamp-room_position);
		float glint=.133*pow(lamp_ray,16.)+.44*pow(lamp_ray,164.);
		glint*=storm.w*(.16+.57*wet)/(1.+distance_to_cage*1.37);
		glaze+=vec3(1.,.263,.111)*glint;
		vec3 window=normalize(vec3(.02,1.627,7.91)-room_position);
		float sky=pow(max(.0,dot(reflected,window)),19.);
		glaze+=vec3(.048,.092,.141)*sky*(.16+.77*wet)*(.57+storm.x*.34+.77*storm.z);
		if(n.x<0.) {
			// Contact under the oak mounting plate, the deeper metal
			// housing and the issue rack. The cage casts a soft shape
			// downwards and towards the office, then goes cold on backup.
			vec2 q=st-vec2(6.88,1.46);
			float board=backplate(q-vec2(.097,-.023),vec2(.335,.292),.044);
			float recorder=backplate(q-vec2(-.084,-.148),vec2(.266,.335),.094);
			float projected=backplate(q-vec2(-.264,-.514),vec2(.39,.493),.131);
			float bracket=backplate(q-vec2(.198,.402),vec2(.117,.151),.036);
			shadow*=1.-.46*max(board,bracket);
			shadow*=1.-.418*recorder;
			shadow*=1.-.316*storm.w*projected;
		} else {
			// Shadow from the same hooks, separate from the light spill
			// in the cloth. Nothing in this wall layer can appear on glass.
			vec2 cloth=vec2(st.x-5.71,1.944-st.y);
			float contact=max(drape(cloth),drape(cloth-vec2(.684,.006)));
			float cast=max(drape(cloth+vec2(.142,-.032)),drape(cloth-vec2(.571,.031)));
			shadow*=1.-.442*contact;
			shadow*=1.-.343*cast*storm.w;
			shadow*=1.-.282*backplate(st-vec2(6.071,1.94),vec2(.788,.059),.041);
		}
	}
	ALBEDO=paint.rgb*pigment.rgb*local.x*shadow;
	EMISSION=glaze*shadow+wet_bounce(ALBEDO,local.y);
	ROUGHNESS=mix(paint.a,.348,wet*.79);
	METALLIC=.018;
	SPECULAR=.49;
	NORMAL=normal;
}
