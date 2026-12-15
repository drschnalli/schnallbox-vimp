"""Offline smoke tests. No game files or network required."""
import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
import launch


class LauncherTest(unittest.TestCase):
    def test_validate_profile(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for item in ("tools/macos/vodka.sh", "target/x86_64-pc-windows-gnullvm/release/vodka.exe", "game.exe"):
                file = root / item
                file.parent.mkdir(parents=True, exist_ok=True)
                file.touch()
            mods = root / "mods"
            mods.mkdir()
            pins = {}
            for name in launch.REQUIRED:
                (mods / name).write_bytes(b"fixture")
                pins[name] = hashlib.sha256(b"fixture").hexdigest()
            config = dict(vodka=tmp, game=str(root / "game.exe"), wine="/bin/sh",
                          profiles={"test": dict(mods=str(mods), sha256=pins)})
            with patch.object(launch, "choose", return_value=("test", {})):
                cmd, env, cwd = launch.prepare(config, [])
                self.assertEqual(cwd, root)
                self.assertIn("series-s", cmd)
                self.assertEqual(env["LARP_NO_MODS"], "0")
                (mods / next(iter(pins))).write_bytes(b"changed")
                with self.assertRaises(SystemExit):
                    launch.prepare(config, [])

    def test_stale_selection(self):
        with self.assertRaises(SystemExit):
            launch.catalog.select([], "example.org:30120", "invalid")


if __name__ == "__main__":
    unittest.main()
