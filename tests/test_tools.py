"""Exercise build guards with temporary fixtures. No game or signing key required."""
import ast
import datetime
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "tools")]
import convert_app
import macho
import prepare


class BuildTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()

    def test_source_and_documentation(self):
        for pattern in ("*.py", "tools/*.py", "tests/*.py"):
            for path in ROOT.glob(pattern):
                ast.parse(path.read_text())
        self.assertIn("groups", json.loads((ROOT / "icon.json").read_text()))
        if (ROOT / "README.md").is_file():
            for example in re.findall(r"^\x60{3}sh\n(.*?)^\x60{3}", (ROOT / "README.md").read_text(), re.M | re.S):
                subprocess.run(["bash", "-n"], input=example, text=True, check=True)

    def test_foreign_game_version(self):
        (self.root / "data").mkdir()
        app = self.root / "fm.app"
        exe = app / "Contents" / "MacOS" / "fm"
        exe.parent.mkdir(parents=True)
        exe.write_text("synthetic input")
        result = subprocess.run(
            ["bash", str(ROOT / "build.sh"), str(app)], text=True, capture_output=True,
            env=dict(os.environ, FM24_HOME=str(self.root)))
        self.assertEqual(result.returncode, 2)
        self.assertIn("Unsupported game executable", result.stderr)

    def test_framework_links(self):
        fw = self.root / "Sample.framework"
        current = fw / "Versions" / "Current"
        (fw / "Versions" / "A").mkdir(parents=True)
        current.symlink_to("A")
        convert_app.validate_staging(fw)
        current.unlink()
        current.symlink_to("../../")
        with self.assertRaises(SystemExit):
            convert_app.validate_staging(fw)
        with self.assertRaises(SystemExit):
            convert_app.flatten_framework(str(fw))

    def test_incomplete_binary(self):
        path = self.root / "short"
        path.write_bytes(b"short")
        with self.assertRaises(ValueError):
            macho.align_string_pool(path)

    def test_no_signing_inputs(self):
        with self.assertRaisesRegex(SystemExit, "embedded profile"):
            prepare.prepare(self.root, self.root)

    def test_expired_or_mismatched_profile(self):
        app = self.root / "Development.app"
        app.mkdir()
        (app / "embedded.mobileprovision").write_bytes(b"fixture")
        (app / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleIdentifier": "example.local.app",
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
        }))
        now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
        for days, reason in ((-1, "expired"), (1, "must match")):
            profile = {"Entitlements": {"get-task-allow": True}, "ProvisionedDevices": ["test"],
                       "ExpirationDate": now + datetime.timedelta(days=days), "TeamIdentifier": ["other"]}
            replies = [b"", plistlib.dumps(profile), plistlib.dumps({"get-task-allow": True})]
            with patch.object(prepare, "output", side_effect=replies):
                with self.assertRaisesRegex(SystemExit, reason):
                    prepare.prepare(app, self.root)
        self.assertFalse((self.root / "identity").exists())


if __name__ == "__main__":
    unittest.main()
