#!/usr/bin/env python3
"""Steam library and Wallpaper Engine detection (shell/wallpaper-engine.py)."""
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("engine", Path(__file__).resolve().parents[1] / "shell/wallpaper-engine.py")
engine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine)


class Detection(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / "home"
        self.drive = self.root / "games/SteamLibrary"
        env = patch.dict(os.environ, {"XDG_DATA_HOME": str(self.home / ".local/share")})
        env.start()
        self.addCleanup(env.stop)
        steam = self.home / ".local/share/Steam"
        (steam / "steamapps").mkdir(parents=True)
        # Steam lists its libraries, one of them on another drive, and one gone.
        (steam / "steamapps/libraryfolders.vdf").write_text(
            '"libraryfolders"\n{\n "0"\n {\n  "path"  "%s"\n }\n "1"\n {\n  "path"  "%s"\n }\n "2"\n {\n  "path"  "%s"\n }\n}\n'
            % (steam, self.drive, self.root / "unplugged/SteamLibrary"))
        (self.drive / "steamapps/common/wallpaper_engine/projects/defaultprojects").mkdir(parents=True)
        self.qml = self.root / "qml"
        (self.qml / "QtMultimedia").mkdir(parents=True)

    def item(self, folder, meta, files=()):
        folder.mkdir(parents=True)
        if meta is not None:
            (folder / "project.json").write_text(json.dumps(meta), encoding="utf-8")
        for name in files:
            (folder / name).write_text("x")
        return folder

    def workshop(self, name):
        return self.drive / "steamapps/workshop/content/431960" / name

    def scan(self, video=True, renderer=False):
        with patch("shutil.which", return_value="/usr/bin/linux-wallpaperengine" if renderer else None):
            return engine.scan(self.home, [self.qml] if video else [self.root / "none"])

    def test_libraries_on_every_drive(self):
        result = self.scan()
        paths = {lib["path"]: lib for lib in result["libraries"]}
        self.assertIn(str(self.drive), paths)
        self.assertTrue(paths[str(self.drive)]["engine"])
        self.assertFalse(paths[str(self.root / "unplugged/SteamLibrary")]["present"])
        self.assertEqual(result["engine"], str(self.drive / "steamapps/common/wallpaper_engine"))
        # The same library reached two ways is listed once.
        self.assertEqual(len(result["libraries"]), 3)

    def test_found_versus_ready(self):
        self.item(self.workshop("1"), {"title": "Clip", "type": "video", "file": "clip.mp4", "preview": "preview.jpg"},
                  ["clip.mp4", "preview.jpg"])
        self.item(self.workshop("2"), {"title": "Scene", "type": "scene", "file": "scene.json"}, ["scene.json", "preview.gif"])
        self.item(self.workshop("3"), {"title": "App", "type": "application", "file": "a.exe"})
        self.item(self.workshop("4"), {"title": "Gone", "type": "video", "file": "missing.mp4"})
        self.item(self.workshop("5"), None)
        self.item(self.drive / "steamapps/common/wallpaper_engine/projects/defaultprojects/official",
                  {"title": "Official", "file": "official.json", "preview": "preview.jpg"}, ["official.json", "preview.jpg"])
        items = {i["title"]: i for i in self.scan()["items"]}
        self.assertEqual(items["Clip"]["state"], "ready")
        self.assertTrue(items["Clip"]["preview"].endswith("preview.jpg"))
        self.assertEqual(items["Scene"]["state"], "renderer")
        self.assertTrue(items["Scene"]["preview"].endswith("preview.gif"))
        self.assertEqual(items["App"]["state"], "unsupported")
        self.assertEqual(items["Gone"]["state"], "unsupported")
        self.assertEqual(items["5"]["state"], "unsupported")
        # No type, but a scene by its files.
        self.assertEqual(items["Official"]["kind"], "scene")
        self.assertEqual(items["Official"]["origin"], "default")

    def test_videos_need_qt_multimedia(self):
        self.item(self.workshop("1"), {"title": "Clip", "type": "video", "file": "clip.mp4"}, ["clip.mp4"])
        item = self.scan(video=False)["items"][0]
        self.assertEqual(item["state"], "renderer")
        self.assertIn("qt6-multimedia", item["reason"])

    def test_scenes_ready_with_renderer_and_assets(self):
        self.item(self.workshop("2"), {"title": "Scene", "type": "scene", "file": "scene.json"}, ["scene.json"])
        self.item(self.workshop("3"), {"title": "Page", "type": "web", "file": "index.html"}, ["index.html"])
        result = self.scan(renderer=True)
        items = {i["title"]: i for i in result["items"]}
        # Without the assets folder of the Wallpaper Engine app, scenes cannot draw.
        self.assertEqual(items["Scene"]["state"], "renderer")
        self.assertIn("assets", items["Scene"]["reason"])
        self.assertEqual(items["Page"]["state"], "ready")
        (self.drive / "steamapps/common/wallpaper_engine/assets").mkdir()
        result = self.scan(renderer=True)
        self.assertEqual({i["title"]: i["state"] for i in result["items"]}["Scene"], "ready")
        self.assertEqual(result["assets"], str(self.drive / "steamapps/common/wallpaper_engine/assets"))

    def test_settings_of_a_wallpaper(self):
        self.item(self.workshop("2"), {"title": "Scene", "type": "scene", "file": "scene.json", "general": {"properties": {
            "schemecolor": {"type": "color", "text": "ui_browse_properties_scheme_color", "value": "0 0 0", "order": 0},
            "bloom": {"type": "bool", "text": "<b>Bloom</b>", "value": 1, "order": 2},
            "strength": {"type": "slider", "text": "Strength", "min": 0, "max": 2, "step": 0.1, "value": 1,
                         "condition": "bloom.value == true", "order": 3},
            "mode": {"type": "combo", "text": "Mode", "value": 1, "options": [{"label": "A", "value": 0}, {"label": "B", "value": 1}], "order": 4},
            "note": {"type": "text", "text": "<hr>Support me", "order": 1},
            "head": {"type": "text", "text": "<h2>Look</h2>", "order": 3.5},
            "picture": {"type": "text", "text": "<h1><img src=\"https://example.com/a.gif\"></h1>", "order": 3.6},
            "image": {"type": "scenetexture", "text": "Image", "value": "", "order": 5}}}}, ["scene.json"])
        props = self.scan()["items"][0]["properties"]
        self.assertEqual([p["key"] for p in props], ["bloom", "strength", "head", "mode"])
        # Headings group the settings after them; notes and pictures are left out.
        self.assertEqual({k: props[2][k] for k in ("type", "label", "level")}, {"type": "group", "label": "Look", "level": 2})
        props = [p for p in props if p["type"] != "group"]
        self.assertEqual(props[0]["label"], "Bloom")
        self.assertIs(props[0]["value"], True)
        self.assertEqual((props[1]["min"], props[1]["max"], props[1]["step"]), (0.0, 2.0, 0.1))
        self.assertEqual(props[1]["condition"], "bloom.value == true")
        self.assertEqual(props[2]["value"], "1")
        self.assertEqual(props[2]["options"][1], {"value": "1", "label": "B"})

    def test_corrected_copy_of_the_assets(self):
        src, dst = self.root / "assets", self.root / "cache/assets"
        (src / "shaders").mkdir(parents=True)
        (src / "shaders/common_softblending.h").write_text(
            "float ComputeSoftBlend(vec4 c) { return texSample2D(SOFTBLEND_DEPTH_SAMPLER, c.xy).r; }")
        (src / "models").mkdir()
        (src / "models/a.json").write_text("{}")
        self.assertEqual(engine.prepare_assets(src, dst), str(dst))
        fixed = (dst / "shaders/common_softblending.h").read_text()
        self.assertIn("return 1.0;", fixed)
        self.assertNotIn("SOFTBLEND_DEPTH_SAMPLER,", fixed)
        self.assertFalse((dst / "models/a.json").is_symlink())
        # Steam's own file is untouched; a removed file leaves the copy too.
        self.assertIn("SOFTBLEND_DEPTH_SAMPLER", (src / "shaders/common_softblending.h").read_text())
        (src / "models/a.json").unlink()
        engine.prepare_assets(src, dst)
        self.assertFalse((dst / "models/a.json").exists())

    def test_particle_children_become_objects(self):
        with tempfile.TemporaryDirectory() as tmp:
            scene = Path(tmp, "123")
            scene.mkdir()
            fog = {"objects": [{"id": 4, "name": "Fog", "origin": "10 20 0", "particle": "particles/storm.json",
                                "visible": {"user": "fog", "value": True}}]}
            files = [("scene.json", json.dumps(fog).encode()),
                     ("particles/storm.json", json.dumps({"children": [{"name": "particles/mist.json", "origin": "0 5 0"}]}).encode()),
                     ("particles/mist.json", b"{}")]
            engine.write_pkg(scene / "scene.pkg", b"PKGV0023", files)
            out = Path(engine.prepare_scene(scene, Path(tmp, "cache")))
            self.assertEqual(out, Path(tmp, "cache", "123"))
            magic, copied = engine.read_pkg(out / "scene.pkg")
            objects = json.loads(dict(copied)["scene.json"])["objects"]
            self.assertEqual(magic, b"PKGV0023")
            self.assertEqual(len(objects), 2)
            child = objects[1]
            self.assertEqual(child["particle"], "particles/mist.json")
            self.assertEqual(child["visible"], {"user": "fog", "value": True})
            self.assertEqual([float(v) for v in child["origin"].split()], [10, 25, 0])
            # Nothing to add: the wallpaper's own folder is used.
            plain = Path(tmp, "456")
            plain.mkdir()
            (plain / "scene.json").write_text(json.dumps({"objects": [{"id": 1, "image": "x.json"}]}))
            self.assertEqual(engine.prepare_scene(plain, Path(tmp, "cache")), str(plain))

    def test_no_steam(self):
        with patch.dict(os.environ, {"XDG_DATA_HOME": str(self.root / "nobody/.local/share")}):
            result = engine.scan(self.root / "nobody", [self.qml])
        self.assertEqual(result["libraries"], [])
        self.assertEqual(result["items"], [])


if __name__ == "__main__":
    unittest.main()
