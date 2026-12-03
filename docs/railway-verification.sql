-- Fareline / Railway SQL verification queries.
-- Run these in the fare_dispute_db Query tab. All statements are read-only.

USE fare_dispute_db;

-- 1) Exact row counts for every approved base table.
SELECT 'USER' AS table_name, COUNT(*) AS row_count FROM `USER`
UNION ALL SELECT 'BUS_OPERATOR', COUNT(*) FROM BUS_OPERATOR
UNION ALL SELECT 'BUS', COUNT(*) FROM BUS
UNION ALL SELECT 'ROUTE', COUNT(*) FROM ROUTE
UNION ALL SELECT 'STOP', COUNT(*) FROM STOP
UNION ALL SELECT 'ROUTE_STOP', COUNT(*) FROM ROUTE_STOP
UNION ALL SELECT 'FARE', COUNT(*) FROM FARE
UNION ALL SELECT 'COMPLAINT', COUNT(*) FROM COMPLAINT
UNION ALL SELECT 'COMPLAINT_PHOTO', COUNT(*) FROM COMPLAINT_PHOTO
UNION ALL SELECT 'COMPLAINT_REVIEW', COUNT(*) FROM COMPLAINT_REVIEW
ORDER BY table_name;

-- 2) Schema object counts.
SELECT 'BASE TABLES' AS object_type, COUNT(*) AS object_count
FROM information_schema.tables
WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE'
UNION ALL
SELECT 'VIEWS', COUNT(*)
FROM information_schema.views
WHERE table_schema = DATABASE()
UNION ALL
SELECT 'TRIGGERS', COUNT(*)
FROM information_schema.triggers
WHERE trigger_schema = DATABASE()
UNION ALL
SELECT 'PROJECT INDEXES', COUNT(DISTINCT index_name)
FROM information_schema.statistics
WHERE table_schema = DATABASE()
  AND index_name IN (
      'idx_complaint_status', 'idx_complaint_passenger',
      'idx_complaint_bus', 'idx_complaint_fare',
      'idx_fare_lookup', 'idx_review_complaint'
  );

-- 3) Approved routes, stops, buses and operators.
SELECT * FROM ROUTE ORDER BY route_id;
SELECT * FROM STOP ORDER BY stop_id;
SELECT b.bus_id, b.bus_number, b.bus_type, bo.operator_name
FROM BUS b
JOIN BUS_OPERATOR bo ON bo.operator_id = b.operator_id
ORDER BY b.bus_id;

-- 4) Active fares.
SELECT f.fare_id, r.route_name, sf.stop_name AS boarding_stop,
       st.stop_name AS destination_stop, f.approved_fare,
       f.effective_from, f.effective_to
FROM FARE f
JOIN ROUTE r ON r.route_id = f.route_id
JOIN STOP sf ON sf.stop_id = f.from_stop_id
JOIN STOP st ON st.stop_id = f.to_stop_id
WHERE f.effective_from <= CURDATE()
  AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())
ORDER BY f.fare_id;

-- 5) Sample complaints and calculated fare differences.
SELECT tracking_number, passenger_name, route_name, bus_number,
       approved_fare, amount_paid, fare_difference, status
FROM v_complaint_details
ORDER BY complaint_id;

-- 6) Evidence and administrator review audit history.
SELECT cp.photo_id, c.tracking_number, cp.file_path, cp.uploaded_at
FROM COMPLAINT_PHOTO cp
JOIN COMPLAINT c ON c.complaint_id = cp.complaint_id
ORDER BY cp.photo_id;

SELECT c.tracking_number, u.full_name AS admin_name,
       cr.decision, cr.remarks, cr.reviewed_at
FROM COMPLAINT_REVIEW cr
JOIN COMPLAINT c ON c.complaint_id = cr.complaint_id
JOIN `USER` u ON u.user_id = cr.admin_id
ORDER BY cr.review_id;

-- Expected seed counts after successful import:
-- USER 5, BUS_OPERATOR 3, BUS 4, ROUTE 2, STOP 7,
-- ROUTE_STOP 10, FARE 5, COMPLAINT 4,
-- COMPLAINT_PHOTO 3, COMPLAINT_REVIEW 3.
