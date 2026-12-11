#!/usr/bin/env python3
"""Build the static GitHub Pages preview and label the Railway production app."""
from pathlib import Path
import os
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"
SITE.mkdir(exist_ok=True)

for name in ("index.html", "app.js", "styles.css", "favicon.svg"):
    shutil.copy2(ROOT / "public" / name, SITE / name)

# Publish the current team-facing documents alongside the static preview.
PAGES_DOCS = SITE / "docs"
PAGES_DOCS.mkdir(parents=True, exist_ok=True)
for name in ("Fareline_CSE311L_Team06_Viva_Guide_Updated.docx", "CSE311L_Team06_ERD_Schema_Design.pdf"):
    source = ROOT / "docs" / name
    if not source.is_file():
        raise SystemExit(f"Required Pages document is missing: {source}")
    shutil.copy2(source, PAGES_DOCS / name)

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
    '      <div><strong>Live production is on Railway.</strong> This GitHub Pages site is a static preview. The live Fareline application uses PHP, Apache and MySQL for current routes and approved fares, passenger accounts, complaint submission and tracking, evidence uploads, and administrator tools. GitHub Pages cannot connect to the production database, sign in, submit complaints, or upload evidence. Use the live Railway site for interactive work.</div>',
    '      <nav class="pages-resource-links" aria-label="Project resources">',
    '        <a href="https://fareline-production.up.railway.app/" target="_blank" rel="noopener noreferrer">Open live Fareline</a>',
    '        <a href="docs/Fareline_CSE311L_Team06_Viva_Guide_Updated.docx">Team 06 viva guide (Word)</a>',
    '        <a href="docs/CSE311L_Team06_ERD_Schema_Design.pdf">Approved ERD (PDF)</a>',
    '        <a href="https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system" target="_blank" rel="noopener noreferrer">Repository</a>',
    '      </nav>',
    '    </aside>',
    '',
])

if css_count != 1 or js_count != 1:
    raise SystemExit(f"Expected one CSS and JS cache URL; CSS={css_count}, JS={js_count}")
if 'id="accountButton"' not in html or 'id="createAccountButton"' not in html or connection_marker not in html:
    raise SystemExit("Pages preview is missing account controls or connection banner")
if 'class="pages-deployment-note"' not in html:
    html = html.replace(connection_marker, notice + connection_marker, 1)
for resource in ("docs/Fareline_CSE311L_Team06_Viva_Guide_Updated.docx", "docs/CSE311L_Team06_ERD_Schema_Design.pdf"):
    if not (SITE / resource).is_file() or resource not in html:
        raise SystemExit(f"Pages preview resource is missing or not linked: {resource}")

index.write_text(html, encoding="utf-8", newline="\n")
print("GitHub Pages preview built with paired Sign in / Create new account controls and production links.")
