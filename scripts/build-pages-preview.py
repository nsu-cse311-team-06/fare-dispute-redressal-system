#!/usr/bin/env python3
"""Build the static GitHub Pages preview and label the Railway production app."""
from pathlib import Path
import os
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"
SITE.mkdir(exist_ok=True)

for name in ("index.html", "app.js", "styles.css"):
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

connection_marker = '    <div class="connection-banner" id="connectionBanner" role="status" hidden></div>'
notice = "\n".join([
    '    <aside class="pages-deployment-note" aria-label="Live deployment information">',
    '      <div><strong>Live production is on Railway.</strong> Fareline is running with PHP 8.3, Apache, and MySQL 8. The live catalogue currently serves 150 Dhaka routes, 358 stops, and 2,672 ordered route-stop links. Passengers can register, sign in, look up stored fares for journeys between downstream stops, submit and edit disputes with photo evidence, and track cases. Administrators can review complaints, manage routes, stops, operators, buses, fares and route-stop sequences, and view reports. This GitHub Pages site is a static visual preview; sign-in, database changes, uploads, and live fare lookups are available on Railway. The live Railway Admin API also passed a controlled operator CREATE/READ/UPDATE/DELETE check on 11 December 2026; this does not make the Pages preview database-connected.</div>',
    '      <a href="https://fareline-production.up.railway.app/" target="_blank" rel="noopener noreferrer">Go to production Fareline</a>',
    '    </aside>',
    '',
])

if css_count != 1 or js_count != 1:
    raise SystemExit(f"Expected one CSS and JS cache URL; CSS={css_count}, JS={js_count}")
if 'id="accountButton"' not in html or 'id="createAccountButton"' not in html or connection_marker not in html:
    raise SystemExit("Pages preview is missing account controls or connection banner")
if 'class="pages-deployment-note"' not in html:
    html = html.replace(connection_marker, notice + connection_marker, 1)

index.write_text(html, encoding="utf-8", newline="\n")
print("GitHub Pages preview built with paired Sign in / Create new account controls and production links.")
