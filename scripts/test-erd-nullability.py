from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
sql = (root / "fare_dispute_redressal.sql").read_text(encoding="utf-8-sig")
assertions = (root / "scripts" / "assert-database-schema.sql").read_text(encoding="utf-8-sig")
api = (root / "public" / "api.php").read_text(encoding="utf-8-sig")
bootstrap = (root / "src" / "bootstrap.php").read_text(encoding="utf-8-sig")

def table_body(name: str) -> str:
    match = re.search(
        rf"CREATE TABLE\s+`?{re.escape(name)}`?\s*\((.*?)\)\s*ENGINE\s*=",
        sql,
        re.IGNORECASE | re.DOTALL,
    )
    assert match, f"Missing CREATE TABLE for {name}"
    return match.group(1)

user_body = table_body("USER")
phone = re.search(r"^\s*phone\s+VARCHAR\(15\)\s+([^,\n]+)", user_body, re.IGNORECASE | re.MULTILINE)
assert phone, "USER.phone VARCHAR(15) column definition is missing"
assert re.search(r"\bNULL\b", phone.group(1), re.IGNORECASE), "USER.phone must explicitly remain nullable"
assert not re.search(r"\bNOT\s+NULL\b", phone.group(1), re.IGNORECASE), "USER.phone must not be NOT NULL"

operator_body = table_body("BUS_OPERATOR")
assert re.search(r"license_no\s+VARCHAR\(50\)\s+NOT\s+NULL", operator_body, re.IGNORECASE)
assert re.search(r"UNIQUE\s*\(\s*license_no\s*\)", operator_body, re.IGNORECASE)

bus_body = table_body("BUS")
assert re.search(r"bus_number\s+VARCHAR\(20\)\s+NOT\s+NULL", bus_body, re.IGNORECASE)
assert re.search(r"UNIQUE\s*\(\s*bus_number\s*\)", bus_body, re.IGNORECASE)

assert "is_nullable <> 'YES'" in assertions, "CI schema assertion must require USER.phone to be nullable"
assert "phone IS NULL" not in assertions, "CI seed-data assertion must not make USER.phone mandatory"
assert "required_bd_phone($data)" in api and "function required_bd_phone" in bootstrap, (
    "Application-level passenger registration must continue to require a valid phone number"
)

print("PASS: USER.phone nullable in SQL; operator licence and bus number remain NOT NULL UNIQUE; public registration still requires a valid phone.")