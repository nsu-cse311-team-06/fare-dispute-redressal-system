#!/usr/bin/env python3
"""Build the static GitHub Pages UI preview only."""
from pathlib import Path
import os
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"

# Clean the output before every build so obsolete assets cannot be republished.
if SITE.exists():
    shutil.rmtree(SITE)
SITE.mkdir(parents=True)

for name in ("index.html", "app.js", "styles.css", "favicon.svg"):
    shutil.copy2(ROOT / "public" / name, SITE / name)

index = SITE / "index.html"
html = index.read_text(encoding="utf-8")
version = os.environ.get("GITHUB_SHA") or "local-preview"
html, css_count = re.subn(
    r'href="styles\.css\?v=[^"]+"',
    f'href="styles.css?v={version}"',
    html,
    count=1,
)
html, js_count = re.subn(
    r'src="app\.js\?v=[^"]+"',
    f'src="app.js?v={version}"',
    html,
    count=1,
)

if css_count != 1 or js_count != 1:
    raise SystemExit(f"Expected one CSS and JS cache URL; CSS={css_count}, JS={js_count}")
if 'id="accountButton"' not in html or 'id="createAccountButton"' not in html:
    raise SystemExit("Pages preview is missing the paired account controls")

index.write_text(html, encoding="utf-8", newline="\n")
expected = {"index.html", "app.js", "styles.css", "favicon.svg"}
generated = {p.relative_to(SITE).as_posix() for p in SITE.rglob("*") if p.is_file()}
if generated != expected:
    raise SystemExit(f"Unexpected Pages files: {sorted(generated)}")

print("GitHub Pages static UI preview built with only the four public UI assets.")
