-- Fill any remaining downstream pairs (including retained legacy routes) after
-- the mapped 99-route schedule has been imported.
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @fareline_fallback_admin_id := (SELECT user_id FROM `USER` WHERE role='Admin' ORDER BY user_id LIMIT 1);
SET @fareline_fallback_basis := 'Route distance Tk 2.70/km';
START TRANSACTION;
-- Existing administrator-entered fares keep their amount; complete their distance metadata.
UPDATE FARE f
JOIN ROUTE_STOP a ON a.route_id=f.route_id AND a.stop_id=f.from_stop_id
JOIN ROUTE_STOP b ON b.route_id=f.route_id AND b.stop_id=f.to_stop_id AND b.stop_order>a.stop_order
SET f.distance_km=ROUND((b.stop_order-a.stop_order)*0.90,2), f.rate_per_km=2.70
WHERE f.distance_km IS NULL
  AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE());
CREATE TEMPORARY TABLE tmp_active_fare_pairs (
  route_id INT NOT NULL,
  from_stop_id INT NOT NULL,
  to_stop_id INT NOT NULL,
  PRIMARY KEY (route_id,from_stop_id,to_stop_id)
) ENGINE=InnoDB;
INSERT IGNORE INTO tmp_active_fare_pairs (route_id,from_stop_id,to_stop_id)
SELECT route_id,from_stop_id,to_stop_id FROM FARE
WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE());

INSERT INTO FARE (route_id,from_stop_id,to_stop_id,approved_fare,effective_from,effective_to,managed_by,fare_basis,distance_km,rate_per_km)
SELECT a.route_id,a.stop_id,b.stop_id,
       GREATEST(10.00,ROUND((b.stop_order-a.stop_order)*0.90*2.70,2)),
       CURRENT_DATE,NULL,@fareline_fallback_admin_id,@fareline_fallback_basis,
       ROUND((b.stop_order-a.stop_order)*0.90,2),2.70
FROM ROUTE_STOP a
JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order
LEFT JOIN tmp_active_fare_pairs covered
  ON covered.route_id=a.route_id AND covered.from_stop_id=a.stop_id AND covered.to_stop_id=b.stop_id
WHERE covered.route_id IS NULL;
DROP TEMPORARY TABLE tmp_active_fare_pairs;
COMMIT;
