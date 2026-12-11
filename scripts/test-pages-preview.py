#!/usr/bin/env python3
"""Regression tests for the static GitHub Pages product overview."""
from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"


def main() -> None:
    env = os.environ.copy()
    env["FARELINE_DISABLE_LIVE_REFRESH"] = "1"
    subprocess.run(
        [sys.executable, str(ROOT / "scripts" / "build-pages-preview.py")],
        cwd=ROOT,
        env=env,
        check=True,
    )

    required_files = {"index.html", "styles.css", "app.js", "favicon.svg", "live-data.json"}
    generated = {path.name for path in SITE.iterdir() if path.is_file()}
    assert generated == required_files, f"Unexpected Pages output: {generated}"
    assert not (SITE / "docs").exists(), "Internal documents must not be published"

    html = (SITE / "index.html").read_text(encoding="utf-8")
    js = (SITE / "app.js").read_text(encoding="utf-8")
    css = (SITE / "styles.css").read_text(encoding="utf-8")
    data = json.loads((SITE / "live-data.json").read_text(encoding="utf-8"))

    for unwanted in (
        "The database could not be reached",
        "Unable to load",
        "GitHub Pages is a visual preview",
        "Try again",
        "Fareline_CSE311L_Team06_Viva_Guide",
        "VIVA-DEMO-GUIDE",
        "Approved ERD",
        "Team 06",
    ):
        assert unwanted.lower() not in html.lower(), f"Unwanted public text: {unwanted}"

    assert "https://fareline-production.up.railway.app/" in html
    assert "auth=login" in html and "auth=register" in html
    assert "How Fareline works" in html
    assert "Current route examples" in html
    assert "Fareline" in html and "Dhaka" in html
    assert "fetch(" not in js, "The static page must not call the live app API at runtime"
    assert "database could not be reached" not in js.lower()
    assert "prefers-reduced-motion" in css

    assert data["route_count"] > 0
    assert data["stop_count"] > 0
    assert len(data["fare_examples"]) >= 3
    assert "generated_at" in data

    for fare in data["fare_examples"]:
        assert fare["route_name"] and fare["boarding_stop"] and fare["destination_stop"]
        assert float(fare["approved_fare"]) > 0

    print("PASS: static Pages overview, current catalogue snapshot, production links, and privacy checks.")


if __name__ == "__main__":
    main()
