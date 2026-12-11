#!/usr/bin/env python3
"""Build the static GitHub Pages shell; catalogue records load from the live API."""
from __future__ import annotations

from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "pages-preview"
SITE = ROOT / "_site"
ASSETS = ("index.html", "styles.css", "app.js")


def main() -> None:
    if SITE.exists():
        shutil.rmtree(SITE)
    SITE.mkdir(parents=True)

    for name in ASSETS:
        source = SOURCE / name
        if not source.is_file():
            raise SystemExit(f"Required Pages asset is missing: {source}")

    shutil.copy2(SOURCE / "index.html", SITE / "index.html")
    shutil.copy2(SOURCE / "styles.css", SITE / "styles.css")
    shutil.copy2(SOURCE / "app.js", SITE / "app.js")

    if not (ROOT / "public" / "favicon.svg").is_file():
        raise SystemExit("The Fareline favicon is missing.")
    shutil.copy2(ROOT / "public" / "favicon.svg", SITE / "favicon.svg")

    html = (SITE / "index.html").read_text(encoding="utf-8")
    app = (SITE / "app.js").read_text(encoding="utf-8")
    if "__" in html:
        raise SystemExit("An unresolved template marker remains in the Pages HTML.")
    if "fetch(" not in app or "api.php?path=" not in app:
        raise SystemExit("The Pages overview must fetch catalogue records at runtime.")
    if (SITE / "live-data.json").exists():
        raise SystemExit("A checked-in catalogue snapshot must not be published.")

    expected = {"index.html", "styles.css", "app.js", "favicon.svg"}
    generated = {path.name for path in SITE.iterdir() if path.is_file()}
    if generated != expected or any(path.is_dir() for path in SITE.iterdir()):
        raise SystemExit(f"Unexpected Pages output: {sorted(generated)}")

    print(
        "GitHub Pages shell built. Route, stop, and fare values are fetched "
        "from the production API at page load and refreshed while the page is open."
    )


if __name__ == "__main__":
    main()
