import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import zipfile

import setup_godot as setup
import ww


class GodotSetupTests(unittest.TestCase):
    def test_pins_match_project_and_export_presets(self):
        self.assertEqual(setup.VERSION, ww.GODOT + "-stable")
        self.assertEqual(setup.DEST.name, "godot-" + ww.GODOT)
        project = (ww.PROJECT / "project.godot").read_text()
        self.assertIn(f'config/features=PackedStringArray("{ww.GODOT}",', project)
        presets = (ww.PROJECT / "export_presets.cfg").read_text()
        for template in setup.TEMPLATES:
            self.assertIn(f'../.tools/{setup.DEST.name}/templates/{template}', presets)

    def test_architecture_specific_archives(self):
        for system, machine, suffix in [
            ("Darwin", "arm64", "macos.arm64.zip"),
            ("Darwin", "x86_64", "macos.x86_64.zip"),
            ("Linux", "x86_64", "linux.x86_64.zip"),
            ("Windows", "AMD64", "win64.exe.zip"),
        ]:
            with self.subTest(system=system, machine=machine):
                self.assertEqual(setup.editor_suffix(system, machine), suffix)
                self.assertEqual(len(bytes.fromhex(setup.SHA512[suffix])), 64)
        with self.assertRaises(SystemExit):
            setup.editor_suffix("Linux", "arm64")

    def test_invalid_download_rejected(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(setup.subprocess, "run"):
            suffix = "linux.x86_64.zip"
            (Path(tmp) / f"Godot_v{setup.VERSION}_{suffix}").write_bytes(b"invalid")
            with self.assertRaisesRegex(SystemExit, "verification"):
                setup.download(suffix, Path(tmp))

    def test_templates_only_install_desktop_releases(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            archive = folder / "export.tpz"
            with zipfile.ZipFile(archive, "w") as z:
                for name in (*setup.TEMPLATES, "unused"):
                    z.writestr("templates/" + name, b"template")
            with patch.object(setup, "DEST", folder / "install"), patch.object(
                    setup, "download", return_value=archive) as download:
                setup.DEST.mkdir()
                setup.install_templates(folder)
                setup.install_templates(folder)
                download.assert_called_once()
                self.assertEqual({p.name for p in (setup.DEST / "templates").iterdir()},
                                 set(setup.TEMPLATES))
