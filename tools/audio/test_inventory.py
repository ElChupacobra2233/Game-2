"""Pre-import checks use disposable copies of real audio and sidecars."""
import json
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
import unittest

from inventory import ROOT, inventory


class InventoryTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.takes = self.root / "tools/audio"
        self.takes.mkdir(parents=True)
        self.opening = self.bank("sim/lines.json", "vo", "takes.json", "handover")
        self.bank("sound/coda.json", "coda", "coda_takes.json", "coda_ora")
        self.line("bus_seat")
        self.field("beige_once")
        self.audio = self.root / "game/sound/vo/handover_0.ogg"
        self.sidecar = self.audio.with_suffix(".ogg.import")
        self.assertEqual((3, []), inventory(self.root, "demo"))

    def line(self, key):
        """One sound from the far end of an open line."""
        bank = Path("game/sound/line")
        (self.root / bank).mkdir(parents=True)
        for suffix in (".ogg", ".ogg.import"):
            shutil.copyfile(ROOT / bank / (key + suffix), self.root / bank / (key + suffix))
        self.wire = self.root / bank / (key + ".ogg")
        self.manifest = self.takes / "line_takes.json"
        entry = json.loads((ROOT / "tools/audio/line_takes.json").read_text())[key]
        self.manifest.write_text(json.dumps({key: entry}))
        shutil.copyfile(ROOT / entry["source"], self.root / entry["source"])

    def field(self, key):
        """One sound of the place with its register entry."""
        bank = Path("game/sound/field")
        (self.root / bank).mkdir(parents=True)
        for suffix in (".ogg", ".ogg.import"):
            shutil.copyfile(ROOT / bank / (key + suffix), self.root / bank / (key + suffix))
        self.bell = self.root / bank / (key + ".ogg")
        self.register = self.takes / "field_takes.json"
        self.entry = json.loads((ROOT / "tools/audio/field_takes.json").read_text())[key]
        self.register.write_text(json.dumps({key: self.entry}))
        shutil.copyfile(ROOT / self.entry["source"], self.root / self.entry["source"])

    def bank(self, name, folder, manifest, scene):
        source = ROOT / "game" / name
        dest = self.root / "game" / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        script = json.loads(dest.read_text()) if dest.exists() else {}
        script[scene] = [json.loads(source.read_text())[scene][0]]
        dest.write_text(json.dumps(script))
        key = scene + "_0"
        data = json.loads((ROOT / "tools/audio" / manifest).read_text())
        path = self.takes / manifest
        entries = json.loads(path.read_text()) if path.exists() else {}
        entries[key] = data[key]
        path.write_text(json.dumps(entries))
        bank = Path("game/sound") / folder
        (self.root / bank).mkdir(parents=True, exist_ok=True)
        for suffix in (".ogg", ".ogg.import"):
            shutil.copyfile(ROOT / bank / (key + suffix), self.root / bank / (key + suffix))
        return dest

    def errors(self, edition="demo"):
        return "\n".join(inventory(self.root, edition)[1])

    def test_missing_take_and_import(self):
        self.audio.unlink()
        self.sidecar.unlink()
        (self.takes / "takes.json").write_text("{}")
        errors = self.errors()
        self.assertIn("handover_0: missing .ogg\n", errors)
        self.assertIn("handover_0: missing .ogg.import", errors)
        self.assertIn("handover_0: missing from takes.json", errors)

    def test_changed_script_and_delivery(self):
        script = json.loads(self.opening.read_text())
        for field, value in (("text", "Revised."), ("delivery", "panic"), ("say", "New pronunciation")):
            with self.subTest(field=field):
                changed = dict(script["handover"][0], **{field: value})
                self.opening.write_text(json.dumps({"handover": [changed]}))
                self.assertIn("handover_0: stale script signature", self.errors())

    def test_invalid_recording_and_sidecar(self):
        self.audio.write_bytes(b"")
        original = self.sidecar.read_text()
        self.sidecar.write_text(original.replace("handover_0", "handover_1"))
        self.assertIn("invalid Ogg Vorbis", self.errors())
        self.assertIn("import points to the wrong recording", self.errors())
        self.sidecar.write_text(original.replace("loop=false", "loop=true"))
        self.assertIn("looping Vorbis", self.errors())
        self.sidecar.write_text("")
        self.assertIn("invalid .ogg.import", self.errors())

    def test_truncated_pages(self):
        recorded = self.audio.read_bytes()
        for cut in (44, len(recorded) // 2, len(recorded) - 1):
            with self.subTest(size=cut):
                self.audio.write_bytes(recorded[:cut])
                self.assertIn("invalid Ogg Vorbis", self.errors())
        # Removing an interior page leaves both the header and tail intact.
        second = recorded.index(b"OggS", 4)
        third = recorded.index(b"OggS", second + 4)
        self.audio.write_bytes(recorded[:second] + recorded[third:])
        self.assertIn("invalid Ogg Vorbis", self.errors())

    def test_substituted_recording(self):
        shutil.copyfile(ROOT / "game/sound/vo/handover_1.ogg", self.audio)
        self.assertIn("handover_0: wrong frame count", self.errors())

    def test_obsolete_take(self):
        shutil.copyfile(self.audio, self.audio.with_name("old_0.ogg"))
        self.assertIn("old_0.ogg: no matching script", self.errors())

    def test_far_end_of_the_line(self):
        entry = json.loads(self.manifest.read_text())["bus_seat"]
        for field in ("source", "licence"):
            with self.subTest(field=field):
                self.manifest.write_text(json.dumps({"bus_seat": dict(entry, **{field: ""})}))
                self.assertIn("line/bus_seat: no source or licence", self.errors())
        self.manifest.write_text("{}")
        self.assertIn("line/bus_seat.ogg: missing from line_takes.json", self.errors())
        self.manifest.write_text(json.dumps({"bus_seat": entry}))
        self.assertFalse(self.errors())
        recorded = self.wire.read_bytes()
        shutil.copyfile(ROOT / "game/sound/line/bus_gear.ogg", self.wire)
        self.assertIn("line/bus_seat: does not match", self.errors())
        self.wire.write_bytes(recorded[:-1])
        self.assertIn("line/bus_seat: invalid Ogg Vorbis", self.errors())
        self.wire.unlink()
        self.assertIn("line/bus_seat: missing .ogg", self.errors())

    def test_register_of_the_place(self):
        for field in ("source", "licence"):
            with self.subTest(field=field):
                self.register.write_text(json.dumps({"beige_once": dict(self.entry, **{field: ""})}))
                self.assertIn("field/beige_once: no source or licence", self.errors())
        self.register.write_text(json.dumps({"beige_once": self.entry}))
        self.assertFalse(self.errors())
        recorded = self.bell.read_bytes()
        shutil.copyfile(ROOT / "game/sound/field/beige.ogg", self.bell)
        self.assertIn("field/beige_once: does not match", self.errors())
        self.bell.write_bytes(recorded[:-1])
        self.assertIn("field/beige_once: invalid Ogg Vorbis", self.errors())
        self.bell.unlink()
        self.assertIn("field/beige_once: missing .ogg", self.errors())

    @unittest.skipUnless((ROOT / "game/campaign/lines.json").is_file(), "Standalone edition")
    def test_campaign_required_only_in_extended(self):
        self.bank("campaign/lines.json", "campaign/vo", "campaign_takes.json", "c4_ident_danger")
        self.assertEqual((4, []), inventory(self.root, "extended"))
        (self.root / "game/sound/campaign/vo/c4_ident_danger_0.ogg.import").unlink()
        self.assertIn("c4_ident_danger_0: missing .ogg.import", self.errors("extended"))
        self.assertFalse(self.errors())

    @unittest.skipUnless((ROOT / "game/campaign/lines.json").is_file(), "Standalone edition")
    def test_recut_caller_invalidates_both_grange_replies(self):
        for scene in ("c4_ident_danger", "c4_ident_kitchen", "c4_ident_stockyard"):
            self.bank("campaign/lines.json", "campaign/vo", "campaign_takes.json", scene)
        self.assertEqual((6, []), inventory(self.root, "extended"))
        path = self.root / "game/sound/campaign/vo/c4_ident_danger_0.ogg"
        with path.open("ab") as stream:
            stream.write(b"changed source")
        errors = self.errors("extended")
        for door in ("kitchen", "stockyard"):
            self.assertIn(f"c4_ident_{door}_0: stale replay of c4_ident_danger_0", errors)


if __name__ == "__main__":
    unittest.main()
