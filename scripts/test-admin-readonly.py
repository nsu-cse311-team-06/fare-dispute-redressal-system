from pathlib import Path

root = Path(__file__).resolve().parents[1]
ui = (root / "public" / "app.js").read_text(encoding="utf-8-sig")
api = (root / "public" / "api.php").read_text(encoding="utf-8-sig")
bootstrap = (root / "src" / "bootstrap.php").read_text(encoding="utf-8-sig")

table = ui[ui.index("function complaintTable"):ui.index("function statusBadge")]
actions = table[table.index('<td><div class="row-actions">'):]
admin_start = actions.index('${admin ?')
admin_end = actions.index(' : `', admin_start)
admin_actions = actions[admin_start:admin_end]
passenger_actions = actions[admin_end:]

checks = [
    ("Admin complaint rows have Review", 'data-action="review"' in admin_actions),
    ("Admin complaint rows have View", 'data-action="view-complaint"' in admin_actions),
    ("Admin complaint rows do not have Edit", 'data-action="edit-complaint"' not in admin_actions),
    ("Admin complaint rows do not have Delete", 'data-action="delete-complaint"' not in admin_actions),
    ("Passenger complaint rows retain Edit", 'data-action="edit-complaint"' in passenger_actions),
    ("Passenger complaint rows retain Delete", 'data-action="delete-complaint"' in passenger_actions),
    ("View action opens the read-only detail viewer", 'action === "view-complaint"' in ui and "openComplaintViewer(button.dataset.id)" in ui),
    ("Admin cannot PUT complaint details", "Administrators cannot edit passenger complaints" in api),
    ("Admin cannot DELETE complaint", "Administrators cannot delete passenger complaints" in api),
    ("Admin cannot upload complaint evidence", "Administrators can view complaint evidence but cannot upload it." in api),
    ("Admin cannot delete complaint evidence", "Administrators can view complaint evidence but cannot delete it." in api),
    ("Read-only complaint details include bus data", "b.bus_number, b.bus_type" in bootstrap),
]
failed = []
for label, passed in checks:
    print(("PASS: " if passed else "FAIL: ") + label)
    if not passed:
        failed.append(label)
raise SystemExit(1 if failed else 0)
