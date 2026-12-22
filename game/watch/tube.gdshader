shader_type spatial;
render_mode fog_disabled;
#include "res://world/room_light.gdshaderinc"
uniform sampler2D video_feed : filter_linear, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform sampler2D osd : filter_linear, repeat_disable;
uniform bool powered=true;
uniform bool reduced=false;
uniform float drive=1.0;
uniform float frame_index=0.;
uniform float turn_on=1.;

float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float level(vec2 uv) {
	return dot(texture(video_feed,clamp(uv,vec2(.002),vec2(.998))).rgb,vec3(.24,.65,.11));
}
void fragment(){
	vec2 p=UV-.5;
	vec2 grid=vec2(597.,433.);
	float line=floor(UV.y*grid.y);
	// The phosphor texture remains, but the reduced setting locks tracking
	// and film noise to the glass while the return itself keeps moving.
	float field=reduced?0.:frame_index;
	float snow=hash(floor(UV*grid)+vec2(0.,field))*2.-1.;
	vec2 uv=p*(1.+.089*dot(p,p))+.5;
	float roll=reduced?0.:exp(-abs(fract(.00413*frame_index-uv.y+.33)-.8)*92.);
	if(!reduced) uv.x+=(hash(vec2(line,field))-.5)*.00141+.0032*roll;
	vec3 grime=texture(wear,UV*.9).rgb;
	float ramp=1.-smoothstep(.42,.742,length(p));
	vec2 texel=1./vec2(textureSize(video_feed,0));
	float signal=level(uv);
	float halo=(level(uv+texel*2.3)+level(uv-texel*2.3)+level(uv+vec2(texel.x,-texel.y)*3.)+level(uv+vec2(-texel.x,texel.y)*3.))*.25;
	float antenna=signal*.855+halo*.147+.064*halo*halo;
	// A one-line black key keeps the station ID readable over a notice.
	vec2 title=(uv-vec2(.732,.082))/vec2(.208,.066);
	float caption=texture(osd,title).r;
	vec2 inset=texel/vec2(.208,.066);
	float key=max(texture(osd,title-inset).r,texture(osd,title+inset).r);
	// A low black pedestal keeps the coat legible in the worker's
	// shadow. Compress highlights before the white station lettering.
	float lum=pow(max(0.,antenna),.84)*1.302;
	lum+=.088*(1.-smoothstep(.0,.433,lum));
	lum=max(.84*caption,lum*(1.-.79*key));
	float weave=.5+.5*cos(UV.y*3.14159*442.);
	float near=1.-smoothstep(.0023,.0063,fwidth(UV.y));
	lum*=mix(.952,1.-.142*weave,near);
	lum+=.017*snow+.022*roll+.028*(grime.g-.5);
	// The bowed faceplate returns the room at the angle that it should. It
	// is a grey piece of glass with a greasy oval of dust once the set is off.
	float feed=powered?turn_on*drive*ramp:0.;
	vec3 phosphor=vec3(.817,1.,.939)*max(lum,0.)+vec3(.004,.018,.017);
	float dust=.4+.6*smoothstep(.31,.61,length(p));
	vec3 pane=vec3(.034,.037,.036)*(1.+dust*(1.4*grime.g+.9*smoothstep(.44,.7,grime.b)));
	ROOM_SURFACE(pane,.09+.10*grime.r,0.,1.,room_linear(feed*phosphor)*1.35)
}
