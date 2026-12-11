#!/usr/bin/env python3
"""Build a polished, read-only GitHub Pages overview from live Fareline data."""
from __future__ import annotations

from datetime import date, datetime
from html import escape
import json
import os
from pathlib import Path
import re
import shutil
from urllib.error import URLError
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "pages-preview"
SITE = ROOT / "_site"
SNAPSHOT = SOURCE / "live-data.json"
API_BASE = os.environ.get(
    "FARELINE_PUBLIC_URL",
    "https://fareline-production.up.railway.app/",
).rstrip("/") + "/api.php?path="


def fetch_items(resource: str) -> list[dict]:
    request = Request(
        API_BASE + resource,
        headers={"User-Agent": "Fareline-Pages-Snapshot/1.0", "Accept": "application/json"},
    )
    with urlopen(request, timeout=15) as response:
        if response.status != 200:
            raise RuntimeError(f"{resource} endpoint returned HTTP {response.status}")
        payload = json.loads(response.read().decode("utf-8"))
    items = payload.get("items") if isinstance(payload, dict) else None
    if not isinstance(items, list) or not items:
        raise RuntimeError(f"{resource} endpoint returned no catalogue records")
    return items


def safe_sample_text(value: object) -> str:
    text = str(value or "").strip()
    if not text or "?" in text or not text.isascii():
        return ""
    if any(ord(char) < 32 for char in text):
        return ""
    return text


def refresh_snapshot() -> None:
    if os.environ.get("FARELINE_DISABLE_LIVE_REFRESH") == "1":
        print("Using the checked-in production catalogue snapshot (refresh disabled for test).")
        return

    try:
        routes = fetch_items("routes")
        stops = fetch_items("stops")
        fares = fetch_items("fares")

        examples: list[dict[str, str]] = []
        seen_routes: set[str] = set()
        for item in fares:
            name = safe_sample_text(item.get("route_name"))
            boarding = safe_sample_text(item.get("boarding_stop"))
            destination = safe_sample_text(item.get("destination_stop"))
            amount = str(item.get("approved_fare") or "").strip()
            effective = str(item.get("effective_from") or "").strip()
            if not name or not boarding or not destination or name in seen_routes:
                continue
            if not re.fullmatch(r"\d+(?:\.\d{1,2})?", amount):
                continue
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", effective):
                continue
            examples.append({
                "route_name": name,
                "boarding_stop": boarding,
                "destination_stop": destination,
                "approved_fare": amount,
                "effective_from": effective,
            })
            seen_routes.add(name)
            if len(examples) == 3:
                break

        if len(examples) < 3:
            raise RuntimeError("The live API did not provide three clean fare examples")

        snapshot = {
            "generated_at": date.today().isoformat(),
            "route_count": len(routes),
            "stop_count": len(stops),
            "fare_examples": examples,
        }
        SNAPSHOT.write_text(
            json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
            newline="\n",
        )
        print(
            "Refreshed production catalogue: "
            f"{snapshot['route_count']} routes, {snapshot['stop_count']} stops, "
            f"{len(examples)} fare examples."
        )
    except (OSError, URLError, RuntimeError, ValueError, KeyError) as error:
        if not SNAPSHOT.is_file():
            raise SystemExit(f"Could not refresh the live catalogue and no fallback exists: {error}")
        print(f"WARNING: live catalogue refresh failed; using last checked-in snapshot: {error}")


def display_date(value: str) -> str:
    try:
        return date.fromisoformat(value).strftime("%d %b %Y")
    except ValueError:
        return value


def fare_card(item: dict[str, str]) -> str:
    route = escape(item["route_name"])
    boarding = escape(item["boarding_stop"])
    destination = escape(item["destination_stop"])
    amount = escape(f'{float(item["approved_fare"]):.2f}')
    effective = escape(display_date(item["effective_from"]))
    return f"""<article class="fare-card">
  <span class="fare-card-label">Full-route reference fare</span>
  <h3>{route}</h3>
  <div class="fare-stops">{boarding} <span aria-hidden="true">→</span> {destination}</div>
  <div class="fare-card-bottom">
    <div class="fare-price"><small>BDT</small> Tk {amount}</div>
    <div class="fare-effective">Effective from<br><b>{effective}</b></div>
  </div>
</article>"""


def main() -> None:
    refresh_snapshot()
    snapshot = json.loads(SNAPSHOT.read_text(encoding="utf-8"))
    examples = snapshot.get("fare_examples", [])
    if (
        not isinstance(snapshot.get("route_count"), int)
        or not isinstance(snapshot.get("stop_count"), int)
        or snapshot["route_count"] < 1
        or snapshot["stop_count"] < 1
        or not isinstance(examples, list)
        or len(examples) < 3
    ):
        raise SystemExit("The production catalogue snapshot is incomplete or invalid")

    if SITE.exists():
        shutil.rmtree(SITE)
    SITE.mkdir(parents=True)

    html = (SOURCE / "index.html").read_text(encoding="utf-8")
    hero_fare = f'{float(examples[0]["approved_fare"]):.2f}'
    replacements = {
        "__ROUTE_COUNT__": f'{snapshot["route_count"]:,}',
        "__STOP_COUNT__": f'{snapshot["stop_count"]:,}',
        "__SNAPSHOT_DATE__": escape(display_date(snapshot["generated_at"])),
        "__HERO_FARE__": escape(hero_fare),
        "__FARE_CARDS__": "\n".join(fare_card(item) for item in examples[:3]),
    }
    for marker, value in replacements.items():
        if marker not in html:
            raise SystemExit(f"Missing Pages template marker: {marker}")
        html = html.replace(marker, value)

    if re.search(r"__[A-Z_]+__", html):
        raise SystemExit("An unrendered Pages template marker remains")
    forbidden = (
        "The database could not be reached",
        "Unable to load",
        "GitHub Pages is a visual preview",
        "Try again",
        "Fareline_CSE311L_Team06_Viva_Guide",
        "VIVA-DEMO-GUIDE",
        "Approved ERD",
        "Team 06",
    )
    for phrase in forbidden:
        if phrase.casefold() in html.casefold():
            raise SystemExit(f"Forbidden or stale preview copy remains: {phrase}")

    (SITE / "index.html").write_text(html, encoding="utf-8", newline="\n")
    shutil.copy2(SOURCE / "styles.css", SITE / "styles.css")
    shutil.copy2(SOURCE / "app.js", SITE / "app.js")
    shutil.copy2(ROOT / "public" / "favicon.svg", SITE / "favicon.svg")
    shutil.copy2(SNAPSHOT, SITE / "live-data.json")

    expected = {"index.html", "styles.css", "app.js", "favicon.svg", "live-data.json"}
    generated = {path.name for path in SITE.iterdir() if path.is_file()}
    if generated != expected or any(path.is_dir() for path in SITE.iterdir()):
        raise SystemExit(f"Unexpected Pages output: {sorted(generated)}")
    print(
        "GitHub Pages overview built: "
        f"{snapshot['route_count']} routes, {snapshot['stop_count']} stops; "
        "no runtime database request and no private documents."
    )


if __name__ == "__main__":
    main()
