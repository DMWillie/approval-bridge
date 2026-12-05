#!/usr/bin/env python3
"""Build a source-only, allowlisted archive; never include runtime or credentials."""
import hashlib
import json
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parents[1]
TOP_FILES = {"README.md", "LICENSE", "NOTICE", "SECURITY.md", "CONTRIBUTING.md", "Makefile", ".gitignore", "pyproject.toml"}
TREES = {"Sources": {".swift"}, "Tests": {".swift", ".py"}, "Resources": {".plist"},
         "cli": {".py"}, "tools": {".py"}, "docs": {".md"}, "skills": {".md"}, ".github": {".yml"}}
VERSION = "0.3.0"


def validate_source(path):
    text = path.read_text(encoding="utf-8")
    if str(Path.home()) in text:
        raise ValueError("Current home path embedded in source")
    if re.search(r"-----BEGIN [A-Z ]*" + "PRIVATE KEY-----", text):
        raise ValueError("Private key material found")
    if re.search(r"[A-Za-z0-9.-]+\." + "woa" + r"\.com", text):
        raise ValueError("Internal service hostname found")


def source_files(root=ROOT):
    result = []
    for name in sorted(TOP_FILES):
        path = root / name
        if not path.is_file() or path.is_symlink():
            raise ValueError("Missing or linked release file: " + name)
        result.append(path)
    for name, extensions in TREES.items():
        base = root / name
        if not base.is_dir():
            if name == ".github":
                continue
            raise ValueError("Missing source tree: " + name)
        if base.is_symlink():
            raise ValueError("Linked source tree: " + name)
        for path in sorted(base.rglob("*")):
            if path.is_symlink():
                raise ValueError("Symlink in source tree")
            if any(part in {"__pycache__", ".DS_Store"} for part in path.parts):
                continue
            if not path.is_file():
                continue
            if path.suffix not in extensions:
                raise ValueError("Unexpected file in source tree: " + str(path.relative_to(root)))
            result.append(path)
    for path in result:
        validate_source(path)
    return sorted(result, key=lambda path: str(path.relative_to(root)))


def main():
    paths = source_files()
    destination = ROOT / "dist"
    destination.mkdir(exist_ok=True)
    archive = destination / f"approval-bridge-{VERSION}-source.zip"
    manifest = {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
        for path in paths:
            entry = zipfile.ZipInfo("approval-bridge/" + str(path.relative_to(ROOT)), date_time=(2026, 1, 1, 0, 0, 0))
            entry.external_attr = 0o100644 << 16
            entry.compress_type = zipfile.ZIP_DEFLATED
            output.writestr(entry, path.read_bytes())
    with zipfile.ZipFile(archive) as check:
        if check.testzip() is not None or len(check.namelist()) != len(paths):
            raise ValueError("Archive verification failed")
    info = {"version": VERSION, "source_files": len(paths), "archive": archive.name,
            "archive_sha256": hashlib.sha256(archive.read_bytes()).hexdigest(), "files": manifest}
    (destination / "source-manifest.json").write_text(json.dumps(info, indent=2) + "\n")
    print(json.dumps({key: value for key, value in info.items() if key != "files"}, indent=2))


if __name__ == "__main__":
    main()
