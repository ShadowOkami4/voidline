#!/usr/bin/env python3
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("gaming", Path(__file__).resolve().parents[1] / "shell/gaming-tools.py")
gaming = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gaming)

class Detection(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        env = patch.dict(os.environ, {"XDG_CONFIG_HOME": str(self.home / ".config"),
                                     "XDG_DATA_HOME": str(self.home / ".local/share")})
        env.start()
        self.addCleanup(env.stop)

    def scan(self, path=""):
        return gaming.scan(path, self.home, [self.home])

    def layer(self, version=2):
        folder = self.home / "vulkan/implicit_layer.d"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "test.json").write_text(json.dumps({"layer": {
            "name": "VK_LAYER_LSFGVK_frame_generation" if version == 2 else "VK_LAYER_LS_frame_generation"}}))

    def test_commands(self):
        with patch.object(gaming.shutil, "which", side_effect=lambda name: "/bin/tool" if name in ("gamemoderun", "gamescope") else None):
            result = self.scan()["tools"]
        self.assertTrue(result["gamemode"])
        self.assertTrue(result["gamescope"])
        self.assertFalse(result["mangohud"])
        self.assertFalse(result["lsfg"])

    def test_manual_dll(self):
        self.layer()
        dll = self.home / "it's a path" / "lsfg-vk.dll"
        dll.parent.mkdir()
        dll.write_bytes(b"MZ test")
        self.assertEqual(self.scan(str(dll))["dll"], str(dll))
        self.assertTrue(self.scan(str(dll) + ".missing")["error"])
        dll.write_bytes(b"")
        self.assertFalse(self.scan(str(dll))["dll"])

    def test_extra_steam_library(self):
        self.layer()
        steamapps = self.home / ".local/share/Steam/steamapps"
        steamapps.mkdir(parents=True)
        extra = self.home / "another library"
        (steamapps / "libraryfolders.vdf").write_text('"path" "' + str(extra) + '"')
        folder = extra / "steamapps/common/Lossless Scaling"
        folder.mkdir(parents=True)
        dll = folder / "lsfg-vk.dll"
        dll.write_bytes(b"MZ test")
        self.assertEqual(self.scan()["dll"], str(dll))

    def test_legacy_and_broken_config(self):
        self.layer(1)
        self.assertEqual(self.scan()["version"], 1)
        conf = self.home / ".config/lsfg-vk/conf.toml"
        conf.parent.mkdir(parents=True)
        conf.write_text("invalid [")
        self.assertTrue(self.scan()["error"])

unittest.main()
