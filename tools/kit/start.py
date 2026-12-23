"""Begin a place: python tools/kit/start.py school

Copies tools/kit/start to tools/town/<place>: a plain room with a table, a note and a
lantern that can be modelled, traced and looked at as it is. Then make it yours."""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
place = sys.argv[1]
to = HERE.parent/"town"/place
to.mkdir(parents=True, exist_ok=True)
for f in sorted((HERE/"start").glob("*.*")):
    if (to/f.name).exists(): print(f"{f.name} is there already"); continue
    (to/f.name).write_text(f.read_text().replace("NAME", place))
    print(to/f.name)
