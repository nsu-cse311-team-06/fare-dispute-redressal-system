#!/usr/bin/env python3
"""Build the static GitHub Pages preview and label the Railway production app."""
from pathlib import Path
import os
import shutil
ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"
SITE.mkdir(exist_ok=True)
for name in ("index.html", "app.js", "styles.css"):
    shutil.copy2(ROOT / "public" / name, SITE / name)
index = SITE / "index.html"
html = index.read_text(encoding="utf-8")
version = os.environ.get("GITHUB_SHA") or "local-preview"
html = html.replace('href="styles.css?v=ebddf1f"', f'href="styles.css?v={version}"', 1)
html = html.replace('src="app.js?v=ebddf1f"', f'src="app.js?v={version}"', 1)
account_marker = '      <div class="account-area" id="accountArea">'
connection_marker = '    <div class="connection-banner" id="connectionBanner" role="status" hidden></div>'
button = '        <a class="button button-dark pages-live-cta" href="https://fareline-production.up.railway.app/" target="_blank" rel="noopener noreferrer">Open live Fareline</a>'
notice = chr(10).join([
    '    <aside class="pages-deployment-note" aria-label="Live deployment information">',
    '      <div><strong>Live production is on Railway.</strong> Fareline is running with PHP 8.3, Apache, and MySQL 8. The live catalogue currently serves 150 Dhaka routes, 358 stops, and 2,672 ordered route-stop links. Passengers can register, sign in, look up stored fares for journeys between downstream stops, submit and edit disputes with photo evidence, and track cases. Administrators can review complaints, manage routes, stops, operators, buses, fares and route-stop sequences, and view reports. This GitHub Pages site is a static visual preview; sign-in, database changes, uploads, and live fare lookups are available on Railway. The live Railway Admin API also passed a controlled operator CREATE/READ/UPDATE/DELETE check on 11 December 2026; this does not make the Pages preview database-connected.</div>',
    '      <a href="https://fareline-production.up.railway.app/" target="_blank" rel="noopener noreferrer">Go to production Fareline</a>',
    '    </aside>', ''
])
if account_marker not in html or connection_marker not in html:
    raise SystemExit("Pages preview insertion point is missing from public/index.html")
if 'class="pages-live-cta"' not in html:
    html = html.replace(account_marker, account_marker + chr(10) + button, 1)
if 'class="pages-deployment-note"' not in html:
    html = html.replace(connection_marker, notice + connection_marker, 1)
index.write_text(html, encoding="utf-8", newline=chr(10))
print("GitHub Pages preview built with live Railway deployment links.")
