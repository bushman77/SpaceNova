#!/usr/bin/env python3
"""Stage only the commissioned Earth candidate for a controlled deployment."""
import hashlib
import json
import shutil
import stat
import sys
from pathlib import Path

REL = Path("systems/sol/earth/zones/continental_gateway/revisions/0001")
FILES = {"archive": ("continental_gateway.eqg", 256 * 1024 * 1024),
         "collision": ("collision.bin", 128 * 1024 * 1024)}

# Tree collision and habitat files are not in the zone manifest but are
# required by CompiledZone.load/7. Validate them independently.
TREE_PROFILE = ("collision-trees-v1.json", 32 * 1024)
TREE_COLLISION = ("collision-trees-v1.bin", 256 * 1024 * 1024)
HABITATS = ("resource-habitats-v1.json", 64 * 1024 * 1024)

def regular(path, maximum):
    st = path.lstat()
    if not stat.S_ISREG(st.st_mode) or not 0 < st.st_size <= maximum:
        raise ValueError(f"Not a bounded regular file: {path}")
    return st.st_size

def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()

def validate(root):
    directory = root / REL
    manifest_path = directory / "manifest.json"
    regular(manifest_path, 32 * 1024)
    m = json.loads(manifest_path.read_text(encoding="utf-8"))
    expected = dict(schema="spacenova.zone_candidate.v1", status="candidate",
                    system="sol", body="earth", zone="continental_gateway",
                    revision="0001", region_id="sol:surface:earth:arrival_site",
                    coordinates="east_up_south_metres")
    if any(m.get(key) != value for key, value in expected.items()):
        raise ValueError("Unexpected Earth candidate identity")
    for key, (name, maximum) in FILES.items():
        path = directory / name
        desc = m[key]
        if (desc["file"] != name or desc["bytes"] != regular(path, maximum)
                or desc["sha256"] != digest(path)):
            raise ValueError(f"Manifest integrity mismatch: {name}")
    if m["collision"].get("format") != "SNC1":
        raise ValueError("Unsupported collision format")
    with (directory / "collision.bin").open("rb") as file:
        header = file.read(60)
    if header[:4] != b"SNC1" or header[28:60].hex() != m["archive"]["sha256"]:
        raise ValueError("Collision index is not bound to this archive")

# Tree collision profile (schema validated by CompiledZone.tree_profile/3)
    tp_name, tp_max = TREE_PROFILE
    tp_path = directory / tp_name
    tp = json.loads(tp_path.read_text(encoding="utf-8"))
    if tp.get("schema") != "spacenova.collision_profile.v1":
        raise ValueError("Tree profile schema mismatch")
    if tp.get("collision", {}).get("format") != "SNC1":
        raise ValueError("Tree collision format mismatch")
    count = tp.get("tree_count")
    if not isinstance(count, int) or not 1 <= count <= 10000:
        raise ValueError("Tree count out of range: " + str(count))
    # Tree collision binary
    tc_name, tc_max = TREE_COLLISION
    regular(directory / tc_name, tc_max)
    # Resource habitats (required for Gateway deployment, not optional here)
    h_name, h_max = HABITATS
    regular(directory / h_name, h_max)

    return m["archive"]["sha256"]

def stage(source, destination):
    expected = validate(source)
    directory = destination / REL
    directory.mkdir(parents=True, exist_ok=False)
    for name in ("manifest.json", "continental_gateway.eqg", "collision.bin",
                 "collision-trees-v1.bin", "collision-trees-v1.json",
                 "resource-habitats-v1.json"):
        shutil.copyfile(source / REL / name, directory / name)
    actual = validate(destination)
    if actual != expected:
        raise ValueError("Source changed during staging")
    return actual

if __name__ == "__main__":
    try:
        if len(sys.argv) not in (2, 3):
            raise ValueError("Usage: stage-compiled-world.py ASSET_ROOT [STAGING_ROOT]")
        root = Path(sys.argv[1])
        print(stage(root, Path(sys.argv[2])) if len(sys.argv) == 3 else validate(root))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        sys.exit(f"World asset preflight failed: {exc}")
