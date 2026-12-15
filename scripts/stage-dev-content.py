#!/usr/bin/env python3
"""Explicit local content release fixture; not public publishing or Git LFS."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "tmp" / "dev-content"
ASSETS = [
    ("world", ROOT / "assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg",
     "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae", 256 * 1024 * 1024),
    ("equipment", ROOT / "assets/equipment/territorial-claim/revisions/0001/equipment-bea685fa.glb",
     "0dff4a25701e56256de5189836bb931dc3d47546b543294a36e351b9822d5aec", 16 * 1024 * 1024),
]

def stage():
    entries = []
    for kind, source, sha, cap in ASSETS:
        if source.is_symlink() or not source.is_file() or not 0 < source.stat().st_size <= cap:
            raise SystemExit(f"Invalid local candidate: {source}")
        target = DEST / kind / sha
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as tmp:
            temp = Path(tmp.name)
            try:
                with source.open("rb") as f:
                    shutil.copyfileobj(f, tmp)
                tmp.flush()
                size = temp.stat().st_size
                with temp.open("rb") as f:
                    actual = hashlib.file_digest(f, "sha256").hexdigest()
                if actual != sha or not 0 < size <= cap:
                    raise SystemExit(f"Checksum mismatch: {source}")
                os.replace(temp, target)
            finally:
                temp.unlink(missing_ok=True)
        entries.append({"kind": kind, "sha256": sha, "bytes": size})
        print(f"Verified {kind}: {size:,} bytes")
    with tempfile.NamedTemporaryFile(dir=DEST, mode="w", delete=False) as tmp:
        json.dump({"schema": "spacenova.content.v1", "assets": entries}, tmp)
        temp = Path(tmp.name)
    os.replace(temp, DEST / "manifest.json")
    print(f"Local content release: {DEST}")

if __name__ == "__main__":
    stage()
