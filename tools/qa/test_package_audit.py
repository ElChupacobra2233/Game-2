"""Tiny inert fixtures for the optional desktop audit. No Godot, Git or real builds."""
from contextlib import redirect_stdout
from hashlib import sha256
import io
from pathlib import Path
import stat
import struct
from subprocess import CompletedProcess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from zipfile import ZipFile, ZipInfo

import package_audit as audit


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.enterContext(patch.object(audit, "MIN_BYTES", 16))
        self.enterContext(redirect_stdout(io.StringIO()))
        self.prefix = "HighWaterHotline-Demo-01234567"
        self.texts = {"Notices/ENGINE.txt": b"notice", "PLAY.txt": b"guide"}
        self.pack = struct.pack("<4s4I", b"GDPC", 3, 4, 7, 2)
        self.elf = b"\x7fELF\x02\x01" + bytes(12) + b"\x3e\0"
        self.pe = b"MZ" + bytes(58) + struct.pack("<I", 64) + b"PE\0\0\x64\x86" + bytes(18) + b"\x0b\x02"

    def archive(self, platform="Linux", *, mode=stat.S_IFREG | 0o755, header=None, pack=None, extra=None):
        path = self.root / f"{self.prefix}-{platform}-x64.zip"
        info = ZipInfo(audit.FOLDER + audit.PLATFORMS[platform])
        info.external_attr = mode << 16
        with ZipFile(path, "w") as z:
            z.writestr(info, header or (self.elf if platform == "Linux" else self.pe))
            z.writestr(audit.FOLDER + audit.PACK, pack or self.pack)
            for name, text in self.texts.items():
                z.writestr(audit.FOLDER + name, text)
            if extra:
                z.writestr(extra, "unexpected")
        return path, sha256(path.read_bytes()).hexdigest()

    def test_pair(self):
        lines = []
        for platform in audit.PLATFORMS:
            path, digest = self.archive(platform)
            lines.append(f"{digest}  {path.name}\n")
            target = self.root / (platform + ".pck")
            audit.check_archive(path, digest, platform, self.texts, target)
            self.assertEqual(self.pack, target.read_bytes())
        manifest = self.root / (self.prefix + "-SHA256SUMS.txt")
        manifest.write_text("".join(lines))
        self.assertEqual(len(audit.checksums(self.root, self.prefix)), 2)
        for wrong in [lines[0], lines[0] * 2, "".join(lines).replace("  ", "  ../"), "!" + "".join(lines)[1:]]:
            manifest.write_text(wrong)
            with self.assertRaises(ValueError):
                audit.checksums(self.root, self.prefix)

    def test_bad_members(self):
        for options, error in [
            ({"mode": 0o644}, "execute"), ({"mode": stat.S_IFLNK | 0o777}, "Unsafe"),
            ({"extra": "../outside"}, "Unexpected"), ({"header": self.pe}, "Linux"),
            ({"pack": self.pack[:-1] + b"x"}, "4.7.2"),
        ]:
            path, digest = self.archive(**options)
            with self.subTest(error), self.assertRaisesRegex(ValueError, error):
                audit.check_archive(path, digest, "Linux", self.texts, self.root / error)
        with self.assertRaisesRegex(ValueError, "Windows"):
            audit.check_binary("Windows", 0o644, self.elf)

    def test_wrong_digest_or_text(self):
        path, digest = self.archive()
        with self.assertRaisesRegex(ValueError, "Checksum"):
            audit.check_archive(path, "0" * 64, "Linux", self.texts, self.root / "pack")
        for name in self.texts:
            with self.assertRaisesRegex(ValueError, "Incorrect"):
                audit.check_archive(path, digest, "Linux", {**self.texts, name: b"other"}, self.root / "pack")

    def test_pinned_inputs(self):
        files = {"docs/PLAY.txt": b"{edition}: {executable}", "docs/EXTENDED.txt": b"Line room",
                 "game/sim/lines.json": b'{"one":[1]}', "game/sound/coda.json": b'{"two":[2]}',
                 "game/campaign/lines.json": b'{"one":[1],"three":[1,2]}'}
        def read(name):
            return files.get(name, b"{}")

        for edition, expected, count in [("demo", 3, 2), ("extended", 7, 4)]:
            guide = audit.guide(read, "abcdef", edition, "app")
            self.assertIn(b"app\nRevision abcdef\n", guide)
            self.assertEqual(edition == "extended", b"Line room" in guide)
            signatures, actual = audit.resources(read, edition)
            self.assertEqual((expected, count), (len(signatures), actual))

    def test_missing_or_misleading_pass(self):
        for status, text in [(1, "PASS"), (0, "PASS\nERROR: unexpected"), (0, "partial")]:
            result = CompletedProcess([], status, text)
            with patch.object(audit.subprocess, "run", return_value=result), self.assertRaises(ValueError):
                audit.run_engine("fake", self.root, 1, [], "^PASS$")


if __name__ == "__main__":
    unittest.main()
