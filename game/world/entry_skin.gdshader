shader_type spatial;
#include "res://world/room_shading.gdshaderinc"

uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pools : filter_linear_mipmap, repeat_disable;
uniform sampler2D runoff : filter_linear_mipmap, repeat_enable;
uniform vec4 storm = vec4(.85,.38,.0,1.);

void fragment() {
	// Both panels share the old paint's millimetre pitch. Only the
	// raised sheet carries a second set of coordinates for the zinc.
	vec2 uv = UV2 - vec2(1.,.0);
	float shoe = step(.5,UV2.x);
	vec4 paint = texture(surface,UV,-.32);
	vec3 zinc = texture(plate,uv).rgb;
	vec4 abrasions = texture(pools,UV*vec2(.939,.562)+vec2(.037,.284),-.43);
	vec4 beads = texture(runoff,UV*vec2(.378,1.574)+vec2(.158,.126),-.51);
	float y = room_position.y;
	float x = room_position.x;
	float edges = min(.505-abs(x),min(2.145-y,y));
	float return_shadow = smoothstep(.0,.061,edges);
	float latch = length((room_position.xy-vec2(.381,.994))*vec2(1.,.917));
	float hinge = min(abs(y-.361),min(abs(y-1.065),abs(y-1.927)));
	// The hinges sit at negative world X on this south-facing leaf.
	float seat = max(abs(x+.475)-.021,hinge-.068);
	float shade = (.681+.319*return_shadow)*(.61+.39*smoothstep(.056,.087,latch));
	shade *= .778+.222*smoothstep(.0,.023,seat);
	float inner = max(abs(x)-.414,abs(y-1.604)-.419);
	shade *= .624+.376*smoothstep(.0,.043,inner);
	// A band of grit beads around the bolt holes. Fresh scratches
	// break through rubbed paint underneath the handle and at boot height.
	float low = 1.-smoothstep(.197,.665,y);
	float high = exp(-7.2*abs(y-1.114))*(1.-smoothstep(.069,.396,abs(x-.311)));
	float damaged = (.614*low+.388*high+.17)*smoothstep(.573,.71,abrasions.b);
	float chips = smoothstep(.539,.733,paint.a+.247*damaged);
	float bare = smoothstep(.107,.321,abs(1.-2.*abrasions.r)+abs(1.-2.*abrasions.g));
	float scars = (.271+.729*bare)*damaged;
	float scuff = smoothstep(.115,.404,paint.r-paint.g+.291*chips+.17*scars);
	vec3 old = paint.rgb*(.86+.186*abrasions.b)+vec3(.077,.069,.052)*scars;
	old = mix(old,vec3(.309,.241,.164),.49*scuff);
	vec2 lip = min(uv,1.-uv)*vec2(.927,.208);
	float rim = 1.-smoothstep(.0,.0042,min(lip.x,lip.y));
	vec3 steel = zinc*(.834+.337*bare+.231*scuff)*vec3(1.05,.981,.856);
	steel += vec3(.079,.062,.048)*(scars+.441*rim);
	vec3 tint = mix(old,steel,shoe);
	// Rain blows against the inside of the sweep. Water beads here,
	// under the gasket and below the handle, clear of the wired glass.
	float height = .06+.119*storm.y;
	float wet = 1.-smoothstep(height,height+.215+.231*abrasions.b,y);
	float track = (1.-smoothstep(.039,.411,abs(y-1.137)))*smoothstep(.207,.468,abs(x));
	wet = clamp(wet+.67*track+.185*high,.0,1.)*(.339+.661*storm.x);
	// A few larger beads on the zinc scatter the blue threshold
	// light beyond the narrow specular return.
	float splash = abrasions.a*(.57+.64*bare);
	float drops = wet*max(splash,beads.b);
	float scratch = clamp(1.-paint.a+.46*scuff,.0,1.);
	vec3 grain = finish_normal(NORMAL,VERTEX,paint.rgb+vec3(.36*scars),.0014);
	vec3 face = normalize(mat3(INV_VIEW_MATRIX)*grain+vec3((beads.rg-.5)*wet*.36,.0));
	vec3 seen = normalize(room_position-CAMERA_POSITION_WORLD);
	vec3 reflected = reflect(seen,face);
	vec3 bulb = normalize(vec3(.632,1.863,7.075)-room_position);
	float lamp = max(.0,dot(reflected,bulb));
	float glimmer = (.13*pow(lamp,14.)+.4*pow(lamp,94.))*storm.w;
	vec3 blue = vec3(.239,.426,.582)*(.84+.39*storm.y+.72*storm.z);
	float seam = exp(-abs(y-.041)*12.54)*exp(-abs(x-.021)*4.75);
	float flecks = wet*(1.642*beads.a+.156*beads.b+.324*splash);
	float spread = exp(-abs(x+.036)*4.18-abs(y-.069)*5.932);
	float grit = max(.0,paint.a-.447)*(.067+.211*low);
	vec3 surface_light = vec3(.748,.354,.149)*glimmer*(.77+.43*scratch+scars);
	surface_light += blue*(seam*(.123+.697*flecks)+flecks*(.252+.228*seam));
	surface_light += vec3(.727,.343,.147)*flecks*(.113+.35*lamp)*storm.w;
	surface_light += shoe*rim*vec3(.114,.129,.148)*(.484+.421*bare);
	surface_light += blue*wet*spread*(.107+.165*splash+.108*bare+.272*beads.b);
	surface_light += vec3(.37,.284,.153)*grit*(.72+.38*storm.w);
	ALBEDO = tint*shade*(.827-.18*wet-.167*drops);
	EMISSION = tint*shade*(.046+.211*shoe)+surface_light;
	METALLIC = mix(.129,.304,shoe);
	ROUGHNESS = clamp(paint.a+.047+.114*shoe-.139*wet-.224*drops,.223,.84);
	SPECULAR = .247+.109*shoe+.133*drops;
	NORMAL = normalize(mat3(VIEW_MATRIX)*face);
}
