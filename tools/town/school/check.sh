#!/bin/sh
# Both walks through the school. A few seconds, no pictures.
here=$(cd "$(dirname "$0")/../../.." && pwd)
code=0
one() { "$here/tools/town/walk.sh" "ride>school" --script="$here/tools/town/school/$1.txt" --dir="../build/town/school/$1" "$2" > "$here/build/town/school/$1.out" 2>&1; }
mkdir -p "$here/build/town/school"
one walk --flags=school_called || code=1
one walk_early --quiet || code=1
grep -hE "^(FAIL|ERROR|MAP   [a-z]+_?[0-9]? (can|cannot)|WALK  (ok|NOT))" "$here/build/town/school/walk.out" "$here/build/town/school/walk_early.out"
exit $code
