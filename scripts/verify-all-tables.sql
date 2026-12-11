SET NAMES utf8mb4;

SELECT 'USER' AS table_name,COUNT(*) AS records FROM `USER`
UNION ALL SELECT 'BUS_OPERATOR',COUNT(*) FROM BUS_OPERATOR
UNION ALL SELECT 'BUS',COUNT(*) FROM BUS
UNION ALL SELECT 'ROUTE',COUNT(*) FROM ROUTE
UNION ALL SELECT 'STOP',COUNT(*) FROM STOP
UNION ALL SELECT 'ROUTE_STOP',COUNT(*) FROM ROUTE_STOP
UNION ALL SELECT 'FARE',COUNT(*) FROM FARE
UNION ALL SELECT 'ACTIVE_FARES',COUNT(*) FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())
UNION ALL SELECT 'EXPECTED_DOWNSTREAM_STOP_PAIRS',COALESCE(SUM(pair_count),0) FROM (SELECT COUNT(*)*(COUNT(*)-1)/2 AS pair_count FROM ROUTE_STOP GROUP BY route_id) route_pairs
UNION ALL SELECT 'COMPLAINT',COUNT(*) FROM COMPLAINT
UNION ALL SELECT 'COMPLAINT_PHOTO',COUNT(*) FROM COMPLAINT_PHOTO
UNION ALL SELECT 'COMPLAINT_REVIEW',COUNT(*) FROM COMPLAINT_REVIEW;

SELECT 'orphan_buses' AS check_name,COUNT(*) AS failures
FROM BUS b LEFT JOIN BUS_OPERATOR o ON o.operator_id=b.operator_id WHERE o.operator_id IS NULL
UNION ALL
SELECT 'orphan_route_stops',COUNT(*)
FROM ROUTE_STOP rs LEFT JOIN ROUTE r ON r.route_id=rs.route_id LEFT JOIN STOP s ON s.stop_id=rs.stop_id
WHERE r.route_id IS NULL OR s.stop_id IS NULL
UNION ALL
SELECT 'fares_with_stops_outside_route',COUNT(*)
FROM FARE f
LEFT JOIN ROUTE_STOP a ON a.route_id=f.route_id AND a.stop_id=f.from_stop_id
LEFT JOIN ROUTE_STOP b ON b.route_id=f.route_id AND b.stop_id=f.to_stop_id
WHERE a.stop_id IS NULL OR b.stop_id IS NULL
UNION ALL
SELECT 'fares_with_reverse_or_equal_stop_order',COUNT(*)
FROM FARE f
JOIN ROUTE_STOP a ON a.route_id=f.route_id AND a.stop_id=f.from_stop_id
JOIN ROUTE_STOP b ON b.route_id=f.route_id AND b.stop_id=f.to_stop_id
WHERE b.stop_order<=a.stop_order
UNION ALL
SELECT 'ready_routes_without_active_fares',COUNT(*)
FROM ROUTE r
WHERE (SELECT COUNT(DISTINCT rs.stop_id) FROM ROUTE_STOP rs WHERE rs.route_id=r.route_id)>=2
  AND NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))
UNION ALL
SELECT 'downstream_stop_pairs_without_active_fares',COUNT(*)
FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order
WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))
UNION ALL
SELECT 'placeholder_operator_licences',COUNT(*) FROM BUS_OPERATOR WHERE license_no LIKE 'DIR-DHK-OP-%' OR license_no LIKE 'LIC-DHK-%'
UNION ALL
SELECT 'placeholder_bus_registrations',COUNT(*) FROM BUS WHERE bus_number LIKE 'FLEET-DHK-%'
UNION ALL
SELECT 'complaints_without_passenger_role',COUNT(*)
FROM COMPLAINT c JOIN `USER` u ON u.user_id=c.passenger_id WHERE u.role<>'Passenger'
UNION ALL
SELECT 'reviews_without_admin_role',COUNT(*)
FROM COMPLAINT_REVIEW cr JOIN `USER` u ON u.user_id=cr.admin_id WHERE u.role<>'Admin'
UNION ALL
SELECT 'complaints_missing_fare_or_bus',COUNT(*)
FROM COMPLAINT c LEFT JOIN FARE f ON f.fare_id=c.fare_id LEFT JOIN BUS b ON b.bus_id=c.bus_id
WHERE f.fare_id IS NULL OR b.bus_id IS NULL
UNION ALL
SELECT 'photos_without_complaint',COUNT(*)
FROM COMPLAINT_PHOTO p LEFT JOIN COMPLAINT c ON c.complaint_id=p.complaint_id WHERE c.complaint_id IS NULL;

SELECT 'active_fare_view_rows' AS check_name,COUNT(*) AS records FROM v_current_fares
UNION ALL SELECT 'complaint_details_view_rows',COUNT(*) FROM v_complaint_details
UNION ALL SELECT 'operator_report_view_rows',COUNT(*) FROM v_operator_complaints
UNION ALL SELECT 'route_dispute_view_rows',COUNT(*) FROM v_route_disputes;

SELECT c.tracking_number,c.status,latest.decision AS latest_review_decision
FROM COMPLAINT c
LEFT JOIN (
  SELECT cr.complaint_id,cr.decision
  FROM COMPLAINT_REVIEW cr
  JOIN (SELECT complaint_id,MAX(review_id) AS max_review_id FROM COMPLAINT_REVIEW GROUP BY complaint_id) x
    ON x.max_review_id=cr.review_id
) latest ON latest.complaint_id=c.complaint_id
ORDER BY c.complaint_id DESC
LIMIT 25;
