from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
SQL = (ROOT / "fare_dispute_redressal.sql").read_text(encoding="utf-8-sig")
ASSERTIONS = (ROOT / "scripts" / "assert-database-schema.sql").read_text(encoding="utf-8-sig")
RECONCILIATION = (ROOT / "docs" / "ERD-IMPLEMENTATION-RECONCILIATION.md").read_text(encoding="utf-8-sig")
API = (ROOT / "public" / "api.php").read_text(encoding="utf-8-sig")
BOOTSTRAP = (ROOT / "src" / "bootstrap.php").read_text(encoding="utf-8-sig")


def trigger_body(name: str) -> str:
    match = re.search(
        rf"CREATE TRIGGER\s+{re.escape(name)}\b(.*?)END//",
        SQL,
        re.IGNORECASE | re.DOTALL,
    )
    assert match, f"Missing trigger {name}"
    return match.group(1)


fare_table = re.search(
    r"CREATE TABLE FARE\s*\((.*?)\)\s*ENGINE\s*=\s*InnoDB",
    SQL,
    re.IGNORECASE | re.DOTALL,
)
assert fare_table, "Could not locate the canonical FARE table definition"
fare_ddl = fare_table.group(1)
assert re.search(
    r"CONSTRAINT\s+chk_fare_dates\s+CHECK\s*\(\s*effective_to\s+IS\s+NULL\s+OR\s+effective_to\s*>=\s*effective_from",
    fare_ddl,
    re.IGNORECASE,
), "FARE must have the documented chk_fare_dates CHECK constraint"

insert_trigger = trigger_body("trg_fare_bi")
update_trigger = trigger_body("trg_fare_bu")
for label, body in (("insert", insert_trigger), ("update", update_trigger)):
    assert "effective_to IS NULL OR existing_fare.effective_from <= NEW.effective_to" in body, (
        f"FARE {label} trigger must detect an existing period starting before the new period ends"
    )
    assert "existing_fare.effective_to IS NULL OR existing_fare.effective_to >= NEW.effective_from" in body, (
        f"FARE {label} trigger must detect an existing period ending after the new period starts"
    )
    assert "FOR UPDATE" not in body, (
        f"FARE {label} trigger must not lock tables that may be referenced by the invoking statement"
    )
    assert "SET v_overlapping_fare_id = (" in body, (
        f"FARE {label} trigger must retain its database-level overlap check"
    )
assert "existing_fare.fare_id <> OLD.fare_id" in update_trigger, (
    "FARE update trigger must exclude the row being updated from its overlap check"
)

assert "function lock_fare_routes(PDO $pdo, array $routeIds): void" in BOOTSTRAP
assert "function assert_fare_period_available(" in BOOTSTRAP
assert "SELECT route_id FROM ROUTE WHERE route_id = ? FOR UPDATE" in BOOTSTRAP
assert "LIMIT 1 FOR UPDATE" in BOOTSTRAP
assert "$pdo->beginTransaction();" in API
assert "lock_fare_routes($pdo, [$fields['route_id']]);" in API
assert "lock_fare_routes($pdo, [(int)$oldRouteId, $fields['route_id']]);" in API
assert "assert_fare_period_available(" in API
assert "catch (Throwable $exception)" in API
assert "rollBack()" in API

post_start = API.index("if ($resource === 'fares' && $method === 'POST'")
post_end = API.index("if ($resource === 'fares' && $method === 'PUT'", post_start)
post_branch = API[post_start:post_end]
assert post_branch.index("lock_fare_routes(") < post_branch.index("assert_fare_period_available(")
assert post_branch.index("assert_fare_period_available(") < post_branch.index("INSERT INTO FARE")

put_start = API.index("if ($resource === 'fares' && $method === 'PUT'")
put_end = API.index("if ($method === 'POST' && $id === null)", put_start)
put_branch = API[put_start:put_end]
assert put_branch.index("SELECT route_id FROM FARE WHERE fare_id = ?") < put_branch.index("lock_fare_routes(")
assert put_branch.index("lock_fare_routes(") < put_branch.index("FOR UPDATE")
assert put_branch.index("FOR UPDATE") < put_branch.index("assert_fare_period_available(")
assert put_branch.index("assert_fare_period_available(") < put_branch.index("UPDATE FARE SET")

assert "Expected three CHECK constraints" in ASSERTIONS
assert "overlapping FARE insert" in ASSERTIONS
assert "overlapping FARE update" in ASSERTIONS
assert "adjacent" in ASSERTIONS
assert "chk_fare_dates" in RECONCILIATION
assert "reject overlapping inclusive date ranges" in RECONCILIATION

print("PASS: FARE date-range CHECK, trigger overlap guards, PHP transaction/route locks, insert/update validation, CI regression cases, and reconciliation documentation.")
