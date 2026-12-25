#!/usr/bin/env python3
"""Read installed gaming tools and LSFG profiles without changing their settings."""
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tomllib

def scan(manual="", home=None, layer_roots=None):
    home = home or Path.home()
    config = Path(os.environ.get("XDG_CONFIG_HOME", home / ".config"))
    data = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share"))
    tools = {name: shutil.which(binary) is not None for name, binary in
             [("gamemode", "gamemoderun"), ("mangohud", "mangohud"), ("gamescope", "gamescope")]}
    layer_version = 0
    for base in (layer_roots if layer_roots is not None else [data, config, Path("/usr/local/share"), Path("/usr/share"), Path("/etc")]):
        for manifest in (base / "vulkan/implicit_layer.d").glob("*.json"):
            try:
                layer = json.loads(manifest.read_text()).get("layer", {})
                name = layer.get("name", "")
                if name in ("VK_LAYER_LSFGVK_frame_generation", "VK_LAYER_LS_frame_generation"):
                    layer_version = max(layer_version, 2 if "LSFGVK" in name else 1)
            except (OSError, ValueError):
                continue
    tools["lsfg"] = layer_version > 0
    tools["lsfgui"] = shutil.which("lsfg-vk-ui") is not None
    profiles, candidates, error = [], [], ""
    conf = config / "lsfg-vk/conf.toml"
    if conf.exists():
        try:
            settings = tomllib.loads(conf.read_text())
            custom = settings.get("global", {}).get("dll")
            if custom:
                candidates.append(Path(custom).expanduser())
            for profile in settings.get("profile", settings.get("game", [])):
                name = profile.get("name" if layer_version == 2 else "exe")
                if isinstance(name, str) and name:
                    profiles.append(name)
        except (OSError, ValueError) as exc:
            error = str(exc)
    manual = manual.strip()
    libs = set()
    for steam in [data / "Steam", home / ".steam/steam", home / ".var/app/com.valvesoftware.Steam/data/Steam"]:
        libs.add(steam / "steamapps")
        try:
            content = (steam / "steamapps/libraryfolders.vdf").read_text()
            libs.update(Path(p.replace("\\\\", "\\")) / "steamapps"
                        for p in re.findall(r'"path"\s+"([^"]+)"', content))
        except OSError:
            pass
    for lib in libs:
        folder = lib / "common/Lossless Scaling"
        try:
            manifest = (lib / "appmanifest_993090.acf").read_text()
            match = re.search(r'"installdir"\s+"([^"]+)"', manifest)
            if match:
                folder = lib / "common" / match[1]
        except OSError:
            pass
        candidates.extend([folder / "lsfg-vk.dll", folder / "Lossless.dll"])
    if manual:
        candidates = [Path(manual).expanduser()]
    dll = ""
    for path in candidates:
        try:
            if path.name.lower() == ("lsfg-vk.dll" if layer_version == 2 else "lossless.dll") and path.is_file() and path.stat().st_size > 0:
                dll = str(path)
                break
        except OSError:
            pass
    if manual and not dll:
        error = "No compatible Lossless Scaling DLL found at that path."
    return dict(tools=tools, version=layer_version, profiles=list(dict.fromkeys(profiles)), dll=dll, error=error)

if __name__ == "__main__":
    print(json.dumps(scan(sys.argv[1] if len(sys.argv) > 1 else "")))
