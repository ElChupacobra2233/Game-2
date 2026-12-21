"""Verify private script packets against the source, independent of studio models."""
from __future__ import annotations

import csv
from html.parser import HTMLParser
import io
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import zipfile

import actors
import casting
import inventory
import production


class Printed(HTMLParser):
    """Collect only lines meant to be spoken, excluding directions and neighbors."""
    def __init__(self):
        super().__init__()
        self.spoken = []
        self.speaking = False
        self.targets = set()
        self.links = []

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if "id" in fields:
            target = fields["id"]
            if target in self.targets:
                raise ValueError(f"Ambiguous chapter or cue {target}")
            self.targets.add(target)
        if tag == "blockquote":
            self.speaking = True
            self.spoken.append("")
        if tag == "a":
            self.links.append(fields["href"])

    def handle_endtag(self, tag):
        if tag == "blockquote":
            self.speaking = False

    def handle_data(self, text):
        if self.speaking:
            self.spoken[-1] += text


class Production(unittest.TestCase):
    def test_private_paths(self):
        with self.assertRaises(ValueError):
            production.write(actors.ROOT / "game/sound/recording.zip", False)
        with self.assertRaises(ValueError):
            production.write(actors.ROOT / "build/recording.txt", False)

    def test_standalone(self):
        self.verify(False)

    @unittest.skipUnless(actors.CAMPAIGN.is_file(), "Extended script absent")
    def test_extended(self):
        self.verify(True)

    @unittest.skipUnless(actors.CAMPAIGN.is_file(), "Extended script absent")
    def test_pronunciation(self):
        lines = {f"{scene}_{index}": line for scene, index, line in actors.cue_sheet(True)}
        for key, printed, spoken in (
                ("c3_masons_safe_0", "Mrs. Dunn", "Missus Dunn"),
                ("c3_tower_leads_0", "old lead", "old leed"),
                ("c6_last_sacrifice_1", "do it unless", "do it, unless")):
            line = lines[key]
            directed, _, _ = actors.performance(key.rsplit("_", 1)[0], line)
            self.assertIn(spoken, directed)
            self.assertIn(printed, line["text"])

    def verify(self, campaign):
        with TemporaryDirectory() as name:
            path = Path(name) / "packet.zip"
            production.write(path, campaign)
            with zipfile.ZipFile(path) as archive:
                self.assertIsNone(archive.testzip())
                files = {k: archive.read(k) for k in archive.namelist()}
        for key, value in files.items():
            self.assertIn(Path(key).suffix, (".html", ".md", ".csv"))
            if key.endswith(".html"):
                page = Printed()
                page.feed(value.decode())
                for link in page.links:
                    if link.startswith("#"):
                        self.assertIn(link[1:], page.targets)
                    else:
                        self.assertIn((Path(key).parent / link).as_posix(), files)
        expected = {}
        banks = [(False, False), (False, True)]
        if campaign:
            banks.append((True, False))
        for bank, coda in banks:
            for scene, index, entry in actors.cue_sheet(bank, coda):
                if entry["speaker"]:
                    expected[f"{scene}_{index}"] = entry
        def csv_rows(key):
            return list(csv.DictReader(io.StringIO(files[key].decode("utf-8-sig"))))
        master = csv_rows("supervisor/line_log.csv")
        self.assertEqual(set(expected), {Path(row["file"]).stem for row in master})
        self.assertEqual(len(master), len(expected))
        by_role = {row["actor"] for row in master}
        self.assertEqual([row["character"] for row in master if row["actor"] != "Dispatcher"],
                         [row["actor"] for row in master if row["actor"] != "Dispatcher"])
        self.assertEqual({row["character"] for row in master if row["actor"] == "Dispatcher"},
                         {"You", "Operator"})
        if campaign:
            self.assertEqual(by_role, set(casting.ROLES))
            self.assertFalse(set(casting.ALTERNATES) - set(expected))
        for role in by_role:
            root = f"roles/{role}/{role}"
            script = Printed()
            script.feed(files[root + ".html"].decode())
            rows = csv_rows(root + ".csv")
            self.assertEqual(rows, [row for row in master if row["actor"] == role])
            self.assertEqual(script.spoken, [row["spoken"] for row in rows])
            for row in rows:
                key = Path(row["file"]).stem
                source = expected[key]
                self.assertEqual(row["script_hash"], inventory.digest(source))
                self.assertEqual(row["spoken"], source["text"])
                self.assertEqual(row["character"], source["speaker"])
                for name in ("situation", "prompt", "alternate", "direction"):
                    self.assertTrue(row[name], key)
                self.assertNotEqual(row["alternate"], row["direction"])
                self.assertEqual(row["take_a"], "A/" + key + ".wav")
                self.assertEqual(row["take_b"], "B/" + key + ".wav")
                self.assertGreaterEqual(float(row["reference_seconds"]), 1.72)
                self.assertIn(key, script.targets)


if __name__ == "__main__":
    unittest.main()
