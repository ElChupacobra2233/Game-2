"""Verify private actor exports and offline replacement from a synthetic WAV fixture."""
from __future__ import annotations

import csv
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import numpy as np
import soundfile as sf

import actors
import dsp as d
import mix
import sessions


class Sessions(unittest.TestCase):
    def setUp(self):
        work = TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.folder = Path(work.name)
        self.file = self.folder / "coda_present_0.wav"
        self.entry = {"speaker": "You", "channel": "local", "text": "Present."}
        t = np.arange(48000)/48000
        self.tone = .12 * np.sin(2*np.pi*321*t) * np.sin(np.pi*t)**2
        sf.write(self.file, self.tone, 48000)

    def test_actor_sheets(self):
        extended = actors.CAMPAIGN.exists()
        expected = {f"{scene}_{i}.wav" for full, coda in [(False, False), (False, True), (extended, False)]
                    for scene, i, entry in actors.cue_sheet(full, coda) if entry["speaker"]}
        sessions.write(self.folder, sessions.rows(extended))
        names = []
        for sheet in self.folder.glob("*.csv"):
            with sheet.open(encoding="utf-8-sig") as handle:
                for line in csv.DictReader(handle):
                    self.assertEqual(line["actor"], sessions.actor_name(line["character"]))
                    self.assertEqual(sheet.stem, line["actor"])
                    self.assertTrue(line["spoken"].strip())
                    names.append(line["file"])
        self.assertEqual(len(names), len(expected))
        self.assertEqual(set(names), expected)

    def test_pickup_directions_follow_the_line(self):
        rows = {Path(row["file"]).stem: row for row in sessions.rows()}
        for key, direction in sessions.TAKE_DIRECTION.items():
            self.assertEqual(rows[key]["direction"], direction, key)
        self.assertEqual(rows["bus_saved_1"]["direction"], sessions.DIRECTION["bus_saved"])
        for key in mix.passenger.LATCH:
            self.assertIn("1.78", rows[key]["direction"], key)
        self.assertNotEqual(rows["cross_cider_0"]["direction"], rows["bus_warn_0"]["direction"])

    @unittest.skipUnless(actors.CAMPAIGN.exists(), "Campaign source is optional in demo builds")
    def test_campaign_context(self):
        rows = {row["scene"]: row for row in sessions.rows(True) if row["chapter"].isdigit()}
        for scene, row in rows.items():
            self.assertTrue(row["situation"] and row["prompt"], scene)
        cases = json.loads((actors.CAMPAIGN.parent / "cases.json").read_text())
        for case in cases:
            for choice in case.get("choices", []):
                if scene := choice.get("voice"):
                    self.assertIn(choice["label"], rows[scene]["prompt"])
                if scene := choice.get("confirmed_voice"):
                    self.assertIn(choice["label"], rows[scene]["prompt"])
                    self.assertEqual(rows[scene]["situation"], case["goal"])
        self.assertIn(rows["c6_end_long_book"]["spoken"], rows["c6_readback"]["preceding"])
        self.assertIn(rows["c6_readback"]["spoken"], rows["c6_end_long_book"]["following"])
        for scene in sessions.CASSETTE:
            self.assertEqual(rows[scene]["channel"], "tape")
        for caller, reply in zip(sessions.CASSETTE[::2], sessions.CASSETTE[1::2]):
            self.assertIn(rows[caller]["spoken"], rows[reply]["preceding"])
            self.assertIn(rows[reply]["spoken"], rows[caller]["following"])
        for call in json.loads((actors.CAMPAIGN.parent / "checkins.json").read_text()):
            for branch in call["variants"]:
                self.assertEqual(rows[branch["scene"]]["prompt"], call["label"])
        for call in json.loads((actors.CAMPAIGN.parent / "callbacks.json").read_text()):
            for branch in call["variants"]:
                self.assertIn(branch["number"], rows[branch["scene"]]["prompt"])

    def test_selected_directions(self):
        cues = {f"{scene}_{i}": entry for scene, i, entry in actors.cue_sheet()}
        cues.update({f"{scene}_{i}": entry for scene, i, entry in actors.cue_sheet(coda=True)})
        if actors.CAMPAIGN.exists():
            cues.update({f"{scene}_{i}": entry for scene, i, entry in actors.cue_sheet(True)})
        for key, (_, words) in mix.MASTERS.items():
            if key.startswith(mix.CHAPTERS) and not actors.CAMPAIGN.exists():
                continue
            self.assertEqual(words, cues[key]["text"], key)
        studio = SimpleNamespace(folder=self.folder)
        key = "bus_river_3"
        root = self.folder / "selected_sources"
        source = f"audio/{mix.MASTERS[key][0]}_prechannel.wav"
        self.assertIsNone(mix.master_take(studio, key, cues[key]))
        (root / "audio").mkdir(parents=True)
        sf.write(root / source, self.tone, d.SR, subtype="DOUBLE")
        digest = hashlib.sha256((root / source).read_bytes()).hexdigest()
        (root / "SHA256SUMS").write_text(f"{digest}  {source}\n")
        np.testing.assert_array_equal(mix.master_take(studio, key, cues[key]), self.tone)
        with self.assertRaisesRegex(ValueError, "changed line"):
            mix.master_take(studio, key, {"text": "A different call."})
        sf.write(root / source, self.tone*.5, d.SR)
        with self.assertRaisesRegex(ValueError, "private master"):
            mix.master_take(studio, key, cues[key])

    def test_visitor_master_stays_local(self):
        # The handset treatment would smear the quiet crossing and narrow
        # the second position back to the first one's frequency range.
        line = json.loads(actors.SCRIPT.read_text())["behind"][0]
        local = d.zero(4.2)
        d.add(local, self.tone[::2], .175)
        d.add(local, self.tone[::2], 2.445)
        with patch.object(mix, "DUBS", self.folder), \
                patch.object(mix, "master_take", return_value=local), \
                patch.object(mix, "channel", side_effect=AssertionError("Handset applied")):
            result = mix.mix(None, "behind", "behind_0", line)
        self.assertEqual(result["frames"], len(local))
        encoded, _ = sf.read(self.folder / "behind_0.ogg")
        self.assertLess(encoded[round(1.64*d.SR):round(2.24*d.SR)].std(), .0001)

    def test_offline_replacement(self):
        with patch.object(mix, "CODA_DUBS", self.folder), \
                patch.object(mix.distress, "direct", side_effect=AssertionError("Acted twice")):
            result = mix.mix(None, "coda_present", self.file.stem, self.entry, self.file)
        ogg = self.file.with_suffix(".ogg")
        x, rate = sf.read(ogg)
        self.assertEqual(rate, d.SR)
        self.assertEqual(result["frames"], len(x))
        self.assertGreaterEqual(len(x), int(d.SR*1.72))
        self.assertEqual(result["recording"], hashlib.sha256(self.file.read_bytes()).hexdigest())
        self.assertEqual(np.argmax(abs(np.fft.rfft(x[:rate], rate))), 321)
        self.assertFalse(mix.should_render(self.file.stem, self.entry, result, ogg, self.file, True))
        self.assertFalse(mix.should_render(self.file.stem, self.entry, result, ogg, None, True))
        with self.assertRaises(ValueError):
            mix.should_render(self.file.stem, self.entry, result, ogg, None, False)
        with self.assertRaises(ValueError):
            mix.should_render(self.file.stem, self.entry, {}, ogg, None, True, recorded_only=True)
        sf.write(self.file, self.tone*.5, 48000)
        self.assertTrue(mix.should_render(self.file.stem, self.entry, result, ogg, self.file, True))

    def test_invalid_files(self):
        for audio in [np.zeros(48000), np.full(48000, np.nan), np.column_stack([self.tone, self.tone])]:
            sf.write(self.file, audio, 48000, subtype="FLOAT")
            with self.assertRaises(ValueError):
                mix.dry_take(self.file)
        with self.assertRaises(ValueError):
            mix.mix(None, "coda_present", self.file.stem, {"speaker":"", "cue":"drip"}, self.file)


if __name__ == "__main__":
    unittest.main()
