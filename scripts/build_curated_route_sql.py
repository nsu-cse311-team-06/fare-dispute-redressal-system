import json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
source = ROOT / "scripts" / "curated_dhaka_routes_50.json"
output = ROOT / "docker" / "curated-dhaka-routes.sql"
rows = json.loads(source.read_text(encoding="utf-8-sig"))

def q(value):
    return "'" + str(value).replace("\\", "\\\\").replace("'", "''") + "'"

routes, links = [], []
seen_names = set()
for route in rows:
    original = re.sub(r"\\s+", " ", route["route_name"]).strip()
    service = original.split(" (", 1)[0].strip()
    suffix = f" (curated) - {route['origin']} to {route['destination']}"
    service = service[:max(1, 100-len(suffix))].rstrip()
    name = service + suffix
    if name in seen_names:
        n = 2
        while f"{name[:94]} [{n}]" in seen_names:
            n += 1
        name = f"{name[:94]} [{n}]"
    seen_names.add(name)
    routes.append((name, service, route["origin"], route["destination"], route["source_url"]))
    seen_stops = set()
    order = 0
    for stop in route["stops"]:
        key = stop.casefold()
        if key in seen_stops:
            continue
        seen_stops.add(key)
        order += 1
        links.append((name, order, stop))

lines = [
    "-- 50 curated Dhaka bus-service variants with source-listed ordered stops.",
    "-- Service labels are normalized to readable English; original route and stop names remain source-linked.",
    "-- Community-maintained listings, not BRTA permits or proof of current operation.",
    "-- Does not invent operator licences, vehicle registrations or fares.",
    "SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;",
    "START TRANSACTION;",
    "CREATE TEMPORARY TABLE tmp_curated_routes (route_name VARCHAR(100) NOT NULL PRIMARY KEY, service_key VARCHAR(100) NOT NULL, origin VARCHAR(100) NOT NULL, destination VARCHAR(100) NOT NULL, source_url VARCHAR(500) NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;",
    "INSERT INTO tmp_curated_routes (route_name,service_key,origin,destination,source_url) VALUES",
    ",\n".join("("+",".join(map(q,row))+ ")" for row in routes) + ";",
    "-- Rename the earlier mojibake labels in place; preserve their route IDs, stops, fares and complaint references.",
    "UPDATE ROUTE r JOIN tmp_curated_routes t ON r.origin=t.origin AND r.destination=t.destination AND LEFT(r.route_name,CHAR_LENGTH(t.service_key))=t.service_key SET r.route_name=t.route_name WHERE (LOCATE(BINARY '?',BINARY r.route_name)>0 OR LOCATE(BINARY CHAR(26),BINARY r.route_name)>0 OR LOCATE(BINARY CONVERT(0xEFBFBD USING utf8mb4),BINARY r.route_name)>0);",
    "CREATE TEMPORARY TABLE tmp_curated_route_stops (route_name VARCHAR(100) NOT NULL, stop_order INT NOT NULL, stop_name VARCHAR(100) NOT NULL, PRIMARY KEY(route_name,stop_order)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;",
    "INSERT INTO tmp_curated_route_stops (route_name,stop_order,stop_name) VALUES",
    ",\n".join("("+q(name)+","+str(order)+","+q(stop)+")" for name,order,stop in links) + ";",
    "INSERT INTO STOP (stop_name) SELECT DISTINCT t.stop_name FROM tmp_curated_route_stops t WHERE NOT EXISTS (SELECT 1 FROM STOP s WHERE LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)));",
    "INSERT IGNORE INTO ROUTE (route_name,origin,destination) SELECT t.route_name,t.origin,t.destination FROM tmp_curated_routes t;",
    "INSERT IGNORE INTO ROUTE_STOP (route_id,stop_id,stop_order) SELECT r.route_id,s.stop_id,t.stop_order FROM tmp_curated_route_stops t JOIN ROUTE r ON r.route_name=t.route_name JOIN STOP s ON LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)) WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id);",
    "DROP TEMPORARY TABLE tmp_curated_route_stops;",
    "DROP TEMPORARY TABLE tmp_curated_routes;",
    "COMMIT;",
    "SELECT 'CURATED_ROUTES' metric,COUNT(*) total FROM ROUTE WHERE route_name LIKE '%(curated)%';",
    "SELECT 'CURATED_ROUTE_STOPS' metric,COUNT(*) total FROM ROUTE_STOP rs JOIN ROUTE r ON r.route_id=rs.route_id WHERE r.route_name LIKE '%(curated)%';",
]
output.write_text("\n\n".join(lines)+"\n", encoding="utf-8", newline="\n")
print(f"ROUTES={len(routes)} LINKS={len(links)} MAX_NAME={max(map(lambda x: len(x[0]), routes))} OUTPUT={output}")
