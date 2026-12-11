#!/usr/bin/env python3
"""Regression tests for the runtime database-backed GitHub Pages overview."""
from __future__ import annotations

from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"


def main() -> None:
    subprocess.run(
        [sys.executable, str(ROOT / "scripts" / "build-pages-preview.py")],
        cwd=ROOT,
        check=True,
    )

    expected_files = {"index.html", "styles.css", "app.js", "favicon.svg"}
    generated = {path.name for path in SITE.iterdir() if path.is_file()}
    assert generated == expected_files, f"Unexpected Pages output: {generated}"
    assert not (SITE / "docs").exists(), "Internal documents must not be published"
    assert not (SITE / "live-data.json").exists(), "A static database snapshot must not be published"

    html = (SITE / "index.html").read_text(encoding="utf-8")
    js = (SITE / "app.js").read_text(encoding="utf-8")
    css = (SITE / "styles.css").read_text(encoding="utf-8")
    api = (ROOT / "public" / "api.php").read_text(encoding="utf-8")

    for unwanted in (
        "The database could not be reached",
        "Unable to load",
        "GitHub Pages is a visual preview",
        "Approved ERD",
        "Team 06",
        "__ROUTE_COUNT__",
        "__STOP_COUNT__",
        "__HERO_FARE__",
        "__FARE_CARDS__",
        "__SNAPSHOT_DATE__",
        "Achim Paribahan",
        "63.18",
    ):
        assert unwanted.lower() not in html.lower(), f"Static or stale Pages content remains: {unwanted}"

    assert "https://fareline-production.up.railway.app/" in html
    assert "auth=login" in html and "auth=register" in html
    assert "How Fareline works" in html
    assert "Current route examples" in html
    assert 'id="project-design"' in html, "The Pages overview must describe the relational model"
    assert 'id="project-docs"' in html, "The Pages overview must link to project documentation"
    assert "PROJECT-TECHNICAL-DOCUMENTATION.md" in html
    assert "PROJECT-IMPLEMENTATION-GUIDE.md" in html
    assert "view-only to administrators" in html, "Admin complaint permissions must be described accurately"
    assert "COMPLAINT_REVIEW" in html, "The review-history model must be described"
    assert "fetch(" in js, "The Pages overview must query the API at runtime"
    assert "https://fareline-production.up.railway.app/api.php?path=" in js
    for resource in ('fetchItems("routes")', 'fetchItems("stops")', 'fetchItems("fares")'):
        assert resource in js, f"Runtime query is missing: {resource}"
    assert "cache: \"no-store\"" in js
    assert "setInterval(refreshCatalogue, 30000)" in js
    assert "textContent" in js, "Database strings must be inserted as text, not executable markup"
    assert "innerHTML" not in js, "Do not inject database values as HTML"
    assert "prefers-reduced-motion" in css
    assert "Access-Control-Allow-Origin" in api
    assert "https://nsu-cse311-team-06.github.io" in api

    print("PASS: GitHub Pages fetches live route, stop, and fare rows at runtime; no checked-in records or snapshot fallback.")


if __name__ == "__main__":
    main()
