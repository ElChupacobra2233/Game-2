# What comes next (ride and poles)

1. Wishes for others, from this work:
   - Exchange: after `exchange_called` the ride sets `truck_dead` when the river takes the truck. `exchange>ride` should be refused there. Until then whoever gets in sits in a dead truck and can only get out again.
   - Kit: says `lyle_lane` at the mailbox. The ride has no Lyle on the road any more, he sits in the truck on `kit>ride`.
2. The first drive with fresh players: does the truck that rolls to the exit by itself, and blinks, tell them enough?
3. `real.gd` drives everything with the real story, but reports the insides of the places as done.
4. Real graphics card, and ears. `hear.gd` records two drives, only the first ones.
5. After every merge of the shared kit: run `all.sh` and LOOK at the pictures. Once every check passed with black walls round the station.

Done and tried on 23 December: the words of the first drive ("Drive. Hold W. ...", with the real
key, gone after three seconds of driving, also after a load), the drives from the school with Owen
and from the motel with Ora in the real story, `beat()` after a load. `sits_down.gd` takes one
picture of that first moment in the whole game.
