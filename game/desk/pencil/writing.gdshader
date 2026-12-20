shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

#include "res://desk/pores.gdshaderinc"
uniform sampler2D fibers : filter_linear_mipmap,repeat_enable;
uniform sampler2D marbling : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;
uniform int part = 0;
uniform bool lit = true;
uniform float pressure = 0.;
uniform vec3 direction = vec3(0.,0.,1.);
uniform float reach = .39;
uniform vec3 elbow = vec3(0.);
varying vec3 skin;
varying vec3 weights;
varying vec3 world;

vec3 rotate_about(vec3 p, vec3 axis, float sine, float cosine) {
	return p*cosine + cross(axis,p)*sine + axis*dot(axis,p)*(1.-cosine);
}

void vertex() {
	skin = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	weights = pow(abs(NORMAL),vec3(3.));
	weights /= max(.001,dot(weights,vec3(1.)));
	if (part<=1) {
		float squeeze = 1.-smoothstep(.032,.061,skin.x);
		vec3 barrel = normalize(vec3(.727,.647,.227));
		vec3 radial = VERTEX - barrel*dot(VERTEX,barrel);
		VERTEX -= radial*.032*squeeze*pressure;
	} else if (part<=4) {
		// The cuff starts at the wrist. The elbow aims the rest of the fabric.
		vec3 z = vec3(0.,0.,1.);
		float t = VERTEX.z;
		float u = clamp((t-.018)/.088,0.,1.);
		float alpha = u*u*(3.-2.*u);
		vec3 tangent = normalize(mix(z,direction,alpha));
		vec3 axis = cross(z,tangent);
		float s = length(axis);
		axis /= max(.00001,s);
		vec3 radial = rotate_about(vec3(VERTEX.xy,0.),axis,s,tangent.z);
		NORMAL = rotate_about(NORMAL,axis,s,tangent.z);
		float along = .088*u*u*u*(1.-.5*u)+max(0.,t-.106)*(reach-.106)/.284;
		float curve = clamp((t-.062)/.328,0.,1.);
		float bend = sin(curve*PI);
		radial *= 1.+.16*bend;
		VERTEX = z*min(.062,t-.088*u*u*u*(1.-.5*u)) + direction*along + radial + elbow*bend;
	}
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	// Limit the slope of a subpixel pore at grazing angles.
	vec3 tangent=gradient/max(abs(det),.000000001);
	return normalize(n-tangent*inversesqrt(1.+3.25*dot(tangent,tangent)));
}

// Microscopic marks are attached to the skin. Triplanar coverage lets
// them track the hand through the roll of the wrist and over each knuckle.
vec3 pores_and_hair(vec3 q) {
	return texture(dermis,q.xy).rgb*weights.z+
		texture(dermis,q.xz).rgb*weights.y+
		texture(dermis,q.zy).rgb*weights.x;
}

vec3 skin_furrows(vec3 q) {
	return texture(marbling,q.xy).rgb*weights.z+
		texture(marbling,q.xz).rgb*weights.y+
		texture(marbling,q.zy).rgb*weights.x;
}

vec3 grain(vec3 q) {
	return texture(fibers,q.xy).rgb*weights.z+
		texture(fibers,q.xz).rgb*weights.y+
		texture(fibers,q.yz).rgb*weights.x;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (part<=1) {
		vec4 micro=dermal_relief(skin,weights);
		vec3 slope = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*micro.xyz*(part==1?.062:.371);
		NORMAL = dry_normal(NORMAL,slope);
		vec3 tile = vec3(micro.w);
		vec3 broad = grain(skin*11.)-.5;
		vec3 dermal = pores_and_hair(skin*15.6);
		vec3 oil = skin_furrows(skin*16.12)-.5;
		float heel = smoothstep(.064,.123,skin.x);
		float on_top = smoothstep(.012,.06,skin.y) * smoothstep(.017,.062,skin.x);
		float edge_fold = smoothstep(.006,.029,skin.y);
		float underside = 1.-edge_fold;
		// Finger pads are finer than the back of the hand. Leave
		// ridges on the knuckle and only a little grain above each nail.
		float back=smoothstep(.055,.095,skin.x)*smoothstep(.018,.049,skin.y);
		float dry = part==0?mix(.635,.95,back):.09;
		float pores = tile.r;
		float hair = smoothstep(.041,.132,skin.x) * dermal.g;
		float line = dermal.r;
		float ridges = .64*sin(43.*UV.x+.69*UV.y)+.41*sin(73.*UV.x+1.29*UV.y);
		float crest = smoothstep(.79,.91,UV.y)*(1.-smoothstep(.94,1.,abs(UV.x)));
		vec3 tint = vec3(.959,.982,.987);
		vec3 detail = tile.b*vec3(.021,.019,.018)+vec3(.035*pores);
		// Finer and cooler on the high points. The skin hollows remain
		// warm from the paper. A separate layer runs along each nail bed.
		float warm = broad.b*.102-broad.r*.058;
		detail += vec3(.066,.062,.057)*oil.r + vec3(.036,.019,.016)*oil.g + vec3(.061,.048,.042)*broad.b + vec3(.011,-.065,-.09)*warm;
		float height = (.000021*pores+.000061*broad.r+.000097*hair-.000118*line+.00015*oil.r)*dry;
		if (part==1) { height+=ridges*.000010; }

		float curved=skin.x+.146*(skin.y-.034)+19.*pow(abs(skin.y-.035),2.)+.00031*sin(674.*skin.z+146.*skin.y)+.00043*sin(621.*skin.y+131.*skin.x);
		float thumb_mask=smoothstep(.014,.025,skin.z)*(1.-smoothstep(.012,.017,abs(skin.y-.037)));
		float knuckle=0.;
		float roll=0.;
		for (int i=0; i<6; i++) {
			float off=curved-.041-float(i)*.00243-.00119*sin(356.*skin.y+float(i))+.00041*sin(float(i)*1.716);
			float a=abs(off)/.00051;
			float b=abs(off-.00074)/.00077;
			float hold=max(.06,.89-abs(float(i)-2.)*.25)*(.79+.31*sin(248.*skin.y+float(i)+54.*skin.z));
			knuckle+=hold*exp(-a*a);
			roll+=hold*exp(-b*b);
		}
		knuckle*=thumb_mask;
		// Fine lines diverge on the underside of the flexed thumb and
		// collect in the saddle below the writing finger.
		float hi = smoothstep(.025,.054,skin.z);
		float valley=0.;
		for (int i=0; i<5; i++) {
			float c=skin.x-.065-float(i)*.0037+(skin.y-.02)*.81-27.*pow(abs(skin.y-.025),2.);
			c+=.00027*sin(809.*skin.z+float(i)*1.3)+.00038*sin(513.*skin.y-.93*float(i));
			float bound=(skin.y-.023+float(i)*.0018)/.0084;
			valley+=exp(-c*c/.00000039-bound*bound)*(.97-.123*float(i));
		}
		knuckle+=.93*valley*hi;
		// Press lines sit across the inside of the proximal knuckle.
		float pad=skin.x-.058+.44*(skin.y-.069)+10.*pow(abs(skin.y-.068),2.);
		float pinch=0.;
		for (int j=0;j<4;j++) {
			float a=pad-.007*float(j)+.00095*sin(skin.z*247.+float(j))-.0024*cos(skin.y*181.-float(j));
			float w=(skin.y-.072)/.0127;
			pinch+=exp(-a*a/.0000024-w*w)*(1.-smoothstep(.014,.029,skin.z));
		}
		knuckle+=.61*pinch;
		roll*=thumb_mask;
		float rim_strip=smoothstep(.016,.025,skin.z)*(1.-smoothstep(.012,.017,abs(skin.y-.045)));
		float blanch = (1.-smoothstep(.032,.062,skin.x))*pressure;
		NORMAL = relief(NORMAL,VERTEX,height+(.000146*roll-.000145*knuckle)*dry);
		ALBEDO = base*tint*.805+detail*(.144+.5*dry)+blanch*vec3(.023,.035,.026);
		ALBEDO *= 1.-dry*(.365*hair+.156*line+.142*knuckle-.11*roll);
		ALBEDO *= 1.-dry*.175*underside;
		ALBEDO += vec3(.016,.022,.026)*on_top;
		// Warm compression at the thumb web and cool skin above each joint.
		float hill = smoothstep(.027,.052,skin.z)*smoothstep(.027,.077,skin.x);
		ALBEDO += vec3(.056,.013,.002)*max(0.,.82-hill)*smoothstep(.020,.039,skin.y);
		ALBEDO -= vec3(.024,.012,.003)*heel*hill;
		vec3 lamp_dir=normalize(vec3(.485,1.1032,-.149)-world);
		float facing=max(0.,dot(mat3(INV_VIEW_MATRIX)*NORMAL,lamp_dir));
		float warm_edge=smoothstep(.32,.89,facing);
		ALBEDO*=mix(vec3(1.035,1.011,1.0),vec3(.631,.644,.702),warm_edge);
		ALBEDO-=vec3(.048,.024,.018)*dry*line;
		ALBEDO*=1.+.121*oil.r;
		// Drier ridges along the upper folds get a narrow reflected
		// edge. The orange lamp never lights the inside of the bend.
		float bend=exp(-dot((skin.xy-vec2(.049,.068))/vec2(.023,.009),(skin.xy-vec2(.049,.068))/vec2(.023,.009)));
		ALBEDO*=1.-.241*bend*max(.0,pinch);
		ALBEDO+=vec3(.019,.018,.021)*bend*oil.g;
		// A bow of compressed skin around the first thumb joint.
		float groove=0.;
		float ridge_lip=0.;
		for(int i=0;i<3;i++){
			float arc=skin.x-.041-float(i)*.00376+.38*(skin.y-.036)+.00053*sin(342.*skin.y+float(i)*1.03)+.00014*sin(1090.*skin.z+float(i));
			float fade_curve=clamp(1.-abs(skin.y-.039)*56.,.0,1.);
			groove+=exp(-arc*arc/.000000375)*fade_curve;
			float rim=arc+.00115;
			ridge_lip+=exp(-rim*rim/.00000085)*fade_curve;
		}
		ALBEDO*=1.+(.069*ridge_lip-.134*groove)*smoothstep(.026,.032,skin.z);
		float band=clamp(.67*oil.g+.124*pores+.36*oil.r,-.30,.30);
		ALBEDO+=vec3(.054,.068,.066)*band*edge_fold;
		ALBEDO-=vec3(.015,.009,.007)*max(.0,back)*clamp(2.*hair,0.,1.);
		ALBEDO*=mix(vec3(1.014,1.04,1.065),vec3(.99,.99,1.),back);
		float mcp=length((skin-vec3(.074,.039,.058))/vec3(.012,.009,.011));
		ALBEDO+=exp(-mcp*mcp)*vec3(.011,-.009,-.017);
		if (part==1) {
			ALBEDO = mix(ALBEDO,vec3(.857,.701,.575),.34*crest) + ridges*.008;
			float side = smoothstep(.44,.987,abs(UV.x));
			float bed = (1.-smoothstep(.0,.39,UV.y))*(1.-side);
			ALBEDO *= 1.-.126*side;
			ALBEDO += vec3(.05,.04,.037)*(1.-side);
			ALBEDO += vec3(.047,.034,.031)*bed;
		}
		float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		if (part==1) { ALBEDO*=mix(.48,.932,edge_fold); }
		EMISSION = ALBEDO*vec3(.101,.086,.072)*(1.+.48*edge);
		if (lit) {
			vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			vec3 light = normalize(vec3(.485,1.1032,-.149)-world);
			float gloss = max(.0,dot(ray,light));
			float surface = max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,light));
			vec3 bounce = normalize(vec3(.51,.95,.24));
			float bounce_spec = max(.0,dot(ray,bounce));
			// A cool rim of overhead spill breaks along the top knuckles.
			vec3 fill = normalize(vec3(-.42,.892,-.49));
			float glint = pow(max(.0,dot(ray,fill)),15.);
			EMISSION += vec3(.069,.081,.085)*glint*(.89+pores);
			float grain_mask = clamp(.81+1.37*oil.b+.42*broad.r-line*1.13+.65*pores,.06,1.67)*mix(.19,1.,edge_fold);
			float sheen = (.035*pow(bounce_spec,23.)+.096*pow(bounce_spec,38.))*grain_mask;
			float span=dot(ray,normalize(vec3(.58,.715,.21)));
			float catchlight=pow(max(.0,span),4.);
			sheen+=.057*catchlight*grain_mask*max(0.,1.+oil.r*2.1+pores*1.1);
			sheen+=.03*rim_strip*max(0.,1.+oil.r);
			// A broad, weak reflection from the paper breaks over the pads.
			float reflection=pow(max(.0,dot(ray,normalize(vec3(.68,-.24,.682)))),5.);
			sheen+=.044*grain_mask*reflection;
			float rim=pow(max(.0,dot(ray,normalize(vec3(.41,.75,-.35)))),23.);
			sheen+=.052*rim*grain_mask;
			float ridge=clamp(.49+1.66*oil.b+oil.r*.98+.47*pores,.0,1.45);
			float high=pow(max(.0,dot(ray,normalize(vec3(.56,.78,-.27)))),6.);
			sheen+=.158*high*ridge*back*(.53+surface);
			if (part==1){sheen+=.041*grain_mask*edge_fold;}
			// Wide glancing daylight from the window bank, and transmitted
			// light at the pads as they bend down against the barrel.
			vec3 sky=normalize(vec3(-.43,.414,-.85));
			float sky_edge=pow(max(0.,dot(sky,ray)),14.);
			float subsurface=max(.0,dot(-(mat3(INV_VIEW_MATRIX)*NORMAL),light));
			EMISSION += vec3(.092,.103,.132)*sky_edge*grain_mask;
			EMISSION += vec3(.024,.012,.007)*subsurface*(1.-back);
			EMISSION += vec3(1.,.888,.759)*sheen;
			EMISSION += vec3(.745,.668,.625)*((.023*pow(gloss,18.)+.055*pow(gloss,77.))*grain_mask+.048*surface);
			EMISSION += ALBEDO*vec3(.173,.168,.157);
		}
		SPECULAR = (part==0?.218:.321)*mix(.21,1.,edge_fold);
		ROUGHNESS = part==0?clamp(.542+.129*pores+.091*line-.155*oil.b,.432,.706):.418+.061*pores;
	} else if (part==5) {
		// Most of the lacquer is gone on the ridges, leaving dull wood
		// between thin patches of polished red and the two brass bands.
		vec3 tile = grain(skin*46.)-.5;
		vec3 broad = grain(skin*15.)-.5;
		vec3 along = normalize(vec3(.727,.647,.227));
		vec3 across = normalize(cross(along,vec3(0.,0.,1.)));
		vec2 radial = vec2(dot(skin,across),dot(skin,cross(across,along)));
		float phi = atan(radial.y,radial.x+1e-8);
		float peak = smoothstep(.47,.925,cos(phi*6.));
		float worn = smoothstep(.106,.215,UV.x);
		float endgrain = smoothstep(.995,.999,UV.x);
		float scuff = texture(dermis,vec2(dot(skin,along)*18.,radial.x*66.)).b;
		float score = smoothstep(.179,.487,.67*tile.b+.53*broad.r+.19*peak+scuff);
		float chip = max(scuff*.91,score);
		float paint = step(.098,UV.x);
		vec3 maple = vec3(.74,.496,.331);
		// Bare cedar and pigment interrupt the gold lines at the butt.
		float wear = worn*chip*(1.-endgrain);
		float along_edge=smoothstep(.0032,.00384,length(radial)+tile.r*.00031);
		ALBEDO = mix(base*vec3(.652,.85,.91)*(1.+.41*tile.b+.22*broad.b),maple,.94*wear);
		ALBEDO+=vec3(.101,.089,.078)*peak*worn;
		ALBEDO+=vec3(.056,.029,.03)*smoothstep(.7,.956,scuff)*worn;
		ALBEDO+=vec3(.055,.028,.016)*(1.-paint)*step(.039,UV.x);
		vec3 cross_section=mix(vec3(.395,.124,.087),vec3(.616,.354,.245),along_edge*.76);
		ALBEDO=mix(ALBEDO,cross_section*(1.+.54*tile.b+.47*broad.r),endgrain);
		NORMAL = relief(NORMAL,VERTEX,tile.r*.000073-.00016*wear);
		ROUGHNESS = mix(.368,.82,clamp(wear+.26*(1.-paint)+endgrain,0.,1.));
		float gloss_cosine = max(.0,dot(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL),normalize(vec3(.51,.95,.24))));
		float clearcoat = (.132*pow(gloss_cosine,14.)+.265*pow(gloss_cosine,56.))*(1.-wear)*(1.-endgrain);
		EMISSION = lit?ALBEDO*.26 + vec3(1.,.823,.714)*clearcoat:vec3(0.);
		SPECULAR = .39-.25*endgrain;
	} else {
		bool thread=UV.x<-.5;
		vec2 weave_uv=thread ? skin.xz*39. : UV;
		vec3 tex=texture(fibers,weave_uv*1.81).rgb-.5;
		vec3 tuft=texture(fibers,vec2(weave_uv.x-weave_uv.y,weave_uv.x+weave_uv.y)*1.92).rgb-.5;
		float weave=tex.g+.39*tuft.g+.19*tuft.b;
		// Seven repeats around the arm. The bias of the yarn in the
		// warm and dark bands is reversed. The outside edge is rubbed away.
		vec2 block=abs(fract(UV+vec2(.431,.316))-.5);
		float warp=smoothstep(.143,.156,block.x);
		float weft=smoothstep(.163,.174,block.y);
		float line=1.-smoothstep(.023,.042,min(abs(block.x-.326),abs(block.y-.327)));
		float stripe=1.-smoothstep(.009,.025,min(abs(block.x-.411),abs(block.y-.412)));
		float lock=1.-smoothstep(.011,.021,min(abs(block.x-.094),abs(block.y-.094)));
		vec3 ground=mix(vec3(.356,.413,.461),vec3(1.242,1.213,1.121),.51*(warp+weft));
		vec3 plaid=base*ground;
		plaid=mix(plaid,plaid*vec3(1.067,1.031,.937)+vec3(.059,.042,.012),.61*line);
		plaid+=base*vec3(.461,.397,.276)*stripe;
		plaid*=1.-.39*lock;
		float nap=clamp(weave*1.7+tex.b*.19+tuft.r*.29,-.29,.73);
		float edge=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
		vec3 wool=(part==2 || thread)?base:plaid;
		NORMAL=relief(NORMAL,VERTEX,weave*(thread?.000025:.00021));
		ALBEDO=wool*(1.+nap);
		EMISSION=wool*(lit?.204:.069);
		if (lit) {
			float facing=max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,normalize(vec3(.54,.48,-.55))));
			float rim=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
			float cake=.81+1.277*weave+.154*tuft.g;
			EMISSION+=vec3(.094,.081,.067)*(facing+.58*rim)*cake;
			EMISSION+=wool*(thread?.206:.063);
		}
		ROUGHNESS = .88;
		SPECULAR = .19;
	}
}
