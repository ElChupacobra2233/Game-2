Paths are relative to `/home/user/Game-2`; S/ = `game/storm/`, T/ = `tools/storm/`, W/ = `game/world/`. "calc" = my arithmetic. I only read; nothing was run or changed.

## 1. How it works now

**Coordinates.** Metres, origin on the dispatch-room floor, −z north, +x east (S/atmosphere.gd:92). Asphalt y −.61 (S/storm.gd:19). Room x ±3.7, z −1.7..4 (S/focus.gd:15); south door z 8 (W/station.gd:364).

**In the yard (x,z)**
- Call box 0188 (−8.15,1.22), door east, the only door that opens (S/yard.gd:53,66; S/booth.gd:221). Dead radio truck (7.81,−5.92) (S/car_truck.gd:7). Reserve sedan (5.6,−31), tail lamps lit (S/county.gd:6).
- Flood gauge (.83,−5.83); marks for the standing figure (−1.91,−9.89), (−3.46,−9.89) (S/storm.gd:22-26). Drums (−7.6,−7.7), (−5.4,−9.2), barricade (−11,−1) (T/lot.py:598-612). Apple trees (−8.4,−11.5), (−6.8,−13.1) (T/orchard.py:333,349).
- Height bars at the lot entrance z −49.3 (T/lot.py:385-390); Exchange road z −54, x ±104; levee z −81 (S/patrol.gd:16,57-76).
- South yard: landing 2.4×2.15 m, top y −.046, two steps (T/box_south.py:36-39,366-372); diesel tank (3.4,13.1), generator shed x −6..−2.6, z 11.3..14.9 (50-51); fence z 15.06, gate chained (453-508).
- Shore 20 m round the origin, 66 m north (S/shore.gd:52-54); valley r 160, sky r 192 (S/land.gd:8,48).

**Real geometry:** all of it except road, shore and valley. Earlier pictures without window glass (`/tmp/claude-0/s/060405121853/scratchpad/{cars,lot,people}/shots/`, 22 December, before the last repairs; see `south_bare_clock600.png`, `gate_bare.png`, `booth_bare_clock600.png` in cars) show landing, gate, shed front, tank, call box, gauge, drum and hooded figure convincing from 3-4.5 m. Two metres was never tried. The sedan at 3 m has cut-off tyres, a ragged lower edge and flat cut-out seats; the truck was only seen from about 8 m.

**Only fronts or pictures:** everything below y −.47 is deleted (T/lot.py:615; T/box_south.py:827). The shed's south and west sides are bare slabs (T/box_south.py:609-611). Shore plants are plates facing the origin (S/plates.gd:2-3). Mast, hills and clouds are pictures (S/land.gd:57-72). The road is untextured quads. The station has no outside: walls are boxes in room plaster (W/station.gd:315-320), I found no roof, and behind the landing are only awning brackets.

**Drawing**
- Every outdoor shader is `unshaded` and computes light and haze from five constant lamps (S/night.gdshaderinc:5-19,55-59).
- Ground: none. Asphalt and stripes are painted inside the water shader, under .34 m depth and within 16 m (S/night_water.gdshader:384-392).
- Water: one 204×194 m plane (S/storm.gd:211-215) mirroring upside-down twin meshes (`_mirror`, 156-170). Depth .16-.59 m, never dry (302-315). Rain rings fade at 7-14 m (S/night_water.gdshader:226).
- Rain: 10,700 drops in seven fixed boxes (S/rainfall.gd:10; S/night_rain.gdshader:22-27).
- Fog: formula plus nine mist arcs, r 11-68 m (S/atmosphere.gd:21-22).
- Lightning: `strike()`, silent `sheet()` (S/storm.gd:582,605); thunder 1.8-4.7 s later (596).
- Lamps: glowing glass and halo (S/storm.gd:195-202). Car lights: halo cards plus water uniforms (S/county.gd:59-67).

**Vehicles.** One mesh each, doors fixed, transparent panes; seats, wheel and dash only show "against the light" (T/car_sedan.py:500; T/car_truck.py:526). Patrol car: built for fifty metres (T/car_patrol.py:3-5). Light: sky share and visibility of three lamps, ray-traced per vertex for the parked pose (T/car_shop.py:425-482).

**Geography** (tools/map/roads.py; 700 dots = 1 mile; grid A-H × 1-4). Pins 251-335; metres and bearing from Dispatch (B3), calc: Sheriff B3 306 m 8°; Hospital, Medic 3 B3 774 m 314°; School Turn B2 782 m 358°; West Bench A4 815 m 254°; School, Bus 7 B2 1139 m 330°; rail crossing D2 1295 m 53°; Apple Packing D3 1452 m 70°; Old Exchange D3 1538 m 90°; Fire 2 D2 2006 m 50°; Cider Bridge E2 2178 m 69°; Fire 1 B1 2190 m 345°; Quarry Bridge E4 2295 m 100°, closed; Hydro Dam E1 2711 m 42°; Pine Rest F2 3050 m 64°; Fir Bend F4 3289 m 104°; Grange (shelter) G2 3578 m 74°; Radio Tower G1 4631 m 61°; Old Cemetery H3 4650 m 92°.
Names only: Mill Orchards A1, Bell Peak B1, Bell Creek A4, Reservoir D1, Ridge Cut E1, Lower Orchards C4, Mason Heights and Orchard Terrace F3, Fairview and East Ridge H2, East Cut H3, Forest Service Road G4. The older print adds Crow Bluff, Frost Creek, Potters Peak, Switchback Ridge, South Fork, High Pastures, Mill Slope, Timber Claim, West Divide, Upper Basin, Mason Ridge, Basalt Cut, High Bench, Pine Coulee (tools/map/survey.py:639-665).
Roads (130-152): Highway 14/Low Road over crossing and Cider Bridge (24 ft); North Fork over the dam (11 ft, one lane); School Turn-Sheriff-Dispatch-Quarry Road (18 ft); Dispatch-Old Exchange-highway; West Bench road from 53 m south of Dispatch; pipe catwalk Fire 2-Pine Rest, on foot, six minutes. Printed: School Turn-Cider 1.3 mi, Cider-shelter .9, Quarry 1.5, Ridge 3.4 (293-339). What drivers see at each crossing: game/art/transcripts.json:22. Response: Fire 2 six minutes east, four west; Sheriff four; Medic 3 four (10).
Places described in words: Pine Rest (game/sim/lines.json:45-53,270-280), Old Exchange (349-398,894-910; transcripts.json:4), dam gates (8), Grange exits, packing levers, Fir Bend trail (10), boat-rental ford (game/campaign/cases.json:239); in game/campaign/lines.json pumping station 148, stock pens 220, mill cottages 350, trailer below the cemetery 416, East Ridge Market 549,863, hospital 691-734, end of West Bench 778, steps behind the bins 1223, 14 West Bench 1710, wall phone by the scales 1806, bunkhouse 3111.

## 2. Reusable as it is
- **T/yard.gd: free camera in the yard without the station** (`p=x,y,z:a=x,y,z:f=34+bare+flash+t=1200`, 4-23). Judge every place with it. Lines 57-67 and 91-101 show the yard standing alone: `load("res://storm/storm.gd").new()`, `add_child`, `sync({...})`; `sync` has a default for every key.
- Cameras outside the room already see the yard (S/storm.gd:654-677); `strike()` already turns the flash south for an eye past z 7.98 (589-593).
- `set_witness(true,place,seconds)`, `release_witness(seconds)` (230-246): the figure anywhere in the water; rain on its coat exists only at the two marks (269).
- Call box: `_open(0..1)`, `_receiver(pose)` (S/booth.gd:143,221); state key `payphone` rings it (S/storm.gd:427).
- Props: `_weather`, `_add`, `_mirror` (133-170), S/batch.gd, `County.coat` (S/county.gd:25). Workshops: T/lot_kit.py, T/car_shop.py, light-map bake T/box_south.py:769-811, trees `grow(kind,seed,height)` (T/land/conifers.py).
- Desk map as travel chooser: `enter(...)`, signal `pin_at(uv)`, `locate(screen)` (game/art/field_view.gd:5,105,275), movable token `place_bus(uv)` (game/art/desk_map.gd:365), hit zones like `MAP_PIN_AREAS` (game/ui/documents.gd:163).
- Camera sets spur, dam, Grange, tower: `relay.tune(cam,1..4,state)` (S/relay.gd:23). Coarse boxes: layouts, not walkable places. They stand at x 480 in the same world (20), a pattern for new places.

## 3. In the way, and the smallest change
1. South door: a static leaf with one collider; only the bolt moves (W/threshold.gd:146,195,256). → Cut to black with the door's sound, place the player on the landing.
2. No colliders in S/; the floor ends at z 8.1 (W/station.gd:324). → One body: floor −.61, ramp over the .18-.20 m risers (snap is .14, game/dispatcher.gd:85), boxes round things.
3. Flashlight does nothing outside: yard layer masked (game/main.gd:179), shaders unshaded. → Add `torch_falling(p)` (W/torch.gdshaderinc:29) to `night_lamps` and `night_gloss` (S/night.gdshaderinc:136,147) and to the shaders that sum lamps themselves: water, box_south, box_shell, booth, fence, car_wet, figure, orchard, timber.
4. Turning round on the landing shows no façade. → One shell mesh; the volume the lighting assumes is in S/box_south.gdshader:19-20.
5. Missing feet and shed sides. → Rerun generators without the cut.
6. Rain. → One box that follows the eye.
7. No dry street: the only road is untextured, and mirrors work at the flood height alone. → Street mesh with a new asphalt sheet, lit by `night_surface` (S/night.gdshaderinc:170); wet shine from its gloss, no true puddle mirrors.
8. Lamps, clearing (S/woods.gdshaderinc) and shade boxes (S/flood.gd:15-19) are constants. → `#ifndef` tables per place.
9. Distance: at 1.92 m/s (game/dispatcher.gd:17) the Old Exchange is 13 minutes away, Pine Rest 26 (calc). → Travel by map and cut; compact places.
10. Old simulation inside: S/storm.gd:15,351; S/patrol.gd:28-51; S/booth.gd:173. → Feed it new state.

Cheapest first outdoor place: landing plus south yard, after 1-4.

## 4. Traps
- Time falling by more than 1 s resets the yard (S/storm.gd:388-390); a forward jump moves the water in one frame (468-475). Jump the clock only with no window in view.
- Layer 2 belongs to the yard; a second camera draws it behind panes (S/focus.gd:118). Room lights must not reach it (game/main.gd:177-179).
- Ordinary materials placed outside get the room's ambient light and engine fog (W/atmosphere.gd:12-31); the yard's ignore both, so the two will not match.
- Haze lies on the global flood height `storm_state.w`; the landing floods above river stage 7.5 m (calc).
- T/lot.py:26-36 parses constants from storm.gd and apron.gd. After moving things in the water rerun T/survey.gd; after moving a car, its script.
- New shader folders must enter W/rehearsal.gd:31-41, or first sight stutters.
- Generators need embreex and bpy; system python3 lacks them, `/tmp/claude-0/s/060405121853/scratchpad/venv` has them.
- tools/qa/verify.sh:131-132,163,177 runs test_storm, test_relay, ridge_test, test_loss, sedan/test, patrol, map tests. T/test_storm.gd fixes figure marks (152), flood curve (390), hidden yard (489), patrol (518), rear door (817). tools/map/check_maps.py checks every name's grid cell, but verify.sh does not call it.
- Contradictions: the window shows the mast at 12° and water to the north (S/land.gd:75); the map puts the tower at 61° and the river 1.4 mi east. The shed's sign reads "E.M.S. STATION 2" (T/box_south.py:324).
- Cost: about 180,000 triangles, nearly all drawn twice; S/ is 69 MB. KNOWN_ISSUES.md:39 declares outdoor traversal unavailable.