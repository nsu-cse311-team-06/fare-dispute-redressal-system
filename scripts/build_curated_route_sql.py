import json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
source = ROOT / "scripts" / "curated_dhaka_routes_50.json"
output = ROOT / "docker" / "curated-dhaka-routes.sql"
rows = json.loads(source.read_text(encoding="utf-8-sig"))

def q(value):
    return "'" + str(value).replace("\\", "\\\\").replace("'", "''") + "'"

seen, routes, links = {}, [], []
for route in rows:
    base = re.sub(r"\\s+", " ", route["route_name"]).strip()
    name = f"{base} \u2014 {route['origin']} \u2192 {route['destination']}"
    if name in seen:
        seen[name] += 1
        name = f"{name} [{seen[name]}]"
    else:
        seen[name] = 1
    name = name[:100]
    routes.append((name, route["origin"], route["destination"], route["source_url"]))
    seen_stops, order = set(), 0
    for stop in route["stops"]:
        if stop.casefold() in seen_stops:
            continue
        seen_stops.add(stop.casefold())
        order += 1
        links.append((name, order, stop))

lines = [
    "-- Curated Dhaka bus routes: 50 source-listed route variants with ordered stop sequences.",
    "-- Route labels preserve the original source-language service names and terminal pair.",
    "-- Community-maintained listings; not BRTA route permits or proof of current operation.",
    "-- Does not fabricate operator licence numbers, vehicle registration numbers, or fares.",
    "SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;",
    "START TRANSACTION;",
    "CREATE TEMPORARY TABLE tmp_curated_routes (route_name VARCHAR(100) NOT NULL PRIMARY KEY, origin VARCHAR(100) NOT NULL, destination VARCHAR(100) NOT NULL, source_url VARCHAR(500) NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;",
    "INSERT INTO tmp_curated_routes (route_name,origin,destination,source_url) VALUES",
    ",\n".join("("+",".join(map(q,row))+")" for row in routes)+";",
    "CREATE TEMPORARY TABLE tmp_curated_route_stops (route_name VARCHAR(100) NOT NULL, stop_order INT NOT NULL, stop_name VARCHAR(100) NOT NULL, PRIMARY KEY(route_name,stop_order)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;",
    "INSERT INTO tmp_curated_route_stops (route_name,stop_order,stop_name) VALUES",
    ",\n".join("("+q(name)+","+str(order)+","+q(stop)+")" for name,order,stop in links)+";",
    "INSERT INTO STOP (stop_name) SELECT DISTINCT t.stop_name FROM tmp_curated_route_stops t WHERE NOT EXISTS (SELECT 1 FROM STOP s WHERE LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)));",
    "INSERT IGNORE INTO ROUTE (route_name,origin,destination) SELECT t.route_name,t.origin,t.destination FROM tmp_curated_routes t;",
    "INSERT IGNORE INTO ROUTE_STOP (route_id,stop_id,stop_order) SELECT r.route_id,s.stop_id,t.stop_order FROM tmp_curated_route_stops t JOIN ROUTE r ON r.route_name=t.route_name JOIN STOP s ON LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)) WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id);",
    "DROP TEMPORARY TABLE tmp_curated_route_stops;",
    "DROP TEMPORARY TABLE tmp_curated_routes;",
    "COMMIT;",
    "SELECT 'CURATED_ROUTES' metric,COUNT(*) total FROM ROUTE WHERE route_name LIKE '%\u2192%';",
    "SELECT 'CURATED_ROUTE_STOPS' metric,COUNT(*) total FROM ROUTE_STOP rs JOIN ROUTE r ON r.route_id=rs.route_id WHERE r.route_name LIKE '%\u2192%';",
]
output.write_text("\n\n".join(lines)+"\n", encoding="utf-8", newline="\n")
print(f"ROUTES={len(routes)} LINKS={len(links)} OUTPUT={output}")
