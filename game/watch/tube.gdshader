shader_type spatial;
render_mode fog_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// CAM 03 on the county's set: the cheapest camera of 1988 over a desk with one
// lamp on. What the lamp finds burns white and runs along the line, whoever
// stands in front of it is a dark shape, and the rest is noise. The picture is
// larger than the glass, as on any set, so it ends behind the bezel.
uniform sampler2D video_feed : filter_linear, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform sampler2D osd : filter_linear_mipmap, repeat_disable;
uniform bool powered=true;
uniform bool reduced=false;
uniform float drive=1.0;
uniform float frame_index=0.;
uniform float turn_on=1.;
const float LINES=144.;	// Wide enough for the pixels of any screen.
const vec4 TITLE=vec4(.719,.094,.207,.072);

void vertex() {
	// The lip of the cabinet touches the glass in the corners and stays behind it.
	VERTEX.z += .0026*smoothstep(.40,.60,length(UV-.5));
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
// Such a chip sees red better than anybody does.
float level(vec2 uv) {
	return dot(textureLod(video_feed,clamp(uv,vec2(.002),vec2(.998)),0.).rgb,vec3(.42,.48,.10));
}
void fragment(){
	vec2 p=UV-.5;
	float square=dot(p,p);
	float line=floor(UV.y*LINES);
	// With flashes reduced the noise is fixed to the glass, and only the
	// people move.
	float field=reduced?0.:frame_index;
	vec2 uv=p*(.930+.075*square)+.5;
	float roll=reduced?0.:exp(-abs(fract(.00413*frame_index-uv.y+.33)-.8)*92.);
	if(!reduced) uv.x+=(hash(vec2(line,field))-.5)*.0016+.0032*roll;
	// Three hundred lines across at the most.
	vec2 texel=1./vec2(textureSize(video_feed,0));
	float here=level(uv);
	float beside=level(uv+texel*vec2(-2.1,.6))+level(uv+texel*vec2(2.1,-.6));
	float grain=hash(floor(UV*vec2(620.,LINES*3.))+vec2(3.,field*5.));
	// What is brighter than the chip can hold spills along its line. The two
	// far looks hardly move: with the noise in them, every edge crawled.
	float left=level(uv-texel*vec2(6.2+2.*grain,0.));
	float right=level(uv+texel*vec2(5.4+2.*grain,0.));
	float signal=.44*here+.28*beside;
	float wide=.16*here+.17*beside+.25*(left+right);
	signal=max(signal+.14*(signal-left),0.);	// A long cable rings behind an edge.
	// With the desk lamp out the gain goes up as far as it can, and most of what
	// it finds in the dark is itself.
	float dark=1.-smoothstep(.0,.6,room_power.x+.05*room_power.y);
	float burn=smoothstep(mix(.25,.60,dark),mix(.62,.95,dark),wide);
	float lum=pow(signal*mix(2.05,6.,dark),mix(1.28,1.05,dark))+burn*mix(1.1,.25,dark);
	lum=1.06*lum/pow(1.+lum*lum*lum,.3333);
	float snow=.6*hash(floor(UV*vec2(250.,LINES))+vec2(17.,3.)*field)+.4*grain-.5;
	lum+=.030+2.*snow*(.012+mix(.040,.075,dark)*(1.-smoothstep(0.,.55,lum)));
	vec2 title=(uv-TITLE.xy)/TITLE.zw;
	if(all(lessThan(abs(title-.5),vec2(.54)))) {
		// A black edge keeps the name readable over a notice.
		float caption=texture(osd,title).r;
		vec2 inset=texel*1.4/TITLE.zw;
		float key=max(caption,max(texture(osd,title-inset).r,texture(osd,title+inset).r));
		lum=max(.80*caption,lum*(1.-.78*key));
	}
	float beam=.5-.5*cos(UV.y*LINES*6.2831853);
	float near=1.-smoothstep(.32,.62,fwidth(UV.y)*LINES);
	lum*=1.-mix(.13,.27*beam,near)*(1.-.5*min(lum,1.));
	vec3 grime=texture(wear,UV*.9).rgb;
	lum+=.022*roll+.028*(grime.g-.5);
	// The bowed faceplate returns the room at the angle that it should. It
	// is a grey piece of glass with a greasy oval of dust once the set is off.
	float reach=sqrt(square);
	float feed=powered?turn_on*drive*(1.-.45*smoothstep(.40,.72,reach)):0.;
	vec3 phosphor=vec3(.86,1.,.95)*max(lum,0.)+vec3(.004,.012,.011);
	float dust=.4+.6*smoothstep(.31,.61,reach);
	vec3 pane=vec3(.034,.037,.036)*(1.+dust*(1.4*grime.g+.9*smoothstep(.44,.7,grime.b)));
	ROOM_SURFACE(pane,.09+.10*grime.r,0.,1.,room_linear(feed*phosphor)*1.35)
}
