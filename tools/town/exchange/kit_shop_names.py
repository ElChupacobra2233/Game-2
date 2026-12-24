"""What the board is made of, in the stocks of the room kit."""
MAP = {"oak": "boardwood", "phenol": "bakelite", "plugbed": "rubber", "jacketed": "cord", "shade": "enamel_white", "strap": "seat"}


def add_stocks(shop, kit):
    part, laid, glow = kit.part, kit.laid, kit.glow
    # Oak that was varnished in 1938 and has gone brown, not orange.
    shop.stock("boardwood", part("553a24", .40, 0., "wood"))
    shop.stock("trimwood", part("4c3b2b", .50, 0., "wood"))
    shop.stock("wall", laid("plaster", (2.4, 2.4), tint=(.84, .82, .70), worn="b9b1a0"))
    shop.stock("holder", part("8c8468", .55, 0., "plastic"))
    shop.stock("lampcap", part("a39a7c", .30, 0., "plastic"))
    shop.stock("wine", part("4a1511", .82, 0., "cloth"))
    shop.stock("loom", part("3d3328", .90, 0., "cloth"))
    shop.stock("lace", part("a58f66", .90, 0., "cloth"))
    shop.stock("seat", part("35221a", .50, 0., "plain"))
    shop.stock("pencil", part("b07c1e", .45, 0., "paint"))
    shop.stock("glass_ash", part("3a2c18", .12, 0., "plastic"))
    shop.stock("painted", part("7d8579", .60, 0., "paint"))
    shop.stock("glow", glow("ffcf92", group=0, power=14.))
