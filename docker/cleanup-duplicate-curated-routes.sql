-- Remove the 50 duplicate, unpriced curated route rows. The same services already
-- exist in the source catalogue with their established stop order and fare history.
-- Remove the old Bonoshri starter row only if it has no fare history; keep it when fares exist.
-- This migration is safe to run on every application start.

START TRANSACTION;

DELETE rs
FROM ROUTE_STOP rs
JOIN ROUTE r ON r.route_id = rs.route_id
JOIN ROUTE base_route
  ON base_route.origin = r.origin
 AND base_route.destination = r.destination
 AND base_route.route_id <> r.route_id
 AND base_route.route_name NOT LIKE '% ? %'
JOIN FARE base_fare ON base_fare.route_id = base_route.route_id
LEFT JOIN FARE duplicate_fare ON duplicate_fare.route_id = r.route_id
WHERE r.route_name LIKE '% ? %'
  AND duplicate_fare.fare_id IS NULL;

DELETE r
FROM ROUTE r
JOIN ROUTE base_route
  ON base_route.origin = r.origin
 AND base_route.destination = r.destination
 AND base_route.route_id <> r.route_id
 AND base_route.route_name NOT LIKE '% ? %'
JOIN FARE base_fare ON base_fare.route_id = base_route.route_id
LEFT JOIN FARE duplicate_fare ON duplicate_fare.route_id = r.route_id
WHERE r.route_name LIKE '% ? %'
  AND duplicate_fare.fare_id IS NULL;

DELETE rs
FROM ROUTE_STOP rs
JOIN ROUTE r ON r.route_id = rs.route_id
LEFT JOIN FARE f ON f.route_id = r.route_id
WHERE r.route_name = 'Bonoshri to Mohammadpur Shia Mosque'
  AND f.fare_id IS NULL;

DELETE r
FROM ROUTE r
LEFT JOIN FARE f ON f.route_id = r.route_id
WHERE r.route_name = 'Bonoshri to Mohammadpur Shia Mosque'
  AND f.fare_id IS NULL;

COMMIT;
