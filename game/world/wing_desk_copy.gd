extends "res://world/fixtures.gd"
## What the extended shift adds to the dispatch room: a desk copy of the field
## manual and the plates of two evidence trays. The line room brings them along,
## but they stand in the light of the dispatch room.

func _ready() -> void:
	name = "DeskCopy"
	_traced = true
	_palette()
	_manual()
	_supplemental_labels()
	_batch_static()

func _manual() -> void:
	# The six-sheet desk copy stays accessible before entering the line room.
	var shelf := _at(self,Vector3(3.7,.874,1.99),-90.)
	_b(shelf,Vector3(0,0,.142),Vector3(.568,.034,.285),"oak")
	for k in [-1.,1.]:
		_b(shelf,Vector3(k*.197,-.106,.12),Vector3(.029,.263,.027),"steel").rotation.x=.649
		_b(shelf,Vector3(k*.197,-.123,.037),Vector3(.032,.254,.032),"grille")
	var book := _at(shelf,Vector3(0,.178,.156))
	book.rotation.x=-.401
	_b(book,Vector3(0,0,0),Vector3(.325,.348,.058),"strap")
	_b(book,Vector3(.009,0,.026),Vector3(.295,.334,.025),"paper")
	for i in 6:
		_b(book,Vector3(.152,.123-.05*i,.035),Vector3(.041,.041,.003),"ticket" if i%2 else "red")
	_card(book,Vector3(0,0,.043),Vector2(.286,.342),"manual")
	for y in [-.11,0.,.11]:
		_c(book,Vector3(-.148,y,.041),.013,.027,"steel",true)
	_hit(book,Vector3.ZERO,Vector3(.391,.372,.142),"manual")

func _supplemental_labels() -> void:
	# These two trays carry the optional evidence during an extended shift.
	# The original short shift has only the 1965 exhibit and no such labels.
	for i in 2:
		var plate := _at(self,Vector3(1.56+.65*i,1.57,3.327),180.)
		_b(plate,Vector3.ZERO,Vector3(.601,.112,.047),"iron")
		_b(plate,Vector3(0,0,.023),Vector3(.591,.101,.018),"steel")
		_printed(plate,Vector3(0,0,.034),Vector2(.563,.086),i,0.,0.,"case_cards",1,2)
		for k in [-1.,1.]:
			_c(plate,Vector3(k*.289,0,.034),.005,.009,"grille",true)
			_b(plate,Vector3(k*.219,-.044,-.051),Vector3(.028,.087,.097),"iron")
		_hit(plate,Vector3(0,0,.012),Vector3(.618,.134,.067),"cabinet")
