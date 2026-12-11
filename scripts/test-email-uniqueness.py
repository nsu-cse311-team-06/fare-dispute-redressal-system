from pathlib import Path

root = Path(__file__).resolve().parents[1]
api = (root / "public" / "api.php").read_text(encoding="utf-8-sig")
schema = (root / "fare_dispute_redressal.sql").read_text(encoding="utf-8-sig")
assertions = (root / "scripts" / "assert-database-schema.sql").read_text(encoding="utf-8-sig")

checks = [
    ("registration lowercases email before lookup", "$email = strtolower($email);" in api),
    ("registration checks USER before INSERT", "SELECT user_id FROM" in api and "WHERE email = ? LIMIT 1" in api),
    ("duplicate registration returns HTTP 409 with a clear message", "This email is already registered" in api and "], 409);" in api),
    ("INSERT and session use the same normalized email", "$email," in api and "'email' => $email" in api),
    ("database USER table has the unique email constraint", "uq_user_email UNIQUE (email)" in schema),
    ("duplicate-key race is handled", "errorInfo[1]" in api and "1062" in api),
    ("CI schema assertion checks unique email index", "v_email_unique" in assertions and "uq_user_email" in assertions),
]
failed = []
for label, passed in checks:
    print(("PASS: " if passed else "FAIL: ") + label)
    if not passed:
        failed.append(label)
raise SystemExit(1 if failed else 0)
