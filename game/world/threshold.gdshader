shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://storm/rain.gdshaderinc"
#include "res://storm/gust.gdshaderinc"

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D runoff : repeat_enable, filter_linear_mipmap;
uniform sampler2D traces : repeat_enable, filter_linear_mipmap;
uniform sampler2D impression : repeat_disable, filter_linear_mipmap;
uniform vec4 contact = vec4(0.); // shape, pressure, water displaced, retreat
uniform vec4 storm = vec4(.85,.38,0.,1.); // weather, flood, sky, cage
uniform float water_time = -1.;
varying vec3 point;

void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float blur(vec2 p,vec2 size,float width) {
	return 1.-smoothstep(.97-width,1.+width,length(p/size));
}

void fragment() {
	vec2 size=vec2(.782,.784);
	vec2 m=(UV-.5)*size;
	vec3 transmission=normalize(point-CAMERA_POSITION_WORLD);
	vec2 through=clamp(-transmission.xy/max(.22,transmission.z),vec2(-1.9),vec2(1.9));
	float seconds=water_time<.0 ? TIME : water_time;
	float t=runoff_phase(seconds);
	float wind=squall(seconds-.63,point.xz);
	float wetness=.496+.414*storm.x+.139*wind;
	float noise=texture(weather,m*.874).r;
	vec4 fine=texture(weather,m*3.15+vec2(.124,.774));
	vec4 beads=texture(runoff,m*vec2(.51,.742)+.5,-.48);
	vec4 loose=texture(traces,m*vec2(1.12,.76)-vec2(.133+(wind-.5)*m.y*.013,.159*t),-.29);
	vec4 mist=texture(runoff,m*vec2(1.37,2.31)+vec2(.674,.131),-.23);
	vec4 trail=rivulet(m+vec2(.61,.394),t,noise);
	vec2 slope=beads.rg-.502+(loose.rg-.502+trail.rg)*wetness;
	float drop=max(beads.b,max(loose.a,trail.b)*wetness);
	float glint=max(beads.a,max(loose.b,trail.a)*wetness);
	// Wired glass. A soft shadow and the wire itself are at different
	// depths in the pane. Fine lines fade at distance instead of aliasing.
	vec2 grid=(m+through*.0043+vec2(.0027,.0065)+slope*.0025)*vec2(42.4,41.8);
	vec2 edge=max(fwidth(grid)*.74,vec2(.017));
	vec2 lines=abs(fract(grid)-.5);
	vec2 wire=(1.-smoothstep(vec2(.0),edge+.014,lines))*min(vec2(1.),.054/edge);
	float mesh=max(wire.x,wire.y);
	float woven=min(wire.x,wire.y);
	// Pressure displaces only the outer film. The transmission image
	// behind it retains its own parallax under a moving flashlight.
	vec2 fixed_hand=m-vec2(-.211,.064);
	float gap=1.-contact.y;
	vec2 knuckle=fixed_hand+through*(.008+.066*gap);
	knuckle+=vec2(.018,-.02)*gap+vec2(.029,-.073)*contact.w;
	knuckle.x+=.039*knuckle.y;
	vec2 hand_uv=.5+knuckle/vec2(.35,.425);
	vec4 skin=texture(impression,clamp(hand_uv,vec2(.001),vec2(.999)));
	float inside=blur(hand_uv-.5,vec2(.477,.507),.055);
	vec4 stain=texture(impression,.5+fixed_hand/vec2(.35,.425));
	float hold=stain.g*contact.z;
	float force=skin.g*contact.y*inside;
	float rim=skin.a*inside*contact.y;
	float lens=1.-.94*max(force,hold);
	// The canopy light catches in the mist behind the wire. The visible
	// mass is a changing penumbra, with no face or marks behind the glass.
	vec2 p=m+slope*(.027*lens)+through*.073;
	vec2 body=p+through*(.079+.083*contact.w)+vec2(.088*(1.-contact.x),.039*(1.-contact.x));
	body+=vec2(fine.g-.5,noise-.5)*.026;
	vec2 outline=body-vec2(.078,-.131);
	outline.x+=.165*outline.y;
	outline.x*=1.+.127*smoothstep(.002,.112,outline.y);
	float head=blur(outline,vec2(.096,.128),.324);
	float collar=blur(body-vec2(.068,.007),vec2(.088,.126),.369);
	float nape=blur(body-vec2(.081,-.055),vec2(.107,.057),.457);
	vec2 mantle=body-vec2(.054,.252);
	mantle.y-=mantle.x*.086;
	float shoulders=blur(mantle,vec2(.268,.227),.212);
	vec2 arm=p+through*.017-vec2(-.253,.272)+vec2(.017,-.02)*gap+vec2(.029,-.073)*contact.w;
	arm.x-=.14*arm.y;
	float cuff=blur(arm,vec2(.061,.116),.18);
	float sleeve=max(cuff,blur(body-vec2(-.183,.362),vec2(.146,.131),.258));
	float penumbra=max(max(max(head,nape),collar),max(shoulders,sleeve))*contact.x;
	vec2 sky=p+through*.192;
	float cloud=.348*noise+.173*fine.b+.216*texture(weather,sky*.613+vec2(.127,.585)).g;
	float skylight=exp(-length((sky-vec2(.104,-.182))*vec2(2.16,2.74)));
	float cold=(.59+.51*cloud+skylight*.76-.155*UV.y)*(1.+storm.z*.92);
	vec3 scatter=mix(vec3(.119,.183,.239),vec3(.311,.453,.545),skylight);
	vec3 light=scatter*cold*(.86+.16*storm.x);
	float canopy=exp(-length((sky-vec2(.173,-.294))*vec2(10.,15.)));
	float cloud_break=exp(-abs(sky.x-sky.y*.76-.391+.054*(noise-.5))*35.);
	light+=vec3(.26,.334,.414)*(canopy*.714+cloud_break*(.19+.23*storm.z));
	light*=1.-penumbra*.784;
	float palm=mix(skin.b,smoothstep(.448,.527,skin.r),.25+.75*contact.y);
	float released=contact.w*(1.-contact.y);
	palm*=inside*contact.x*(1.-released);
	light*=1.-.87*palm*(1.-.72*cuff);
	// The rolled wire and a stippled skin of fine drops sit on the
	// inside face. They stay put when the outer film is disturbed.
	light*=1.-.278*mesh-.082*woven;
	float skin_glint=.43*mist.a+.086*mist.b;
	light+=vec3(.253,.336,.415)*skin_glint*(.81+.66*skylight);
	light*=1.-.24*mist.b;
	light*=1.-.44*drop*lens;
	light+=vec3(.076,.122,.134)*(hold*(1.-force)*.7+.19*rim);
	light+=vec3(.341,.445,.511)*(glint*lens*1.56+.174*drop*lens+.294*rim);
	vec3 from_lamp=normalize(vec3(.632,1.863,7.075)-point);
	float angle=length(transmission*vec3(1.,1.,-1.)-from_lamp);
	light+=vec3(.46,.137,.026)*exp(-12.7*angle)*storm.w;
	light+=vec3(.243,.089,.033)*exp(-5.26*angle)*storm.w*(.04+.917*glint+skin_glint);
	vec2 margin=(.5-abs(UV-.5))*size;
	float frame=smoothstep(.0,.046,min(margin.x,margin.y));
	light*=mix(.322,1.,frame);
	// The mirrored eye below the wet floor needs the real strength of the
	// sky, not what the film can show of it.
	if (CAMERA_POSITION_WORLD.y<0.) light*=1.+3.*smoothstep(.08,.6,light.b);
	EMISSION=light;
	ALBEDO=vec3(.036,.044,.048);
	ROUGHNESS=.365-.244*drop*lens;
	SPECULAR=.23;
	NORMAL=normalize(NORMAL+vec3(slope*.47*lens,.0));
}
