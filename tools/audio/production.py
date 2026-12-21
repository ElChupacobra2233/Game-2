"""Build the private recording packet from the current script and mix manifests."""
from __future__ import annotations

import argparse
import csv
from hashlib import sha256
from html import escape
import io
from pathlib import Path
import zipfile

from actors import ROOT
from casting import ALTERNATES, EARLY_SCENES, PROMPTS, ROLES
import sessions


GUIDES = ("SESSION_GUIDE.md", "SUPERVISOR.md")
GUIDE_DIR = ROOT / "docs/voice"


def scripts(campaign):
    """Keep the branching script in scene order. Mark first-pass priorities in place."""
    result = {role: [] for role in ROLES}
    for line in sessions.rows(campaign):
        key = Path(line["file"]).stem
        _, _, neutral, alternate = ROLES[line["actor"]]
        if not line["reference_seconds"]:
            raise ValueError(f"Refresh the recording and script signature for {key}")
        if not line["situation"]:
            line["situation"] = EARLY_SCENES[line["scene"]]
            line["prompt"] = PROMPTS[line["scene"]]
        instruction = line["direction"]
        if not instruction or len(instruction.split()) == 1:
            instruction = (instruction.capitalize() + ". " if instruction else "") + neutral
        line.update({
            "direction": instruction,
            "alternate": ALTERNATES.get(key, alternate),
            "priority": "First pass" if key in ALTERNATES else "Scene pass",
            "take_a": "A/" + line["file"],
            "take_b": "B/" + line["file"],
            "selected": "", "notes": "",
        })
        result[line["actor"]].append(line)
    # Callbacks appear late in the data. Keep each chapter’s dialogue together.
    order = ("Opening", "Aftermath", "2", "3", "4", "5", "6")
    for rows in result.values():
        rows.sort(key=lambda line: order.index(line["chapter"]))
    return {role: rows for role, rows in result.items() if rows}


def sheet(rows):
    output = io.StringIO(newline="")
    writer = csv.DictWriter(output, fieldnames=rows[0])
    writer.writeheader()
    writer.writerows(rows)
    return output.getvalue().encode("utf-8-sig")


# Scripts travel separately to each reader. No external fonts, styles or tracking.
CSS = """
:root { color-scheme:light; --ink:#162e35; --dim:#42585b; --red:#8d3724; --rule:#a3b4b3 }
body { max-width:49rem; margin:3rem auto; padding:0 1.3rem; color:var(--ink);
       font:1rem/1.48 system-ui, sans-serif; background:#fbfaf6 }
h1, blockquote { font-family:Georgia,serif; font-weight:normal; line-height:1.23 }
h1 { font-size:2.3rem; margin:.6rem 0 1rem }
h2 { font-size:1.16rem; margin-top:2rem; border-top:2px solid; padding-top:.6rem }
a { color:#134f62; text-decoration-thickness:1px; text-underline-offset:3px }
header { border-top:5px solid var(--ink); padding-top:.5rem }
.kicker, code, .role, .track { font:.89rem/1.4 monospace; letter-spacing:.01em }
.kicker, .role, strong { color:var(--red); font-weight:bold }
.role { text-transform:uppercase; letter-spacing:.1em }
.context, aside { color:var(--dim); font-size:.94rem }
article { border-top:1px solid var(--rule); padding:1.2rem 0; break-inside:avoid }
article p, aside { margin:.35rem 0 }
blockquote { margin:.4rem 0 .8rem; font-size:1.47rem }
.track { color:var(--dim); margin-bottom:.4rem }
.line { display:grid; grid-template-columns:1.4rem auto; gap:.15rem; margin:.25rem 0 }
nav { margin:1.2rem 0 }
table { border-collapse:collapse; width:100%; text-align:left }
th, td { vertical-align:top; padding:.5rem .35rem; border-bottom:1px solid var(--rule) }
@media print {
  @page { margin:17mm }
  html { font-size:10.5pt }
  body { background:white; padding:0; margin:0; max-width:none }
  nav { display:none }
  h2 { break-after:avoid }
  tr { break-inside:avoid }
}
"""


def page(title, revision, content):
    return (
        '<!doctype html><html lang="en"><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        f'<title>{escape(title)} · High Water Hotline</title><style>{CSS}</style>'
        f'<body><header><div class="kicker">HIGH WATER HOTLINE &nbsp; / &nbsp; VOICE &nbsp; / &nbsp; '
        f'PRIVATE &nbsp; / &nbsp; {revision}</div><h1>{escape(title)}</h1></header>'
        f'<main>{content}</main></body></html>'
    ).encode("utf-8")


def summary(rows):
    return f'{len(rows)} cues · {sum(float(row["reference_seconds"]) for row in rows)/60:.1f} min mixed'


def script(role, rows, revision):
    title, biography, _, _ = ROLES[role]
    sections = []
    labels = []
    last = None
    for row in rows:
        chapter = row["chapter"]
        if chapter != last:
            title_tag = f"Chapter {chapter}" if chapter.isdigit() else chapter
            anchor = "part-" + chapter
            labels.append(f'<a href="#{anchor}">{title_tag}</a>')
            sections.append(f'<h2 id="{anchor}">{title_tag}</h2>')
            last = chapter
        line = {name: escape(value) for name, value in row.items()}
        place = line["situation"]
        if line["prompt"]:
            place += " · " + line["prompt"]
        flag = "<strong>First pass</strong> · " if line["priority"] == "First pass" else ""
        block = [
            f'<article id="{Path(line["file"]).stem}"><div class="track">{flag}{line["file"]} · '
            f'{line["channel"]} · {line["reference_seconds"]} s</div>',
            f'<p class="context">{place}</p>',
        ]
        if line["preceding"]:
            block.append(f'<aside>Before &nbsp; {line["preceding"]}</aside>')
        block.extend((
            f'<p class="role">{line["character"]}</p>',
            f'<blockquote>{line["spoken"]}</blockquote>',
        ))
        if line["pronunciation"]:
            block.append(f'<aside>Pronunciation guide &nbsp; {line["pronunciation"]}</aside>')
        for letter, field in (("A", "direction"), ("B", "alternate")):
            block.append(f'<div class="line"><strong>{letter}</strong><span>{line[field]}</span></div>')
        if line["following"]:
            block.append(f'<aside>After &nbsp; {line["following"]}</aside>')
        block.append("</article>")
        sections.extend(block)
    intro = (
        f'<p>{escape(biography)}</p><p><b>{summary(rows)}</b>. Read the large type only. '
        'Listen to the lines in grey. Try the two intentions on the same words. Times include '
        'effects and pauses. The first pass gives us the key turns, then record the complete scenes.</p>'
        '<p class="context">48 kHz · 24-bit mono WAV · dry · quiet handles · keep A and B in separate folders. '
        'Read SESSION_GUIDE.md with the director before recording.</p>'
        f'<nav>{" &nbsp; / &nbsp; ".join(labels)} &nbsp; / &nbsp; <a href="{role}.csv">Cue sheet</a></nav>'
    )
    return page(title, revision, intro + "".join(sections))


def package(campaign):
    cast = scripts(campaign)
    all_lines = [line for rows in cast.values() for line in rows]
    digest = sha256("".join(row["file"] + row["script_hash"] + row["reference_seconds"]
                             for row in all_lines).encode())
    revision = digest.hexdigest()[:12]
    assets = {name: (GUIDE_DIR / name).read_bytes() for name in GUIDES}
    assets["supervisor/line_log.csv"] = sheet(all_lines)
    edition = "Extended" if campaign else "Standalone"
    index = [
        f'<p><b>{edition} · {summary(all_lines)}</b>. The running time adds every alternate '
        'outcome, including the effects in each slot. Budget additional time for direction and retakes.</p>',
        '<p>Extract the archive before opening the role links. Start with the '
        '<a href="SESSION_GUIDE.md">session guide</a>. Keep the '
        '<a href="SUPERVISOR.md">director’s notes</a> and '
        '<a href="supervisor/line_log.csv">selection log</a> with production. '
        'A performer needs only the guide and their own folder.</p>',
        '<h2>Recording priority</h2><p>Read the principal scenes first. Schedule the emergency '
        'efforts last in each block. Keep the paired roles with the same performer.</p>',
        '<table><thead><tr><th>Order</th><th>Role and script</th><th>Volume</th><th>Sheet</th></tr></thead><tbody>',
    ]
    for rank, (role, rows) in enumerate(cast.items(), start=1):
        folder = f"roles/{role}/{role}"
        assets[folder + ".html"] = script(role, rows, revision)
        assets[folder + ".csv"] = sheet(rows)
        index.append(
            f'<tr><td>{rank:02d}</td><td><a href="{folder}.html">{escape(ROLES[role][0])}</a></td>'
            f'<td>{summary(rows)}</td><td><a href="{folder}.csv">CSV</a></td></tr>'
        )
    index.extend((
        "</tbody></table>",
        '<h2>Separate supervised sound pass</h2><p>The child calling for help on Bus 7 '
        'is inside an effects cue. Use an adult performer. See the supervisor guide for '
        'the words, both intentions, the single matched Wren effort and the two pencil returns.</p>',
    ))
    assets["INDEX.html"] = page("Bellwether County · Recording book", revision, "".join(index))
    return assets


def write(output, campaign):
    output = output.resolve()
    if output.is_relative_to(ROOT / "game") or output.suffix.lower() != ".zip":
        raise ValueError("Use a private .zip path outside game/")
    assets = package(campaign)
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_name(output.name + ".part")
    with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, data in assets.items():
            archive.writestr(name, data)
    temporary.replace(output)
    print(f"Private voice packet written to {output}. Extract and open INDEX.html.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--campaign", action="store_true")
    args = parser.parse_args()
    write(args.output, args.campaign)
