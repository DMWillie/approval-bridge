import importlib.util
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("source_package", Path(__file__).resolve().parents[1] / "tools/source_package.py")
package = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(package)


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parents[1] / "build")
        self.root = Path(self.directory.name)
        for name in package.TOP_FILES:
            (self.root / name).write_text("safe\n")
        for tree in package.TREES:
            (self.root / tree).mkdir()

    def tearDown(self):
        self.directory.cleanup()

    def test_top_level_private_material_rejected(self):
        (self.root / "README.md").write_text("-----BEGIN " + "RSA PRIVATE KEY-----")
        with self.assertRaisesRegex(ValueError, "Private key"):
            package.source_files(self.root)

    def test_top_level_internal_domain_rejected(self):
        (self.root / "NOTICE").write_text("private." + "woa" + ".com")
        with self.assertRaisesRegex(ValueError, "Internal"):
            package.source_files(self.root)

    def test_home_path_rejected(self):
        (self.root / "Makefile").write_text(str(Path.home()))
        with self.assertRaisesRegex(ValueError, "home path"):
            package.source_files(self.root)

    def test_runtime_and_binary_excluded(self):
        (self.root / "build").mkdir()
        (self.root / "build/client").write_bytes(b"\x00")
        (self.root / "status.json").write_text("private")
        paths = package.source_files(self.root)
        self.assertEqual(len(paths), len(package.TOP_FILES))

    def test_symlink_rejected(self):
        (self.root / "Sources/alias.swift").symlink_to(self.root / "README.md")
        with self.assertRaisesRegex(ValueError, "Symlink"):
            package.source_files(self.root)

    def test_unexpected_artifact_rejected(self):
        (self.root / "Sources/config.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            package.source_files(self.root)


if __name__ == "__main__":
    unittest.main()
