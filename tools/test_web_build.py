"""Check packaging, cache versions and failure handling without changing real builds."""
import hashlib
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import build_web


class WebBuildTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="atari web build ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in build_web.STATIC_FILES:
            dest = self.root / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(name, encoding="utf-8")
        self.index = (f'<main data-xex="./tetris.xex"><img src="./{build_web.PREVIEW}">'
                      '<a href="./tetris.xex">Download</a></main>')
        (self.root / "index.html").write_text(self.index, encoding="utf-8")
        self.image = b"game from source"
        self.labels = b"labels from source"
        self.fail = False

    def assemble(self, args, *, cwd, check):
        self.assertEqual(cwd, self.root)
        self.assertTrue(check)
        self.assertEqual(args[:2], ["path to assembler", "tetris.asm"])
        self.assertTrue(args[2].startswith("-o:"))
        self.assertTrue(args[3].startswith("-t:"))
        Path(args[2][3:]).write_bytes(self.image)
        if self.fail:
            raise subprocess.CalledProcessError(7, args)
        Path(args[3][3:]).write_bytes(self.labels)

    def build(self):
        with patch.object(subprocess, "run", side_effect=self.assemble):
            build_web.build(self.root, "path to assembler")

    def snapshot(self):
        return {p.relative_to(self.root): p.read_bytes() for p in self.root.rglob("*")
                if p.is_file()}

    def test_only_site_files_are_published_with_current_image_and_links(self):
        (self.root / "private.rom").write_bytes(b"private")
        (self.root / "web/vendor/local.rom").write_bytes(b"private")
        for image in (b"revision 1", b"revision 2"):
            self.image = image
            self.build()
            version = hashlib.sha256(image).hexdigest()[:16]
            site = self.root / "dist"
            index = (site / "index.html").read_text(encoding="utf-8")
            preview = build_web.PREVIEW
            preview_version = hashlib.sha256((site / preview).read_bytes()).hexdigest()[:16]
            expected = self.index.replace("tetris.xex", f"tetris.xex?v={version}")
            self.assertEqual(index, expected.replace(preview, f"{preview}?v={preview_version}"))
            self.assertEqual((self.root / "index.html").read_text(encoding="utf-8"), self.index)
            self.assertEqual((self.root / "tetris.lab").read_bytes(), self.labels)
            self.assertEqual((self.root / "tetris.xex").read_bytes(), image)
            self.assertEqual((site / "tetris.xex").read_bytes(), image)
            files = {f.relative_to(site).as_posix() for f in site.rglob("*") if f.is_file()}
            self.assertEqual(files, {*build_web.STATIC_FILES, "index.html", "tetris.xex"})
            (site / "obsolete.js").touch()

    def test_preview_change_updates_its_url_with_the_same_xex(self):
        indexes = []
        for data in (b"old preview", b"new preview"):
            (self.root / build_web.PREVIEW).write_bytes(data)
            self.build()
            index = (self.root / "dist/index.html").read_text(encoding="utf-8")
            digest = hashlib.sha256(data).hexdigest()[:16]
            self.assertIn(f'src="./{build_web.PREVIEW}?v={digest}"', index)
            indexes.append(index.replace(digest, "preview-version"))
        self.assertEqual(*indexes)

    def test_assembly_error_or_empty_output_preserves_previous_build(self):
        self.build()
        old = self.snapshot()
        self.image = b"partial new executable"
        self.fail = True
        with self.assertRaises(subprocess.CalledProcessError):
            self.build()
        self.assertEqual(self.snapshot(), old)
        self.fail = False
        self.labels = b""
        with self.assertRaisesRegex(OSError, "tetris.lab"):
            self.build()
        self.assertEqual(self.snapshot(), old)

    def test_missing_site_asset_fails_before_publication(self):
        self.build()
        (self.root / "web/vendor/LICENSE").unlink()
        old = self.snapshot()
        self.image = b"new executable"
        with self.assertRaises(FileNotFoundError):
            self.build()
        self.assertEqual(self.snapshot(), old)

    def test_publication_error_restores_earlier_outputs(self):
        self.build()
        (self.root / "tetris.xex").unlink()
        (self.root / "tetris.xex").mkdir()
        old = self.snapshot()
        self.labels = b"new symbols"
        with self.assertRaises(IsADirectoryError):
            self.build()
        self.assertEqual(self.snapshot(), old)


if __name__ == "__main__":
    unittest.main()
