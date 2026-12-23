extends Node3D
## What the high windows look down on: a dark valley whose lamps go on one after
## another, from the river up, while its sirens answer each other.

const HOUSES := 120
const SIRENS := [["siren_near",3.4,Vector3(20.,8.,-60.)],["siren_mill",8.2,Vector3(-70.,14.,-110.)],["siren_school",13.,Vector3(60.,20.,-150.)],
	["siren_twice",18.4,Vector3(-30.,26.,-190.)],["siren_bridge",24.,Vector3(110.,30.,-200.)],["siren_far",30.5,Vector3(10.,45.,-250.)]]
const FIRST := 6.	# Seconds from the key to the first lamp.
const CLIMB := 34.	# And from the first to the last.
const END := 47.

var place
var _t := -1.
var _next := 0
var _windows: Array = []
var _shown := 0
var _lamps: Array[MeshInstance3D] = []

func build(owner_) -> void:
	place = owner_
	place._b(self,Vector3(5.,22.,-190.),Vector3(360.,90.,.4),"iron").rotation.x = -.95
	var dice := RandomNumberGenerator.new()
	dice.seed = 19651116
	for i in HOUSES:
		var up := pow(dice.randf(),1.25)
		var z := -70.-190.*up+dice.randf_range(-6.,6.)
		var at := Vector3(5.+dice.randf_range(-1.,1.)*(50.+90.*up),-6.+up*62.,z)
		_windows.append([up*.86+dice.randf()*.14,at])
	_windows.sort_custom(func(a,b) -> bool: return a[0]<b[0])
	for each in _windows:
		var lamp_: MeshInstance3D = place._b(self,each[1],Vector3(.9,.7,.1),"amber")
		lamp_.visible = false
		_lamps.append(lamp_)

func wake(at_once := false) -> void:
	_t = END+1. if at_once else 0.
	if at_once: _next = SIRENS.size()

func frame(dt: float) -> void:
	if _t<0.: return
	var before := _t
	_t += dt
	while _next<SIRENS.size() and _t>=SIRENS[_next][1]:
		place.play(SIRENS[_next][0],SIRENS[_next][2])
		_next += 1
	show_state()
	if before<END and _t>=END: place.awake()

func show_state() -> void:
	var share := clampf((_t-FIRST)/CLIMB,0.,1.) if _t>=0. else 0.
	for i in _lamps.size(): _lamps[i].visible = _t>=FIRST and _windows[i][0]<=share
