# Wishes of the yard

1. `game/town/town.gd` / `game/world/fixtures.gd`: `_hit()` adds a body to the tree and moves it afterwards. For the first physics tick after `restore()` it is still at the origin of the place, and a floor there lifts the player by up to 40 cm. In `_hit()` put `parent.add_child(body)` after `body.position = p` and after the collision shape is in it. `_soft()` and `_solid()` in `place.gd` likewise. The yard works round it in `ground.gd _box()`.
2. `tools/town/walk.gd` with a place that has `grounds()`: 10 resources (world/room.gd, world/stock.gd, storm/night.gd and their shaders) are still in use at exit. It needs a place and the storm together, each alone is clean. Nothing grows while playing.
3. `night.water` 0..1 is the height of the flood out here (16 to 59 cm). The host should pass the same number to `storm.sync()` while the player is indoors, or the water jumps when she comes in: `state.context.water = lerpf(2.10,7.86,night.water)`.
4. The host must call `storm.sync()` as always while the player is in the yard. What the yard wants differently it tells the storm itself (`storm.gd visit()`). The lot is empty as soon as that state has the key `place` (`empty_lot()`).
5. `storm.far_side(on)` on every load, whether Cider Bridge still stands, and `far_side(false)` before one of the old nights.
6. The blinds of the north window come down only for whoever looks in from the yard (`sitter.gd`). If they shall stay down for the player who is let in again, the hub has to lower them.
7. A figure from `game/town/people/` with her back to the west window, at (-.115, 0, .9), who can lift a receiver to her ear. Until then `sitter.gd` borrows the dispatcher of the old night.

## For the host (game/town/host.gd)

In `frame()`: `if main.storm.has_method("tonight"): main.storm.tonight(night.state.flags)`. Then the lamps of the bridge stay dark after a load
with `bus_saved`, and the truck stays away after `exchange_called`. In the yard itself `place.gd` already says it. The lamps are lit from the start by
`empty_lot(true)`, which the host calls already.
