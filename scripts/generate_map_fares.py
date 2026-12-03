#!/usr/bin/env python3
"""Generate the SQL fare schedule for every ordered stop pair."""
from __future__ import annotations

from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / "scripts" / "live-route-input.json"
LEGS = ROOT / "scripts" / "map-route-legs.json"
SQL = ROOT / "docker" / "map-calculated-fares.sql"
CITY_BUS_RATE = Decimal("2.70")
CITY_BUS_MINIMUM = Decimal("10.00")


def calculate_fare(distance_km: Decimal, rate_per_km: Decimal = CITY_BUS_RATE,
                   minimum_fare: Decimal = CITY_BUS_MINIMUM) -> Decimal:
    distance = Decimal(distance_km)
    if not distance.is_finite() or distance < 0:
        raise ValueError("A positive, finite route distance is required")
    return max(minimum_fare, distance * rate_per_km).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP
    )


def build_pair_fares(segment_distances: list[Decimal]) -> dict[tuple[int, int], tuple[Decimal, Decimal]]:
    """Return every ordered downstream pair as (total km, fare)."""
    if not segment_distances:
        raise ValueError("At least one route segment is required")
    result = {}
    for index, distance in enumerate(segment_distances):
        value = Decimal(distance)
        if not value.is_finite() or value <= 0:
            raise ValueError("Every route segment must have a positive finite distance")
    for start in range(len(segment_distances)):
        total = Decimal("0")
        for end in range(start + 1, len(segment_distances) + 1):
            total += Decimal(segment_distances[end - 1])
            total = total.quantize(Decimal("0.01"))
            result[(start, end)] = (total, calculate_fare(total))
    return result


def sql_quote(value: str) -> str:
    return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'"


def write_sql(route_data: list[dict]) -> int:
    rows = []
    total_pairs = 0
    for route in route_data:
        stops = route["stops"]
        legs = route["legs"]
        if len(stops) < 2 or len(legs) != len(stops) - 1:
            raise ValueError(f"Incomplete stop sequence for {route['route_name']}")
        distances = [Decimal(item["distance_km"]) for item in legs]
        pair_fares = build_pair_fares(distances)
        for (start, end), (distance, fare) in pair_fares.items():
            rows.append("(" + ",".join([
                sql_quote(route["route_name"]),
                sql_quote(stops[start]["stop_name"]),
                sql_quote(stops[end]["stop_name"]),
                str(distance), str(fare), str(CITY_BUS_RATE),
            ]) + ")")
            total_pairs += 1

    lines = [
        "-- Route-distance fares generated for every ordered Dhaka route stop pair.",
        "-- Calculation basis: Tk 2.70/km city-bus rate, minimum Tk 10.00.",
        "-- Existing fare history is retained; the current route schedule is refreshed idempotently.",
        "SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;",
        "SET @fareline_fare_basis = 'Route distance Tk 2.70/km';",
        "SET @fareline_map_admin_id = (SELECT user_id FROM `USER` WHERE role='Admin' ORDER BY user_id LIMIT 1);",
        "SET @fareline_sql = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='FARE' AND column_name='fare_basis')=0, 'ALTER TABLE FARE ADD COLUMN fare_basis VARCHAR(60) NOT NULL DEFAULT ''Admin-entered'', ADD COLUMN distance_km DECIMAL(8,2) NULL, ADD COLUMN rate_per_km DECIMAL(5,2) NULL', 'SELECT 1');",
        "PREPARE fareline_stmt FROM @fareline_sql; EXECUTE fareline_stmt; DEALLOCATE PREPARE fareline_stmt;",
        "SET @fareline_sql = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='FARE' AND column_name='distance_km')=0, 'ALTER TABLE FARE ADD COLUMN distance_km DECIMAL(8,2) NULL', 'SELECT 1');",
        "PREPARE fareline_stmt FROM @fareline_sql; EXECUTE fareline_stmt; DEALLOCATE PREPARE fareline_stmt;",
        "SET @fareline_sql = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='FARE' AND column_name='rate_per_km')=0, 'ALTER TABLE FARE ADD COLUMN rate_per_km DECIMAL(5,2) NULL', 'SELECT 1');",
        "PREPARE fareline_stmt FROM @fareline_sql; EXECUTE fareline_stmt; DEALLOCATE PREPARE fareline_stmt;",
        "CREATE OR REPLACE VIEW v_current_fares AS SELECT f.fare_id,r.route_name,sf.stop_name AS boarding_stop,st.stop_name AS destination_stop,f.approved_fare,f.fare_basis,f.distance_km,f.rate_per_km,f.effective_from,f.effective_to FROM FARE f JOIN ROUTE r ON r.route_id=f.route_id JOIN STOP sf ON sf.stop_id=f.from_stop_id JOIN STOP st ON st.stop_id=f.to_stop_id WHERE f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE());",
        "START TRANSACTION;",
        "UPDATE FARE SET fare_basis='Legacy course data',effective_to=DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY) WHERE fare_basis='Admin-entered' AND effective_from='2026-09-22' AND effective_to IS NULL;",
        "UPDATE FARE SET effective_to=CASE WHEN effective_from<CURRENT_DATE THEN DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY) ELSE CURRENT_DATE END WHERE fare_basis=@fareline_fare_basis AND effective_to IS NULL;",
        "CREATE TEMPORARY TABLE tmp_map_route_fares (route_name VARCHAR(100) NOT NULL, from_stop VARCHAR(100) NOT NULL, to_stop VARCHAR(100) NOT NULL, route_distance_km DECIMAL(8,2) NOT NULL, fare_amount DECIMAL(8,2) NOT NULL, fare_rate_per_km DECIMAL(5,2) NOT NULL, PRIMARY KEY(route_name,from_stop,to_stop)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;",
        "INSERT INTO tmp_map_route_fares (route_name,from_stop,to_stop,route_distance_km,fare_amount,fare_rate_per_km) VALUES",
        ",\n".join(rows) + ";",
        "INSERT INTO FARE (route_id,from_stop_id,to_stop_id,approved_fare,effective_from,effective_to,managed_by,fare_basis,distance_km,rate_per_km)",
        "SELECT r.route_id,sf.stop_id,st.stop_id,t.fare_amount,CURRENT_DATE,NULL,@fareline_map_admin_id,@fareline_fare_basis,t.route_distance_km,t.fare_rate_per_km",
        "FROM tmp_map_route_fares t JOIN ROUTE r ON r.route_name=t.route_name",
        "JOIN STOP sf ON LOWER(TRIM(sf.stop_name))=LOWER(TRIM(t.from_stop))",
        "JOIN STOP st ON LOWER(TRIM(st.stop_name))=LOWER(TRIM(t.to_stop))",
        "ON DUPLICATE KEY UPDATE approved_fare=IF(fare_basis='Admin-entered',approved_fare,VALUES(approved_fare)),distance_km=IF(fare_basis='Admin-entered',distance_km,VALUES(distance_km)),rate_per_km=IF(fare_basis='Admin-entered',rate_per_km,VALUES(rate_per_km)),effective_to=IF(fare_basis='Admin-entered',effective_to,NULL),fare_basis=IF(fare_basis='Admin-entered',fare_basis,VALUES(fare_basis));",
        "DROP TEMPORARY TABLE tmp_map_route_fares;",
        "COMMIT;",
        "SELECT 'MAP_CALCULATED_FARES' AS metric,COUNT(*) AS records FROM FARE WHERE fare_basis=@fareline_fare_basis AND effective_from=CURRENT_DATE AND effective_to IS NULL;",
        "SELECT 'ROUTES_WITH_ACTIVE_FARES' AS metric,COUNT(DISTINCT route_id) AS records FROM FARE WHERE effective_from<=CURRENT_DATE AND (effective_to IS NULL OR effective_to>=CURRENT_DATE);",
        "SELECT 'ROUTES_WITHOUT_ACTIVE_FARES' AS metric,COUNT(*) AS records FROM ROUTE r WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURRENT_DATE AND (f.effective_to IS NULL OR f.effective_to>=CURRENT_DATE));",
    ]
    insert_header = "INSERT INTO tmp_map_route_fares (route_name,from_stop,to_stop,route_distance_km,fare_amount,fare_rate_per_km) VALUES"
    insert_index = lines.index(insert_header)
    # Keep each statement comfortably below MySQL's default max_allowed_packet.
    chunked_inserts = [
        insert_header + "\n" + ",\n".join(rows[offset:offset + 500]) + ";"
        for offset in range(0, len(rows), 500)
    ]
    lines[insert_index:insert_index + 2] = chunked_inserts
    SQL.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    return total_pairs

