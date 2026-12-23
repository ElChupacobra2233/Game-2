# Wishes of the ride

1. `game/town/air/`, the rain shader: a roof that drives. `air.gd` patches the shader at run time (`shelter()`). Wanted in the shader itself:

       uniform mat4 cab;
       uniform vec3 cab_half = vec3(0.);
       if (covered(p.xz)>p.y+.02 || all(lessThan(abs((cab*vec4(p,1.)).xyz),cab_half))) strength = 0.;

2. `game/town/open_air.gd`: `_plate`, `_plant`, `_add`, `_done` and `road._stuff` are used from outside. Please keep their names, or make them public.
3. `game/town/people/`: Sol standing with his back to the road and a blanket over his arm, Lyle with a lantern at a mailbox, and somebody under a blanket in the seat (feet at y .62, seat at y .945).
4. `game/sound/town/common/`: `engine_off`, the engine dying. Until then `gear` plays.
