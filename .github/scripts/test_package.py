from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

from package import ADDON, ROOT, TOC, build_package


class PackageTests(unittest.TestCase):
    def test_archive_layout_and_exact_tag_version(self):
        original_toc = TOC.read_bytes()
        for version in ("v1.2.3", "release/1.2.3-beta.1"):
            with self.subTest(version=version), tempfile.TemporaryDirectory() as directory:
                output = Path(directory) / "dist" / "ForeverGearSwitcher.zip"
                build_package(version, output)
                with ZipFile(output) as archive:
                    expected = {
                        path.relative_to(ROOT).as_posix()
                        for path in ADDON.rglob("*")
                        if path.is_file()
                    }
                    self.assertEqual(set(archive.namelist()), expected)
                    toc = archive.read("ForeverGearSwitcher/ForeverGearSwitcher.toc")
                    self.assertIn(f"## Version: {version}\n".encode(), toc)
                    self.assertIn(b"## Interface: 16001\n", toc)
                    lua = "ForeverGearSwitcher/ForeverGearSwitcher.lua"
                    self.assertEqual(archive.read(lua), (ROOT / lua).read_bytes())
                self.assertEqual(TOC.read_bytes(), original_toc)

    def test_rejects_empty_or_multiline_versions(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "addon.zip"
            for version in ("", "v1\n## Interface: 0", "v1\rbroken"):
                with self.subTest(version=version), self.assertRaises(ValueError):
                    build_package(version, output)
            self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
