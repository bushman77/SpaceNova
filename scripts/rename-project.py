#!/usr/bin/env python3
"""Prepare the SpaceNova namespace migration in an isolated Git worktree.

Dry run is the default. Apply modifies only the selected rename-branch worktree.
No remote, database, installed client or VPS changes. Review the staged diff.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BRANCH = "bushman77/spacenova-rename"
SELF = "scripts/rename-project.py"
NOTES = "docs/RENAME_MIGRATION.md"
OLD = re.compile(r"sun(?:[-_ ]?)racer", re.I)
# These values are wire/storage compatibility contracts, not product branding.
# Preserve the old browser cookie and obsolete origin migration until reviewed.
COOKIE = "_sunracer_web_key"
LEGACY_ORIGIN = "sunracer.ddns.net"
ORIGIN_COMPAT = {
    "clients/tauri/ui/server_url.mjs",
    "clients/tauri/tests/server_url.test.mjs",
}
# Generated payloads are opaque; their embedded bytes must never be renamed.
BINARY_EXT = {".ico", ".png", ".webp", ".glb", ".b64", ".jpg", ".jpeg", ".zip", ".eqg"}
REVIEW = re.compile(
    r"localStorage|sessionStorage|storageKey|storage_key|signing_salt|"
    r"Phoenix.Token|cookie|credential|schema|protocol|keyring|"
    r"DATABASE_URL|database:|pg_database|pg_roles|secret|"
    r"installer|uninstall|updater|identity|identifier|migration",
    re.I,
)
OLD_ENV = re.compile(r'System\.get_env\("(SPACENOVA_[A-Z0-9_]+)"\)')


def git(*args, data=None):
    return subprocess.run(
        ["git", "-C", str(ROOT), *args], input=data,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout


def replacement(match):
    old = match.group()
    if old.isupper():
        return "SPACE_NOVA" if "_" in old else "SPACE-NOVA" if "-" in old else "SPACENOVA"
    if old.islower():
        return "space_nova" if "_" in old else "space-nova" if "-" in old else "spacenova"
    return "SpaceNova"


def renamed(value):
    return OLD.sub(replacement, value)


def transform(path, text):
    original_env_keys = set(re.findall(r"SUNRACER_[A-Z0-9_]+", text))
    # Retain exact legacy origin only in migration implementation/tests.
    # Elsewhere replace obsolete DNS name with the real deployed domain.
    old_origin = "__SPACENOVA_LEGACY_ORIGIN_PLACEHOLDER__"
    old_cookie = "__SPACENOVA_LEGACY_COOKIE_PLACEHOLDER__"
    assert old_origin not in text and old_cookie not in text
    if path in ORIGIN_COMPAT:
        text = text.replace(LEGACY_ORIGIN, old_origin)
    else:
        text = text.replace(LEGACY_ORIGIN, "spacenova.info")
    text = text.replace(COOKIE, old_cookie)
    text = renamed(text)
    text = text.replace(old_origin, LEGACY_ORIGIN).replace(old_cookie, COOKIE)
    # Existing private production env files remain valid during cutover.
    # Prefer the new names and fall back only when they are absent.
    if path in {"config/runtime.exs", "config/dev.exs"}:
        def env_alias(match):
            key = match.group(1)
            legacy = key.replace("SPACENOVA_", "SUNRACER_", 1)
            # Do not introduce legacy aliases for unrelated new variables
            # such as SPACENOVA_EQG_ASSETS.
            if legacy not in original_env_keys:
                return match.group(0)
            return f'(System.get_env("{key}") || System.get_env("{legacy}"))'
        # Capture the former variables from the original source before rename.
        text = OLD_ENV.sub(env_alias, text)
    return text


def is_opaque(path):
    p = Path(path)
    return p.suffix.lower() in BINARY_EXT or p.name.endswith("_data.mjs")


def tracked():
    records = git("ls-files", "--stage", "-z").split(b"\0")
    paths = []
    for row in records:
        if not row:
            continue
        meta, path = row.split(b"\t", 1)
        mode, _, stage = meta.decode("ascii").split()
        if stage != "0" or mode not in {"100644", "100755"}:
            raise ValueError("Unmerged, symlink or unsupported tracked entry: " + os.fsdecode(path))
        paths.append(os.fsdecode(path))
    return sorted(paths)


def plan(paths):
    changes, moves, opaque, review, residual = {}, {}, [], [], []
    targets = {}
    for path in paths:
        if path in {SELF, NOTES}:
            continue
        dest = renamed(path)
        folded = dest.casefold()
        if folded in targets:
            raise ValueError(f"Case-insensitive destination collision: {path} and {targets[folded]}")
        targets[folded] = path
        if dest != path:
            moves[path] = dest
            if (ROOT / dest).exists() or (ROOT / dest).is_symlink():
                raise ValueError(f"Destination already exists: {dest}")
        file = ROOT / path
        if file.is_symlink() or not file.is_file():
            raise ValueError(f"Tracked file is not a regular file: {path}")
        if is_opaque(path):
            opaque.append(path)
            continue
        raw = file.read_bytes()
        try:
            original = raw.decode("utf-8")
        except UnicodeDecodeError:
            opaque.append(path)
            continue
        if "\0" in original:
            opaque.append(path)
            continue
        if not OLD.search(original):
            continue
        updated = transform(path, original)
        if updated != original:
            changes[path] = updated.encode("utf-8")
        for n, line in enumerate(original.splitlines(), 1):
            if OLD.search(line) and REVIEW.search(line):
                review.append(f"{path}:{n}: {line.strip()[:200]}")
        for n, line in enumerate(updated.splitlines(), 1):
            if OLD.search(line):
                residual.append(f"{dest}:{n}: {line.strip()[:200]}")
    return changes, moves, opaque, review, residual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Stage the mechanical rename on the dedicated branch.")
    args = parser.parse_args()
    branch = git("branch", "--show-current").decode().strip()
    if branch != BRANCH:
        raise ValueError(f"Use a separate worktree on {BRANCH}; current branch is {branch!r}.")
    if git("status", "--porcelain", "--untracked-files=all"):
        raise ValueError("Worktree must be clean. Preserve all existing work before starting.")
    paths = tracked()
    changes, moves, opaque, review, residual = plan(paths)
    print(f"Tracked files: {len(paths)}")
    print(f"Paths to rename: {len(moves)}")
    print(f"Text files to update: {len(changes)}")
    print(f"Opaque binary/generated payloads left byte-identical: {len(opaque)}")
    for path in opaque:
        if path.endswith("_data.mjs") and OLD.search((ROOT / path).read_text(encoding="utf-8", errors="replace")):
            print("  Generated text requires separate inspection: " + path)
    print("\nCompatibility-sensitive references for review:")
    for item in review:
        print("  " + item)
    print("\nRemaining old-name references in transformed text (excludes the migration tool/notes):")
    for item in residual:
        print("  " + item)
    if not args.apply:
        print("\nDry run only; nothing changed. Read docs/RENAME_MIGRATION.md before --apply.")
        return
    if not changes and not moves:
        print("No mechanical changes needed.")
        return
    # All paths and text were validated before the first write. This worktree
    # is disposable; no reset, forced checkout or deletion of unrelated files.
    for old, new in moves.items():
        target = ROOT / new
        target.parent.mkdir(parents=True, exist_ok=True)
        git("mv", "--", old, new)
    for old, data in changes.items():
        (ROOT / moves.get(old, old)).write_bytes(data)
    git("add", "-u")
    print("\nMechanical rename staged. No commit, push, release or deployment was performed.")
    print("Review git diff --cached --stat, git diff --cached and compatibility-sensitive references.")
    print("Run the full client/server/build tests before merging this branch.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Rename stopped: {exc}. Review this isolated worktree; do not force-reset other checkouts.")
