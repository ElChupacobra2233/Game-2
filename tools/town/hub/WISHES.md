# Wishes of the hub to other owners

What the hub cannot do from its own folder. None of it is needed for the introduction.

| to | wish | why |
|---|---|---|
| game/town/host.gd | `hub.frame(dt)` after `station.sync()` in the same frame | the station sets `service.lean()` and `_footprints.visible` every frame, the hub sets them again |
| game/town/host.gd | load the line room when the new night begins (`station.gd`, near line 913) if it is not there | the hub looks for `station.service` and does without the door's position if it is missing |
| game/world/line_room | the text "0 OF 6 LINES IN USE" counts `state.guests.size()` | DESIGN.md section 8 |
| game/world/station.gd | the chair may be turned from outside: `func turn_chair(degrees)` | it is to turn slowly after the exchange |
| game/town/host.gd | `run_clock(true)` tells the hub: `hub.dawn(seconds)`, or sets `finale` to "dawn" when the hands begin to run | the fog takes nine seconds from the moment `finale` is "dawn" |
| game/storm | rain to 0 in the same nine seconds | the hub only covers the windows |
| place of the yard | the pane of the south door from outside: `res://town/hub/outside.gd`, how to use it stands in its head | one picture, with and without somebody in the hall |
| game/town/host.gd or the yard | `host.hub.sitter(finale=="outside" and state.barred)` whenever the state changes | somebody sits in her chair until she has said the word at the door |
