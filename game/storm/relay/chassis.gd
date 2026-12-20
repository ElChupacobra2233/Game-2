extends "res://storm/batch.gd"
## Medium-duty chassis shared by Hugo’s farm truck and district bus 07.
## +X is the direction of travel, +Z the curb side. Built into each car's
## existing wet material batch to avoid additional draws in the camera view.

const BLACK := Color("141717")
const SEAL := Color("262828")
const IRON := Color("353a37")
const STEEL := Color("92988e")
const GLASS := Color("182630")
const SILVER := Color("ccd2c9")
const MARKER := Color("e48e2b")
const LENS := Color("f1e9bb")

func wheel(x: float, r: float, offset: float, paint: Color, arch: bool) -> void:
	for side in [-1.,1.]:
		var outer := Vector3(x,r+.032,side*offset)
		var outward: Vector3 = side*Vector3.BACK
		var rim := outer+outward*.029
		rod(outer-outward*.35,outer,r,BLACK,18)
		rod(outer,rim,r*.919,SEAL,18,r*.824)
		rod(rim,rim+outward*.019,r*.579,STEEL,16)
		rod(rim+outward*.02,rim+outward*.047,r*.507,IRON,16)
		rod(rim+outward*.05,rim+outward*.11,r*.218,STEEL,10)
		if side>.0:
			for j in 6:
				var t := j*TAU/6.
				box(rim+outward*.056+Vector3(cos(t),sin(t),.0)*r*.359,Vector3.ONE*.039,SILVER)
		var wing := outer+outward*.019
		box(wing+Vector3(-r-.111,-.102,-side*.166),Vector3(.039,.428,.44),BLACK,Basis(Vector3.BACK,-.126))
		if arch:
			var edge := wing+Vector3.RIGHT*(r+.049)
			for i in range(1,13):
				var a := i*PI/12.
				var next := wing+Vector3(cos(a),sin(a),.0)*(r+.049)
				bar(edge-outward*.112,next-outward*.112,.126,paint,.341)
				bar(edge+outward*.061,next+outward*.061,.043,IRON)
				edge = next

func bonnet(back: float, front: float, axle: float, radius: float, width: float, paint: Color) -> void:
	# Long engine cover with a pressed centre rib, rolled shoulders and
	# separate fender pods. An open wheel well interrupts the side panel.
	var span := front-back
	var center := (front+back)*.5
	box(Vector3(center,1.043,.0),Vector3(span,.938,1.53),IRON)
	box(Vector3(center,1.302,.0),Vector3(span,.562,width*2.-.103),paint)
	box(Vector3(center,1.579,.0),Vector3(span,.214,1.403),paint,Basis(Vector3.BACK,-.064))
	box(Vector3(center,1.679,.0),Vector3(span,.071,.146),paint,Basis(Vector3.BACK,-.064))
	var cheek_start := axle+radius+.018
	var cheek := front-cheek_start
	for sign in [-1.,1.]:
		var fender: float = width*sign
		bar(Vector3(back,1.705,.652*sign),Vector3(front,1.617,.652*sign),.086,paint,.134)
		bar(Vector3(back,1.686,.744*sign),Vector3(front,1.581,.744*sign),.038,IRON)
		box(Vector3(center,1.239,fender*.922),Vector3(span,.392,.216),paint)
		if cheek>.0:
			box(Vector3(front-cheek*.5,.978,.869*fender),Vector3(cheek,.423,.302),paint)
		var lamp := Vector3(front,1.237,fender*.837)
		box(lamp,Vector3(.088,.393,.376),SEAL)
		box(lamp+Vector3.RIGHT*.065,Vector3(.064,.255,.344),STEEL)
		box(lamp+Vector3.RIGHT*.102,Vector3(.038,.204,.258),LENS)
		box(lamp+Vector3(.074,-.174,.0),Vector3(.052,.071,.207),MARKER)
		box(Vector3(front-.112,1.413,fender),Vector3(.156,.083,.067),MARKER)
		for i in 5:
			box(Vector3(back+.091+i*.058,1.526,.818*sign),Vector3(.027,.111,.071),IRON)
	var nose := Vector3(front+.034,1.225,.0)
	box(nose,Vector3(.147,.83,1.396),STEEL)
	box(nose+Vector3.RIGHT*.075,Vector3(.059,.722,1.268),BLACK)
	for i in 7:
		box(nose+Vector3(.109,-.299+.099*i,.0),Vector3(.037,.029,1.291),STEEL)
	box(nose+Vector3.RIGHT*.116,Vector3(.027,.713,.058),STEEL)
	box(nose+Vector3.RIGHT*.147,Vector3(.031,.101,.149),LENS)
	box(Vector3(front+.15,.679,.0),Vector3(.192,.292,2.*width+.131),SEAL)
	box(Vector3(front+.25,.704,.0),Vector3(.051,.107,2.*width+.137),STEEL)
	box(Vector3(front+.282,.661,.139),Vector3(.037,.184,.337),LENS)
	wheel(axle,radius,width,paint,true)

func mirrors(p: Vector3, extended: bool) -> void:
	for side in [-1.,1.]:
		var hinge := Vector3(p.x,p.y,p.z*side)
		var frame := hinge+Vector3(.282,.064,side*.344)
		for s in [-1.,1.]:
			bar(hinge+Vector3.UP*.167*s,frame+Vector3.UP*.188*s,.029,SEAL)
		box(frame,Vector3(.102,.451,.192),BLACK,Basis(Vector3.UP,-.376*side))
		box(frame+Vector3.RIGHT*.039,Vector3(.079,.398,.164),IRON,Basis(Vector3.UP,-.376*side))
		if extended:
			bar(frame,frame-Vector3.UP*.376,.043,SEAL)
			rod(frame+Vector3(.0,-.361,.0),frame+Vector3(.061,-.361,.0),.107,SEAL,10)

func farm(paint: Color) -> void:
	# Curb-side door, roof marker lamps and the sun visor over the steep
	# windscreen. A steel guard keeps orchard crates out of the cab.
	box(Vector3(1.754,1.296,.0),Vector3(1.338,1.118,1.934),paint)
	box(Vector3(1.754,1.718,.0),Vector3(1.392,.136,2.042),paint)
	box(Vector3(1.643,2.092,.0),Vector3(1.102,.648,1.817),GLASS)
	box(Vector3(1.693,2.467,.0),Vector3(1.23,.092,1.91),paint)
	box(Vector3(1.693,2.513,.0),Vector3(1.154,.052,1.812),paint)
	box(Vector3(1.693,2.431,.0),Vector3(1.29,.034,1.977),STEEL)
	var top := Vector3(2.214,2.426,.0)
	var base := Vector3(2.456,1.724,.0)
	bar(top,base,.084,GLASS,1.828)
	bar(top,top+Vector3(.297,-.093,.0),.066,IRON,1.903)
	var bracket := Vector3(.924,.0,.0)
	for side in [-1.,1.]:
		var edge := Vector3(.0,.0,.901*side)
		var sill := Vector3(.0,.0,.979*side)
		bar(top+edge,base+edge,.113,paint)
		bar(Vector3(1.148,2.44,.0)+edge,Vector3(1.195,1.741,.0)+edge,.156,paint)
		bar(Vector3(2.093,2.439,.0)+edge,Vector3(2.116,1.742,.0)+edge,.045,IRON)
		bar(top+edge,Vector3(1.113,2.415,.0)+edge,.084,paint)
		var a := base+Vector3(.051,.069,.04)+edge*.59
		bar(a,a+Vector3(-.128,.403,-.282*side),.034,BLACK)
		box(Vector3(1.739,1.589,.0)+sill,Vector3(1.298,.061,.043),STEEL)
		box(Vector3(1.712,1.174,.0)+sill,Vector3(1.279,.073,.043),Color("bfa874"))
		box(Vector3(1.302,1.446,.0)+sill,Vector3(.229,.071,.046),BLACK)
		box(Vector3(1.282,1.464,.0)+sill,Vector3(.152,.022,.068),SILVER)
		for x in [1.126,2.021]:
			box(Vector3(x,1.219,.0)+sill,Vector3(.027,.764,.021),IRON)
		box(Vector3(1.446,.629,1.032*side),Vector3(.75,.124,.394),IRON)
		box(Vector3(1.446,.669,1.102*side),Vector3(.746,.051,.296),STEEL)
		box(Vector3(1.459,.441,1.087*side),Vector3(.718,.071,.234),STEEL)
		box(bracket+Vector3(.0,1.596,1.034*side),Vector3(.104,1.438,.086),IRON)
		for x in [-.071,-1.021]:
			box(Vector3(x,.608,.963*side),Vector3(.075,.629,.098),IRON)
		rod(Vector3(-1.465,.624,.827*side),Vector3(.66,.624,.827*side),.257,STEEL,10)
		for x in [-1.204,.393]:
			rod(Vector3(x,.624,.827*side),Vector3(x+.07,.624,.827*side),.273,SEAL,10)
	for z in [-.79,-.301,.0,.301,.79]:
		box(Vector3(2.114,2.561,z),Vector3(.218,.074,.094),MARKER)
	for j in 6:
		box(bracket+Vector3(.0,1.642+j*.119,.0),Vector3(.066,.043,2.139),IRON)
	wheel(-2.193,.476,1.129,paint,false)
	bonnet(2.067,3.339,2.562,.471,1.132,paint)
	mirrors(Vector3(2.013,1.972,.951),false)

func school(paint: Color) -> void:
	# Rounded roof panels, paired escape hatches, emergency lenses, split
	# windshield and the folding door over the curb-side step well.
	var shell := Vector3(-.592,1.176,.0)
	box(shell,Vector3(8.617,1.168,2.364),paint)
	box(Vector3(-.623,.604,.0),Vector3(8.649,.266,2.377),IRON)
	box(Vector3(-.29,.487,.0),Vector3(9.36,.319,1.712),BLACK)
	box(Vector3(-.652,2.195,.0),Vector3(8.408,.967,2.324),GLASS)
	box(Vector3(-.615,2.845,.0),Vector3(8.562,.436,2.379),paint)
	box(Vector3(-.591,3.114,.0),Vector3(8.459,.159,2.138),paint)
	box(Vector3(-.63,3.199,.0),Vector3(8.343,.091,1.666),paint)
	for x in [-2.269,.952]:
		box(Vector3(x,3.25,.0),Vector3(.861,.078,.761),IRON)
		box(Vector3(x,3.298,.0),Vector3(.757,.036,.653),STEEL)
		box(Vector3(x,3.356,.0),Vector3(.084,.081,.327),IRON)
	var top := Vector3(3.539,2.688,.0)
	var base := Vector3(3.823,1.701,.0)
	bar(top,base,.111,GLASS,2.293)
	bar(top+Vector3.RIGHT*.058,base+Vector3.RIGHT*.06,.054,SEAL,.046)
	for s in [-1.,1.]:
		var edge := Vector3(.0,.0,1.134*s)
		bar(top+edge,base+edge,.111,paint)
		var wiping := base+Vector3(.082,.0,.638*s)
		bar(wiping,wiping+Vector3(-.156,.682,-.35*s),.031,BLACK)
		for j in range(11):
			box(Vector3(-4.811+j*.817,2.198,1.164*s),Vector3(.095,1.12,.091),paint)
		for h in [.796,1.043,1.657,2.198,2.72]:
			box(Vector3(-.577,h,1.197*s),Vector3(8.573,.076,.043),BLACK)
		box(Vector3(-.601,2.782,1.187*s),Vector3(8.612,.038,.044),STEEL)
		box(Vector3(-.588,3.076,1.092*s),Vector3(8.516,.177,.124),paint,Basis(Vector3.RIGHT,.61*s))
		for k in 2:
			var beam := Vector3(3.701,2.896,(.902+.195*k)*s)
			rod(beam-Vector3.RIGHT*.048,beam+Vector3.RIGHT*.047,.136,BLACK,13)
			rod(beam+Vector3.RIGHT*.041,beam+Vector3.RIGHT*.067,.099,MARKER if k==0 else Color("953323"),13)
		for x in [-4.669,-1.93,1.014,3.435]:
			box(Vector3(x,2.927,1.197*s),Vector3(.119,.087,.037),MARKER)
	for j in 3:
		box(Vector3(3.632,3.094,.212*j-.212),Vector3(.151,.061,.107),MARKER)
	# Paired door panes are interrupted at the driver's horizontal sightline.
	var entrance := Vector3(2.751,1.547,1.221)
	box(entrance,Vector3(1.116,2.248,.059),BLACK)
	for side in [-1.,1.]:
		var section := entrance+Vector3(.247*side,.0,.041)
		box(section,Vector3(.46,2.104,.052),STEEL)
		box(section+Vector3(.0,.511,.026),Vector3(.397,1.043,.061),GLASS)
		box(section+Vector3(.0,-.555,.026),Vector3(.397,.913,.061),GLASS)
		box(section+Vector3(.158*side,.119,.054),Vector3(.031,1.079,.031),paint)
	box(entrance+Vector3(.0,-1.108,.046),Vector3(1.172,.092,.154),STEEL)
	wheel(-3.259,.506,1.234,BLACK,true)
	bonnet(3.505,5.216,4.084,.511,1.183,paint)
	mirrors(Vector3(3.411,2.189,1.192),true)
