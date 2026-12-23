extends RefCounted
## Whose receiver stays off the hook in the long shift, and what it hears until
## somebody comes back to it.
##
## Only the calls in which the one who sets out is the one on the line, with
## the telephone in the same room. The yard man is on a catwalk (spur:drag)
## and Lenora keeps hers in her hand (ward:stairs). Whoever opens a door to
## the other line at the Grange never sets it down (ident).
##
## "wait" is the pause before an event and "lasts" how long it keeps the next
## one away. "at" in a caption and in a move of the bed counts from the event.
## "back" begins so many seconds before the arrival. In the last of "ends" the
## line dies at "hook".

const OtherLine := preload("res://campaign/other_line.gd")

## One caption for each thing, and not before most of it has been heard.
const DOWN := {"sound":"mill_laid", "lasts":6.0,
    "says":[[1.4,"[ The receiver lies on the sill. His boots go down an iron stair. ]"]]}
const RUNS_DOWN := {"id":"line", "wait":8.0, "lasts":6.0, "moves":[[0.0,"mill_line",0.0,6.0]],
    "says":[[3.0,"[ The packing line runs down and stops. ]"]]}
const ONE_PAIR := {"sound":"mill_back", "before":5.2}
const HE_HANGS_UP := [{"sound":"mill_up", "hook":1.84, "says":[[1.75,"[ One pair of boots comes back. He hangs up. ]"]]}]

## Nobody is left who could hang up and answer another call. Cal has the
## telephone beside him on the dash.
const EMPTY := ["grange:yard","camp:trail","wren:ice","gravel:high","gravel:spur","slope:empty","roll:walk"]

const CALLS := {
    # The south exit. Four chairs, two walkers and a ramp by the stock pens.
    # The sign over the kitchen door goes out with the kettle, as she said.
    "grange:yard":{
        "who":"Maris", "bond":"Maris", "them":"her", "came":"you were on the line when she came back.",
        "number":"4170", "place":"hall", "gutter":"ramp",
        "laid":{"sound":"hall_laid", "lasts":9.2, "says":[[1.0,"[ The receiver lies on wood. Her shoes go away. ]"]]},
        "events":[
            {"id":"kettle", "wait":4.5, "lasts":10.0, "moves":[[0.0,"hall_tubes",0.35,0.2],[0.0,"hall_kettle",1.0,11.0]],
                "says":[[6.4,"[ A kettle begins to sing. Nobody takes it off. ]"]]},
            {"id":"ramp", "wait":4.0, "sound":"hall_ramp", "lasts":7.2,
                "says":[[2.2,"[ Wheels go down a ramp, one chair after another. ]"]]},
        ],
        "back":{"sound":"hall_back", "before":5.8, "moves":[[1.7,"hall_kettle",0.0,0.4],[1.8,"hall_tubes",1.0,0.1]]},
        "ends":[{"sound":"hall_up", "hook":1.76, "says":[[1.65,"[ The kettle is off. She has come back, and hangs up. ]"]]}],
    },
    # She drives the flower van up behind the cemetery and leaves the shop open.
    "camp:trail":{
        "who":"Bea", "bond":"Bea", "them":"her", "came":"you were on the line when she got back.",
        "number":"4419", "place":"store", "gutter":"cooler",
        "laid":{"sound":"store_laid", "lasts":6.0, "says":[[1.0,"[ The receiver hits the counter. She runs. ]"]]},
        "events":[
            {"id":"van", "wait":6.0, "sound":"store_van", "lasts":7.4,
                "says":[[2.6,"[ Out back a van starts on the second try. ]"]]},
            {"id":"cooler", "wait":9.0, "sound":"store_stops", "lasts":2.4, "moves":[[0.0,"store_cooler",0.0,1.7]],
                "says":[[1.4,"[ The cooler shudders and stops. The store is empty. ]"]]},
        ],
        "back":{"sound":"store_back", "before":6.0},
        "ends":[{"sound":"store_up", "hook":1.5, "says":[[1.4,"[ More feet come in than went out. She hangs up. ]"]]}],
    },
    # A gap behind the ice machine at room 6.
    "wren:ice":{
        "who":"Ora", "bond":"Ora", "them":"her", "came":"you were on the line when she brought Wren back.",
        "number":"6211", "place":"motel", "gutter":"",
        "laid":{"sound":"motel_laid", "lasts":6.4, "says":[[2.4,"[ The receiver lies on the desk. Keys. Slippers go down a hall. ]"]]},
        "events":[
            {"id":"ice", "wait":4.5, "sound":"motel_ice", "lasts":4.2,
                "says":[[1.2,"[ Ice falls into a bucket, a long way off. ]",5.0]]},
            {"id":"ice_again", "wait":0.9, "sound":"motel_ice_2", "lasts":3.4, "grows":true,
                "says":[[0.8,"[ Ice falls into a bucket, a long way off. Then into another. ]"]]},
        ],
        "back":{"sound":"motel_back", "before":5.6},
        "ends":[{"sound":"motel_up", "hook":1.99, "says":[[1.9,"[ Slippers, and smaller steps beside them. She hangs up. ]"]]}],
    },
    # Ira goes first. He knows where the step is missing.
    "gravel:high":{
        "who":"Ira", "bond":"Ira", "them":"him", "came":"you were on the line when he came back.",
        "number":"6550", "place":"mill", "gutter":"line", "laid":DOWN,
        "events":[
            {"id":"steps", "wait":7.5, "sound":"mill_steps", "lasts":8.0,
                "says":[[3.6,"[ Boots climb a wooden stair. Every man skips the same step. ]"]]},
            RUNS_DOWN,
        ],
        "back":ONE_PAIR, "ends":HE_HANGS_UP,
    },
    "gravel:spur":{
        "who":"Ira", "bond":"Ira", "them":"him", "came":"you were on the line when he came back.",
        "number":"6550", "place":"mill", "gutter":"line", "laid":DOWN,
        "events":[
            {"id":"rails", "wait":7.5, "sound":"mill_rails", "lasts":7.6,
                "says":[[5.2,"[ Boots on gravel. They stop at the rails, and go on. ]"]]},
            RUNS_DOWN,
        ],
        "back":ONE_PAIR, "ends":HE_HANGS_UP,
    },
    # Three minutes before the gate opens on the Mill side. The line is off by now.
    "slope:empty":{
        "who":"Ira", "bond":"Ira", "them":"him", "came":"you were on the line when he came back.",
        "number":"6550", "place":"sill", "laid":DOWN,
        "events":[
            {"id":"horn", "wait":7.0, "sound":"mill_whistle", "lasts":4.4, "says":[[1.8,"[ The yard horn, twice. ]"]]},
            {"id":"run", "wait":7.5, "sound":"mill_run", "lasts":6.6,
                "says":[[3.0,"[ Men run on gravel. A truck is already moving. ]"]]},
        ],
        "back":ONE_PAIR, "ends":HE_HANGS_UP,
    },
    # She lets go of it and keeps her foot against the door. Nobody is in the
    # booth after that.
    "booth:sleeve":{
        "who":"Mari", "them":"her", "came":"she was out by then. It was hung up at %s.",
        "number":"0188", "place":"booth", "least":8.0,
        "laid":{"sound":"booth_drop", "lasts":2.3, "moves":[[2.2,"booth_cord",1.0,0.1]],
            "says":[[0.7,"[ The receiver swings on its cord and knocks on the tin. ]"]]},
        "events":[
            {"id":"door", "wait":1.8, "sound":"booth_door", "lasts":5.4, "moves":[[0.1,"booth_rain",1.45,0.7]],
                "says":[[1.5,"[ The door folds open. Gravel. ]"]]},
        ],
        "back":{"before":0.0},
        "ends":[{"sound":"booth_up", "hook":1.96, "moves":[[0.0,"booth_cord",0.0,0.03]],
            "says":[[1.85,"[ The receiver stops swinging. It is hung up. ]"]]}],
    },
    # Seven goes back for three men on the packing road, with nobody on it.
    # He counts the heads in the mirror. It is always one more.
    "rescue:bus":{
        "who":"Cal", "bond":"Cal", "them":"him", "came":"you were on the line when three men climbed in.",
        "number":"2174", "place":"bus",
        "laid":{"sound":"bus_laid", "lasts":2.2,
            "says":[[1.0,"[ He lays the telephone on the dash. Wipers. Nobody on the seats. ]"]]},
        "events":[
            {"id":"gear", "wait":6.0, "sound":"bus_gear", "lasts":1.6},
            {"id":"seat", "wait":6.5, "sound":"bus_seat", "lasts":2.2, "gain":1.5,
                "says":[[0.9,"[ At the back a seat takes a small weight. ]"]]},
            {"id":"one", "wait":6.5, "sound":"bus_one", "lasts":1.6, "says":[[0.7,"[ A ring taps the wheel. Once. ]"]]},
        ],
        "back":{"before":2.0, "sound":"bus_gear", "moves":[[0.2,"bus_road",0.5,1.6],[0.2,"bus_cab",0.8,1.6]]},
        "ends":[
            {"sound":"bus_boards", "lasts":7.4},
            {"sound":"bus_four", "lasts":3.0, "says":[[2.1,"[ Three pairs of boots. A ring taps the wheel. Four. ]",5.0]]},
            {"sound":"bus_clip", "hook":0.63}],
    },
    # Six minutes for the chairs. Everybody has left the hall long before that.
    "roll:walk":{
        "who":"Maris", "bond":"Maris", "them":"her", "came":"she had left. It was hung up at %s.",
        "number":"4170", "place":"hall",
        "laid":{"sound":"hall_laid_2", "lasts":5.4,
            "says":[[1.2,"[ The receiver lies on wood. Her shoes go away slowly. ]"]]},
        "events":[
            {"id":"chairs", "wait":5.0, "sound":"hall_folding", "lasts":8.0, "says":[[6.0,"[ Folding chairs. Four of them. ]"]]},
            {"id":"dark", "wait":5.0, "sound":"hall_dark", "lasts":8.4,
                "moves":[[0.32,"hall_tubes",0.66,0.02],[1.62,"hall_tubes",0.33,0.02],[2.93,"hall_tubes",0.0,0.02]],
                "says":[[3.0,"[ The lights go off, one row after another. ]",4.6]]},
        ],
        "back":{"before":0.0},
        "ends":[
            {"sound":"hall_small", "lasts":6.6},
            {"sound":"hall_small_up", "hook":2.94, "says":[
                [2.8,"[ Small steps have crossed the empty hall. A breath. It is hung up. ]",5.0]]}],
    },
    # Four people for the last run of Bus 7.
    "roll:bus":{
        "who":"Cal", "bond":"Cal", "them":"him", "came":"you were on the line when he stopped the engine.",
        "number":"2174", "place":"bus",
        "laid":{"sound":"bus_laid", "lasts":2.2, "moves":[[0.0,"bus_road",0.5,0.1],[0.0,"bus_cab",0.8,0.1]],
            "says":[[1.0,"[ He lays the telephone on the dash. The bus is standing. ]"]]},
        "events":[
            {"id":"doors", "wait":3.5, "sound":"bus_doors", "lasts":9.4,
                "moves":[[8.3,"bus_road",1.0,5.0],[8.3,"bus_cab",1.0,2.5]],
                "says":[[5.4,"[ The door folds open. Four people sit down. ]"]]},
            {"id":"five", "wait":8.0, "sound":"bus_five", "lasts":3.2, "says":[[2.5,"[ A ring taps the wheel. Five. ]"]]},
        ],
        "back":{"before":3.0, "sound":"bus_gear", "moves":[[0.2,"bus_road",0.5,2.6],[0.2,"bus_cab",0.8,2.6]]},
        "ends":[
            {"sound":"bus_brake", "lasts":4.4, "moves":[[1.3,"bus_cab",0.0,0.35]]},
            {"sound":"bus_clip", "hook":0.63, "says":[[0.2,"[ The engine has stopped. He clips the telephone back. ]"]]}],
    },
    # The one Maris asked for. Nobody on it ever hangs up.
    "other":{
        "who":"The other line", "still":"still breathing at %s.", "number":"4170", "place":"other", "own":OtherLine,
        "laid":{"sound":"other_relay", "lasts":0.7},
        "found":[2.8,"[ No dial tone. A child breathes. ]"],
    },
}
