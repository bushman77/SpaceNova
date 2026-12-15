#!/usr/bin/env python3
"""Explicit loopback-only equipment placement preview, with temporary staging."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import tempfile
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = Path(__file__).resolve().parents[1]


def checked_copy(source, target, expected, size, cap):
    if not isinstance(size, int) or not 0 < size <= cap:
        raise ValueError("Invalid asset byte count")
    if not isinstance(expected, str) or not re.fullmatch(r"[0-9a-f]{64}", expected):
        raise ValueError("Invalid asset SHA-256")
    if source.is_symlink() or not source.is_file() or source.stat().st_size != size:
        raise ValueError(f"Missing or invalid asset: {source}")
    data = source.read_bytes()
    if len(data) != size or hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"Asset integrity mismatch: {source}")
    target.write_bytes(data)


def stage(target, key, revision):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,63}", key) or not re.fullmatch(r"[0-9]{4}", revision) or revision == "0000":
        raise ValueError("Invalid equipment candidate address")
    assets = ROOT / "assets"
    candidate = assets / "equipment" / key / "revisions" / revision
    manifests = list(candidate.glob("*.asset.json"))
    if len(manifests) != 1:
        raise ValueError("Expected exactly one equipment manifest")
    m = json.loads(manifests[0].read_text())
    asset_id = m.get("asset_id", "")
    if (m.get("schema") != "ai3d.asset_export.v1" or m.get("asset_kind") != "industrial_equipment"
            or not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,63}", asset_id)
            or m.get("model_file") != asset_id + ".glb" or manifests[0].name != asset_id + ".asset.json"
            or m.get("format") != "glb" or m.get("coordinate_convention") != "metres; Y up; ground origin; front +Z"
            or m.get("world_placement_validated") is not False):
        raise ValueError("Invalid equipment manifest")
    checked_copy(candidate / m["model_file"], target / "equipment.glb", m["glb_sha256"], m["glb_bytes"], 16*1024*1024)
    zone = assets / "systems/sol/earth/zones/continental_gateway/revisions/0001"
    world = json.loads((zone / "manifest.json").read_text())["archive"]
    checked_copy(zone / "continental_gateway.eqg", target / "terrain.eqg", world["sha256"], world["bytes"], 256*1024*1024)
    web = ROOT / "apps/spacenova_web/assets"
    three = web / "node_modules/three"
    if not (three / "build/three.module.js").is_file():
        raise ValueError("Three.js is missing; run npm ci --prefix apps/spacenova_web/assets")
    # Copy only required runtime directories into an isolated temporary HTTP root.
    for folder in ("build", "examples/jsm"):
        shutil.copytree(three / folder, target / "three" / folder)
    (target / "game").mkdir()
    for name in ("eqg_archive.mjs", "eqg_scene.mjs", "compiled_local_collision.mjs", "equipment_placement_preview.mjs"):
        shutil.copyfile(web / "js/game" / name, target / "game" / name)
    for source, name in (("equipment-preview.html", "index.html"), ("equipment-preview.mjs", "preview.mjs")):
        shutil.copyfile(ROOT / "clients/tauri/preview" / source, target / name)
    (target / "manifest.json").write_text(json.dumps({"equipment": m, "world": world}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("key")
    parser.add_argument("revision")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="spacenova-equipment-") as directory:
        stage(Path(directory), args.key, args.revision)
        handler = partial(SimpleHTTPRequestHandler, directory=directory)
        with ThreadingHTTPServer(("127.0.0.1", args.port), handler) as server:
            print(f"Local equipment preview: http://127.0.0.1:{server.server_port}/", flush=True)
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                pass


if __name__ == "__main__":
    main()
