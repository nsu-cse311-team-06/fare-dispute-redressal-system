import json
import unittest
from decimal import Decimal
from pathlib import Path

from scripts.generate_map_fares import calculate_fare, build_pair_fares


class FareCalculationTests(unittest.TestCase):
    def test_city_bus_minimum_fare_applies_to_short_journeys(self):
        self.assertEqual(calculate_fare(Decimal('1.20')), Decimal('10.00'))

    def test_city_bus_rate_is_applied_to_road_distance(self):
        self.assertEqual(calculate_fare(Decimal('10.00')), Decimal('27.00'))

    def test_fare_is_rounded_to_two_decimal_places(self):
        self.assertEqual(calculate_fare(Decimal('3.333')), Decimal('10.00'))
        self.assertEqual(calculate_fare(Decimal('10.111')), Decimal('27.30'))

    def test_every_downstream_stop_pair_gets_a_fare(self):
        distances = [Decimal('2.00'), Decimal('3.00'), Decimal('1.50')]
        pairs = build_pair_fares(distances)
        self.assertEqual(len(pairs), 6)
        self.assertEqual(pairs[(0, 1)], (Decimal('2.00'), Decimal('10.00')))
        self.assertEqual(pairs[(0, 2)], (Decimal('5.00'), Decimal('13.50')))
        self.assertEqual(pairs[(0, 3)], (Decimal('6.50'), Decimal('17.55')))
        self.assertEqual(pairs[(1, 3)], (Decimal('4.50'), Decimal('12.15')))

    def test_generated_schedule_covers_every_pair_on_all_routes(self):
        root = Path(__file__).resolve().parents[1]
        live = json.loads((root / "scripts" / "live-route-input.json").read_text(encoding="utf-8-sig"))
        schedule = json.loads((root / "scripts" / "map-route-legs.json").read_text(encoding="utf-8"))
        self.assertEqual(len(live["routes"]), 99)
        self.assertEqual(len(schedule["routes"]), 99)
        route_stops = {}
        for item in live["route_stops"]:
            route_stops.setdefault(int(item["route_id"]), []).append(item)
        route_sequences = []
        for route in live["routes"]:
            ordered = sorted(route_stops[int(route["route_id"])], key=lambda item: int(item["stop_order"]))
            route_sequences.append(tuple(int(item["stop_id"]) for item in ordered))
        self.assertEqual(len(set(route_sequences)), 99, "duplicate journeys must be consolidated")
        self.assertEqual(len(live["route_stops"]), 1586)
        pair_count = 0
        for route in schedule["routes"]:
            stops = route["stops"]
            legs = route["legs"]
            expected_stops = route_stops[int(route["route_id"])]
            self.assertEqual(len(stops), len(expected_stops), route["route_name"])
            self.assertEqual(len(legs), len(stops) - 1, route["route_name"])
            self.assertTrue(all(Decimal(leg["distance_km"]) > 0 for leg in legs), route["route_name"])
            pair_count += len(stops) * (len(stops) - 1) // 2
        self.assertEqual(pair_count, 14901)
        sql_lines = (root / "docker" / "map-calculated-fares.sql").read_text(encoding="utf-8").splitlines()
        sql_pairs = sum(line.startswith("('") for line in sql_lines)
        self.assertEqual(sql_pairs, 14901)
        insert_statements = sum(line.startswith("INSERT INTO tmp_map_route_fares") for line in sql_lines)
        self.assertEqual(insert_statements, 30)

    def test_invalid_or_missing_map_distances_are_rejected(self):
        self.assertEqual(calculate_fare(Decimal('0')), Decimal('10.00'))
        with self.assertRaises(ValueError):
            calculate_fare(Decimal('-1'))


if __name__ == '__main__':
    unittest.main()

