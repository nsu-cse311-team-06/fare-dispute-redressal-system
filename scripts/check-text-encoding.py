#!/usr/bin/env python3
"""Reject invalid UTF-8, BOMs, and common mojibake in repository text files."""
from pathlib import Path
import subprocess
ROOT = Path(__file__).resolve().parents[1]
EXTENSIONS = {".md", ".sql", ".php", ".html", ".js", ".css", ".json", ".yml", ".yaml", ".ps1", ".sh", ".py", ".ini", ".txt"}
MARKERS = (chr(0xfffd), chr(0x00e2) + chr(0x20ac), chr(0x00c3) + chr(0x0192), chr(0x00c3) + chr(0x201a), chr(0x00f0) + chr(0x0178), chr(0x00ef) + chr(0x00bb) + chr(0x00bf))
tracked = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, text=True, encoding="utf-8")
failures = []
for name in tracked.splitlines():
    path = ROOT / name
    if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
        continue
    raw = path.read_bytes()
    if raw.startswith(bytes((239, 187, 191))):
        failures.append(f"{name}: UTF-8 BOM found")
    try:
        content = raw.decode("utf-8")
    except UnicodeDecodeError as exc:
        failures.append(f"{name}: invalid UTF-8 ({exc})")
        continue
    for marker in MARKERS:
        if marker in content:
            failures.append(f"{name}: suspicious mojibake marker {marker.encode('unicode_escape').decode('ascii')}")
if failures:
    print("Text encoding check failed:")
    print(chr(10).join("- " + item for item in failures))
    raise SystemExit(1)
print("Text encoding check passed: UTF-8, no BOM, no detected mojibake.")
